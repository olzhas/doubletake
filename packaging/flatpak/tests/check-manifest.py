"""Check the normalized Flatpak manifest and immutable source locks."""

import json
from pathlib import Path
import re
import sys

manifest = json.load(sys.stdin)
lock = json.loads(Path("modules/build-lock.json").read_text())
if manifest.get("finish-args") != ["--share=network"]:
    raise SystemExit("Expected only --share=network in finish-args")

module, = manifest["modules"]
options = module["build-options"]
if manifest.get("build-options") or options.get("build-args") or options.get("test-args"):
    raise SystemExit("Unexpected build sandbox options")
if options["env"].get("GOTOOLCHAIN") != "local" or options["env"].get("GOPROXY") != "off":
    raise SystemExit("Build must use the local toolchain and disable the network proxy by default")

app = lock["application"]
expected = {
    "type": "archive",
    "url": f"https://codeload.github.com/omarroth/doubletake/tar.gz/{app['commit']}",
    "sha256": app["archive_sha256"],
}
for key, value in expected.items():
    if module["sources"][0].get(key) != value:
        raise SystemExit(f"Upstream source differs from its lock: {key}")

locked_sources = json.loads(Path("modules/go-sources.json").read_text())
go_sources = [source for source in module["sources"] if source.get("dest", "").startswith("go-proxy/")]
remote_sources = [source for source in module["sources"] if source.get("url")]
if go_sources != locked_sources or remote_sources[1:] != [source for source in locked_sources if "url" in source]:
    raise SystemExit("Manifest does not match the offline Go proxy lock")
for source in remote_sources:
    if not re.fullmatch(r"[0-9a-f]{64}", source.get("sha256", "")):
        raise SystemExit("Expected a SHA-256 for each downloaded source")
for source in locked_sources:
    if source["type"] == "file" and not source["url"].startswith("https://proxy.golang.org/"):
        raise SystemExit("Unexpected Go module source host")
    if not source["dest"].startswith("go-proxy/"):
        raise SystemExit("Unexpected Go module destination")

print(f"Manifest permits only network sharing. Verified {len(remote_sources)} source digests.")
