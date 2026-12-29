"""Validate resources shared between the application, extension and Shortcuts."""
import json
import plistlib
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(relative):
    return (ROOT / relative).read_text(encoding="utf-8")


def strings(lang, name):
    entries = {}
    for line in read(f"App/{lang}.lproj/{name}.strings").splitlines():
        if not line.strip():
            continue
        key, value = map(json.loads, line.strip().removesuffix(";").split(" = ", 1))
        assert key not in entries, key
        assert value.strip(), key
        pattern = r"%(?:lld|@|d|f)|\$\{[^}]+\}"
        assert re.findall(pattern, key) == re.findall(pattern, value), key
        entries[key] = value
    return entries


for table in ("InfoPlist", "Localizable"):
    es, en = (strings(lang, table) for lang in ("es", "en"))
    assert es.keys() == en.keys(), es.keys() ^ en.keys()
    print(table, len(es), "keys in each language")

for path in ("Share/Info.plist", "Shared/RayoAI.entitlements", "App/PrivacyInfo.xcprivacy"):
    with (ROOT / path).open("rb") as stream:
        payload = plistlib.load(stream)
    if path.endswith(".entitlements"):
        group, = payload["com.apple.security.application-groups"]
        assert f'"{group}"' in read("Shared/Inbox.swift")
        assert read("project.yml").count(path) == 2
    if path == "Share/Info.plist":
        assert payload["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.share-services"

catalog = ROOT / "App/Assets.xcassets/AppIcon.appiconset"
for item in json.loads((catalog / "Contents.json").read_text())["images"]:
    icon = (catalog / item["filename"]).read_bytes()
    assert icon[:8] == b"\x89PNG\r\n\x1a\n"
    assert int.from_bytes(icon[16:20], "big") == int.from_bytes(icon[20:24], "big") == 1024
    assert icon[25] not in (4, 6), "App Store icons cannot include alpha"

for name in ("send.wav", "logo_rayoai.png"):
    assert (ROOT / "App" / name).stat().st_size > 0
print("App group, extension, privacy manifest and assets validated")
