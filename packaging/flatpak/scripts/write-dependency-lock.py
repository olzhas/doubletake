"""Write Flatpak sources and an SPDX inventory from verified Go modules."""

import datetime
import hashlib
import json
from pathlib import Path
import sys
from urllib.parse import quote

PROXY = "https://proxy.golang.org"


def sha256(path):
    digest = hashlib.sha256()
    with Path(path).open("rb") as data:
        for block in iter(lambda: data.read(65536), b""):
            digest.update(block)
    return digest.hexdigest()


def go_modules(path):
    decoder = json.JSONDecoder()
    remaining = path.read_text().lstrip()
    while remaining:
        module, end = decoder.raw_decode(remaining)
        if module.get("Error"):
            raise ValueError(module["Error"])
        yield module
        remaining = remaining[end:].lstrip()


def proxy_escape(value):
    return "".join("!" + char.lower() if char.isupper() else char for char in value)


def package(name, version, identifier, location, digest=None):
    result = {
        "name": name,
        "versionInfo": version,
        "SPDXID": identifier,
        "downloadLocation": location,
        "filesAnalyzed": False,
        "licenseConcluded": "NOASSERTION",
        "licenseDeclared": "NOASSERTION",
        "copyrightText": "NOASSERTION",
    }
    if digest:
        result["checksums"] = [{"algorithm": "SHA256", "checksumValue": digest}]
    return result


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2) + "\n")


source_dir, module_info, module_cache, output_dir = map(Path, sys.argv[1:])
lock = json.loads(Path("modules/build-lock.json").read_text())
app = lock["application"]
for name in ("go.mod", "go.sum"):
    if sha256(source_dir / name) != lock["go"][name]:
        raise SystemExit(f"{name} differs from the reviewed lock")

sources = []
app_id = "SPDXRef-Doubletake"
upstream_url = f"https://codeload.github.com/omarroth/doubletake/tar.gz/{app['commit']}"
app_package = package("Doubletake", app["version"], app_id, upstream_url, app["archive_sha256"])
app_package["licenseDeclared"] = "LGPL-3.0-or-later"
app_package["comment"] = "Upstream source with the downstream patches in this packaging repository."
packages = [app_package]
relationships = []
downloaded = set()
modules = sorted(go_modules(module_info), key=lambda mod: (mod["Path"], mod["Version"]))
for index, module in enumerate(modules, start=1):
    path, version = module["Path"], module["Version"]
    module_path = proxy_escape(path)
    proxy_path = f"{module_path}/@v"
    # The Go client and proxy can encode origin metadata differently. The
    # offline proxy needs only the version and time, so pin those fields here.
    info = json.loads(Path(module["Info"]).read_text())
    if info["Version"] != version:
        raise ValueError(f"Wrong version in proxy metadata for {path}")
    sources.append({
        "type": "inline",
        "contents": json.dumps({"Version": version, "Time": info["Time"]}) + "\n",
        "dest": f"go-proxy/{proxy_path}",
        "dest-filename": f"{proxy_escape(version)}.info",
    })
    archive_url = None
    archive_digest = None
    for extension, field in (("mod", "GoMod"), ("zip", "Zip")):
        filename = f"{proxy_escape(version)}.{extension}"
        downloaded.add(f"{proxy_path}/{filename}")
        digest = sha256(module[field])
        url = f"{PROXY}/{quote(proxy_path, safe='/!@')}/{quote(filename, safe='!')}"
        sources.append({
            "type": "file",
            "url": url,
            "sha256": digest,
            "dest": f"go-proxy/{proxy_path}",
            "dest-filename": filename,
        })
        if extension == "zip":
            archive_url, archive_digest = url, digest
    identifier = f"SPDXRef-GoModule-{index}"
    packages.append(package(path, version, identifier, archive_url, archive_digest))
    relationships.append({"spdxElementId": app_id, "relationshipType": "DEPENDS_ON",
                          "relatedSpdxElement": identifier})

# Go loads metadata from some superseded versions to verify the module graph.
# The cache contains the .mod files that the preceding Go commands validated.
proxy_cache = module_cache / "cache" / "download"
for path in sorted(proxy_cache.rglob("*.mod")):
    relative = path.relative_to(proxy_cache)
    if path.parent.name != "@v" or relative.as_posix() in downloaded:
        continue
    sources.append({
        "type": "file",
        "url": f"{PROXY}/{quote(relative.as_posix(), safe='/!@')}",
        "sha256": sha256(path),
        "dest": f"go-proxy/{relative.parent.as_posix()}",
        "dest-filename": path.name,
    })

for index, (ref, commit) in enumerate(lock["flathub"]["refs"].items(), start=1):
    _, runtime, arch, branch = ref.split("/")
    identifier = f"SPDXRef-FlatpakRef-{index}"
    packages.append(package(runtime, f"{branch}/{arch}@{commit}", identifier, "NOASSERTION"))
    relation = "BUILD_DEPENDENCY_OF" if ".Sdk" in runtime else "RUNTIME_DEPENDENCY_OF"
    relationships.append({"spdxElementId": identifier, "relationshipType": relation,
                          "relatedSpdxElement": app_id})

created = datetime.datetime.fromtimestamp(app["source_date_epoch"], datetime.timezone.utc)
document = {
    "spdxVersion": "SPDX-2.3",
    "dataLicense": "CC0-1.0",
    "SPDXID": "SPDXRef-DOCUMENT",
    "name": "Doubletake Flatpak source and runtime inventory",
    "documentNamespace": f"https://spdx.org/spdxdocs/doubletake-flatpak-{sha256(Path('modules/build-lock.json'))}",
    "creationInfo": {
        "creators": ["Tool: doubletake-flatpak/write-dependency-lock.py"],
        "created": created.strftime("%Y-%m-%dT%H:%M:%SZ"),
    },
    "documentDescribes": [app_id],
    "comment": "Includes the Go module graph and pinned runtime refs. Runtime refs contain their own native components.",
    "packages": packages,
    "relationships": relationships,
}
write_json(output_dir / "go-sources.json", sources)
write_json(output_dir / "sbom.spdx.json", document)
