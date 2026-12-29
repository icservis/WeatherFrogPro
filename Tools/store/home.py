#!/usr/bin/env python3
"""The language of a simulator, and a first page of its Home Screen with nothing but the app's widgets on it.

    home.py <data/Library of the simulator> en|cs [large,small,small]

Only while the simulator is off. Each widget shows the first place of the app's list until another is chosen: a long
press on it, "Edit Widget", "Place". In a simulator without a window that is `axe touch --down --up --delay 1.2`.
"""
import pathlib
import plistlib
import sys
import uuid

root = pathlib.Path(sys.argv[1]); lang = sys.argv[2]
prefs = root / "Preferences/.GlobalPreferences.plist"
p = plistlib.loads(prefs.read_bytes())
p["AppleLanguages"] = ["cs-CZ", "en-GB"] if lang == "cs" else ["en-GB", "cs-CZ"]
p["AppleLocale"] = "cs_CZ" if lang == "cs" else "en_GB"
prefs.write_bytes(plistlib.dumps(p, fmt=plistlib.FMT_BINARY))
if len(sys.argv) > 3:
    file = root / "SpringBoard/IconState.plist"
    s = plistlib.loads(file.read_bytes())
    def widget(size):
        one = str(uuid.uuid4()).upper()
        return dict(widgetIdentifier="PlaceWidget", gridSize=size, elementType="widget", iconType="custom",
                    containerBundleIdentifier="com.ic-servis.WeatherFrogPro",
                    bundleIdentifier="com.ic-servis.WeatherFrogPro.Widgets",
                    displayIdentifier=str(uuid.uuid4()).upper(), uniqueIdentifier=one, userSelectedElementIdentifier=one,
                    allowsExternalSuggestions=False, allowsSuggestions=False)
    s["iconLists"].insert(0, [widget(x) for x in sys.argv[3].split(",")])
    s["listUniqueIdentifiers"].insert(0, str(uuid.uuid4()).upper())
    file.write_bytes(plistlib.dumps(s, fmt=plistlib.FMT_BINARY))
