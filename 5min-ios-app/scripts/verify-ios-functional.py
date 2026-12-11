#!/usr/bin/env python3
"""Static functional checks for 5min-ios-app (no simulator required)."""
from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
errors: list[str] = []


def fail(msg: str) -> None:
    errors.append(msg)


def check_knowledge_catalogs() -> None:
    zh = json.loads((ROOT / "FiveMin/Resources/shared/knowledge-catalog.json").read_text())
    en = json.loads((ROOT / "FiveMin/Resources/shared/knowledge-catalog.en.json").read_text())
    if set(zh["articles"]) != set(en["articles"]):
        fail(f"knowledge slug mismatch zh={set(zh['articles']) ^ set(en['articles'])}")
    for slug, art in en["articles"].items():
        if not art.get("lede") or not art.get("sections"):
            fail(f"en article incomplete: {slug}")
        # English body should not be Chinese-majority
        lede = art["lede"]
        cjk = sum(1 for ch in lede if "\u4e00" <= ch <= "\u9fff")
        if cjk > len(lede) * 0.3:
            fail(f"en catalog looks Chinese: {slug}")


def check_locale_packs() -> None:
    loc = ROOT / "FiveMin/Resources/shared/locales"
    zh = json.loads((loc / "zh-CN.json").read_text())
    en = json.loads((loc / "en.json").read_text())
    critical = [
        "nudgeBannerTitle",
        "nudgeSection",
        "nudgeEnabled",
        "knowledgeTitle",
        "knowledgeIntro",
        "tipWhy5",
        "brandTitle",
    ]
    for path in sorted(loc.glob("*.json")):
        if path.name == "index.json":
            continue
        data = json.loads(path.read_text())
        missing = [k for k in zh if k not in data]
        if missing:
            fail(f"{path.name} missing {len(missing)} keys e.g. {missing[:5]}")
        if path.stem in ("zh-CN", "zh-TW", "en"):
            continue
        same = [k for k in critical if data.get(k) == en.get(k)]
        if same:
            fail(f"{path.stem} critical keys still English: {same}")


def check_infoplist_lprojs() -> None:
    for side in ("FiveMin", "FiveMinWidget"):
        for lp in ("zh-Hans", "en", "ja", "ar"):
            p = ROOT / side / f"{lp}.lproj" / "InfoPlist.strings"
            if not p.exists():
                fail(f"missing {p.relative_to(ROOT)}")
                continue
            text = p.read_text()
            if "CFBundleDisplayName" not in text:
                fail(f"{p.name} missing CFBundleDisplayName ({lp})")
            if side == "FiveMin" and "NSUserNotificationsUsageDescription" not in text:
                fail(f"app InfoPlist missing notification usage ({lp})")


def check_privacy_manifest() -> None:
    for rel in ("FiveMin/PrivacyInfo.xcprivacy", "FiveMinWidget/PrivacyInfo.xcprivacy"):
        p = ROOT / rel
        if not p.exists():
            fail(f"missing {rel}")
            continue
        text = p.read_text()
        if "CA92.1" not in text or "UserDefaults" not in text:
            fail(f"{rel} incomplete Required Reason API entry")


def main() -> int:
    check_knowledge_catalogs()
    check_locale_packs()
    check_infoplist_lprojs()
    check_privacy_manifest()
    if errors:
        print("VERIFY FAIL")
        for e in errors:
            print(" -", e)
        return 1
    print("VERIFY OK — static functional checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
