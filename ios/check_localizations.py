"""Validate iPhone and Mac UI, permission prompts, and Xcode language resources."""
from pathlib import Path
import json
import re

ROOT = Path(__file__).resolve().parents[1]
LANGUAGES = "ja ko es pt fr de ru".split()
PROJECT = (ROOT / "ios/VibeKeyMobile.xcodeproj/project.pbxproj").read_text()


def table(path):
    result = {}
    for line in path.read_text().splitlines():
        raw, text = line.removesuffix(";").split(" = ", 1)
        key = json.loads(raw) if raw.startswith('"') else raw
        assert key not in result, (path, key)
        assert line.endswith(";") and json.loads(text).strip(), (path, key)
        result[key] = json.loads(text)
    return result


for platform in ["ios/VibeKeyMobile", "mac"]:
    sources = ROOT / platform
    resources = sources / "Resources" if platform == "mac" else sources
    keys = {
        json.loads(key)
        for source in sources.glob("*.swift")
        for key in re.findall(r'tr\("[^"]*",\s*("[^"]*")', source.read_text())
    } - {"en"}
    permissions = table(resources / "en.lproj/InfoPlist.strings")
    for language in LANGUAGES + ["en", "zh-Hans", "zh-Hant"]:
        folder = resources / f"{language}.lproj"
        assert permissions.keys() == table(folder / "InfoPlist.strings").keys(), folder
        if language in LANGUAGES:
            ui = table(folder / "Localizable.strings")
            assert ui.keys() == keys, (folder, ui.keys() ^ keys)
            for key, value in ui.items():
                if key.startswith("text:"):
                    assert value.startswith("text:"), (folder, value)
        if platform != "mac":
            for resource in folder.glob("*.strings"):
                assert str(resource.relative_to(resources)) in PROJECT, resource
    print(f"{platform}: {len(keys)} labels, {len(permissions)} metadata fields, 10 locales")


definitions = set(re.findall(r"^\s*([A-F0-9]{24})(?: /\*.*?\*/)? = \{", PROJECT, re.M))
assert set(re.findall(r"\b[A-F0-9]{24}\b", PROJECT)) <= definitions
