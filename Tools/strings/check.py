#!/usr/bin/env python3
"""Fails when a text of the app has no Czech or a catalogue holds a key the code no longer uses.

Usage: Tools/strings/check.py [derived-data-folder]

Builds the sample app for the Mac and for the iOS Simulator, because some texts exist on one of
them only, and compares what the compiler found in the code with the string catalogues.
"""
import glob
import json
import os
import plistlib
import re
import subprocess
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PACKAGE = "Packages/WeatherFrogKit/Sources/WeatherFrogKit/Resources"
# Catalogue, table, and the Xcode target whose code uses it.
CATALOGUES = [
    ("App/Resources/Localizable.xcstrings", "Localizable", "WeatherFrog"),
    ("App/Licence.xcstrings", "Licence", "WeatherFrog"),
    (PACKAGE + "/Localizable.xcstrings", "Localizable", "WeatherFrogKit"),
]
PLURALS = {"cs": {"one", "few", "many", "other"}, "en": {"one", "other"}}
SYMBOL = re.compile(r"[a-z]+(\.[A-Za-z]+)+$")
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(lld|ld|d|@|arg)")


def build(folder):
    for destination in ["platform=macOS", "generic/platform=iOS Simulator"]:
        name = "mac" if "macOS" in destination else "ios"
        subprocess.run(
            ["xcodebuild", "-quiet", "-project", "WeatherFrog.xcodeproj", "-scheme", "WeatherFrog Sample",
             "-destination", destination, "-derivedDataPath", os.path.join(folder, name),
             "SWIFT_EMIT_LOC_STRINGS=YES", "CODE_SIGNING_ALLOWED=NO", "build"],
            cwd=ROOT, check=True)


def used_keys(folder, target, table):
    keys = set()
    for platform in ["mac", "ios"]:
        pattern = f"{folder}/{platform}/Build/Intermediates.noindex/{target}.build/**/*.stringsdata"
        files = glob.glob(pattern, recursive=True)
        if not files:
            sys.exit(f"No compiler output for {target} on {platform}")
        for file in files:
            with open(file) as handle:
                keys |= {entry["key"] for entry in json.load(handle).get("tables", {}).get(table, [])}
    return keys


def units(node):
    """Every string unit below a localization, through plural, device and substitution variations."""
    if "stringUnit" in node:
        yield node["stringUnit"]
    for name, child in node.items():
        if name != "stringUnit" and isinstance(child, dict):
            yield from units(child)


def plural_sets(node):
    for name, child in node.items():
        if name == "plural":
            yield set(child)
        if isinstance(child, dict):
            yield from plural_sets(child)


def placeholders(text):
    return sorted(PLACEHOLDER.findall(text))


def check(path, keys):
    with open(os.path.join(ROOT, path)) as handle:
        strings = json.load(handle)["strings"]
    problems = []
    if keys is not None:
        problems += [f"missing from the catalogue: {key!r}" for key in sorted(keys - set(strings))]
        problems += [f"stale, the code does not use it: {key!r}" for key in sorted(set(strings) - keys)]
    for key, entry in strings.items():
        if entry.get("shouldTranslate") is False:
            continue
        localizations = entry.get("localizations", {})
        czech = localizations.get("cs")
        if not czech:
            problems.append(f"no Czech: {key!r}")
            continue
        # A key that is a name and not the English text would be shown as it is.
        if SYMBOL.match(key) and "en" not in localizations:
            problems.append(f"no English: {key!r}")
        for language, localization in localizations.items():
            for unit in units(localization):
                if unit.get("state") != "translated":
                    problems.append(f"{language} is {unit.get('state')}: {key!r}")
            for forms in plural_sets(localization):
                if PLURALS.get(language, set()) - forms:
                    problems.append(f"{language} lacks plural forms: {key!r}")
        # The licence's empty English translation of the notice is meant to be empty.
        if any(not unit.get("value") for unit in units(czech)):
            problems.append(f"empty Czech: {key!r}")
        english = localizations.get("en", {}).get("stringUnit", {}).get("value", key)
        other = czech.get("stringUnit", {}).get("value")
        if other is not None and not czech.get("substitutions") and placeholders(english) != placeholders(other):
            problems.append(f"Czech has other placeholders than English: {key!r}")
    return [f"{path}: {problem}" for problem in problems]


def usage_descriptions():
    with open(os.path.join(ROOT, "App/Info.plist"), "rb") as handle:
        info = plistlib.load(handle)
    return {key for key in info if key.endswith("UsageDescription") or key == "NSHumanReadableCopyright"}


def main():
    with tempfile.TemporaryDirectory() as temporary:
        folder = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else temporary
        build(folder)
        problems = []
        for path, table, target in CATALOGUES:
            problems += check(path, used_keys(folder, target, table))
        problems += check("App/Resources/InfoPlist.xcstrings", usage_descriptions())
    print("\n".join(problems) if problems else "Every text has Czech and no key is stale.")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
