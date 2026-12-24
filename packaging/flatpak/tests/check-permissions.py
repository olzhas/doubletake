"""Reject unexpected policy in Flatpak application metadata or permission output."""

from configparser import ConfigParser
import sys

config = ConfigParser(interpolation=None)
config.optionxform = str
config.read_file(sys.stdin)
if dict(config["Context"]) != {"shared": "network;"}:
    raise SystemExit(f"Unexpected Flatpak context: {dict(config['Context'])}")

for section in config.sections():
    if (section.endswith("Bus Policy") or section in {"Environment", "Policy"}) and config[section]:
        raise SystemExit(f"Unexpected Flatpak policy section: {section}")
