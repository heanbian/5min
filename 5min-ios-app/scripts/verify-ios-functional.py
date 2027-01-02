#!/usr/bin/env python3
"""Static functional / platform checks for 5min-ios-app (no simulator required)."""
from __future__ import annotations

import json
import re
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
        lede = art["lede"]
        cjk = sum(1 for ch in lede if "\u4e00" <= ch <= "\u9fff")
        if cjk > len(lede) * 0.3:
            fail(f"en catalog looks Chinese: {slug}")


def check_locale_packs() -> None:
    loc = ROOT / "FiveMin/Resources/shared/locales"
    zh = json.loads((loc / "zh-CN.json").read_text())
    en = json.loads((loc / "en.json").read_text())
    # Key parity only — full translation audit is owned by 5min-web export-shared.
    required_extra = (
        "focusQuietSame",
        "prefFinishAlarm",
        "prefFinishAlarmHint",
        "prefFinishAlarmDeniedTitle",
        "prefFinishAlarmDeniedBody",
        "prefFinishAlarmOpenSettings",
    )
    for path in sorted(loc.glob("*.json")):
        if path.name == "index.json":
            continue
        data = json.loads(path.read_text())
        missing = [k for k in zh if k not in data]
        if missing:
            fail(f"{path.name} missing {len(missing)} keys e.g. {missing[:5]}")
        for k in required_extra:
            if k not in data or not str(data.get(k) or "").strip():
                fail(f"{path.name} missing {k}")
        if path.stem == "en":
            continue
        # Non-English packs should not leave brandTitle identical to English when translated.
        if path.stem in ("zh-CN", "zh-TW", "ja", "ko", "ar", "bo") and data.get(
            "brandTitle"
        ) == en.get("brandTitle"):
            fail(f"{path.stem} brandTitle still English")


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


def check_deployment_and_platforms() -> None:
    pbx = (ROOT / "FiveMin.xcodeproj/project.pbxproj").read_text()
    targets = re.findall(r"IPHONEOS_DEPLOYMENT_TARGET = ([0-9.]+);", pbx)
    if not targets:
        fail("no IPHONEOS_DEPLOYMENT_TARGET in project")
    for v in targets:
        try:
            major = float(v.split(".")[0])
        except ValueError:
            fail(f"bad IPHONEOS_DEPLOYMENT_TARGET {v}")
            continue
        if major < 26:
            fail(f"IPHONEOS_DEPLOYMENT_TARGET {v} < 26")
    mac = re.findall(r"MACOSX_DEPLOYMENT_TARGET = ([0-9.]+);", pbx)
    if not mac:
        fail("MACOSX_DEPLOYMENT_TARGET missing (macOS 26+ required)")
    for v in mac:
        if float(v.split(".")[0]) < 26:
            fail(f"MACOSX_DEPLOYMENT_TARGET {v} < 26")
    if "SUPPORTS_MACCATALYST = YES" not in pbx:
        fail("SUPPORTS_MACCATALYST must be YES on app target")
    if "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD = YES" not in pbx:
        fail("SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD must be YES")
    if 'TARGETED_DEVICE_FAMILY = "1,2"' not in pbx:
        fail('TARGETED_DEVICE_FAMILY must include iPhone+iPad ("1,2")')
    if "SDKROOT = xros" not in pbx or "FiveMinVision.app" not in pbx:
        fail("native visionOS target FiveMinVision missing")
    if "XROS_DEPLOYMENT_TARGET = 26.0" not in pbx:
        fail("XROS_DEPLOYMENT_TARGET must be 26.0")
    if "SDKROOT = appletvos" not in pbx or "FiveMinTV.app" not in pbx:
        fail("native tvOS target FiveMinTV missing")
    if "TVOS_DEPLOYMENT_TARGET = 26.0" not in pbx:
        fail("TVOS_DEPLOYMENT_TARGET must be 26.0")
    vision_plist = (ROOT / "FiveMinVision/Info.plist").read_text()
    tv_plist = (ROOT / "FiveMinTV/Info.plist").read_text()
    if "LSRequiresIPhoneOS" in vision_plist or "LSRequiresIPhoneOS" in tv_plist:
        fail("visionOS / tvOS Info.plist must not set LSRequiresIPhoneOS")
    if not (ROOT / "FiveMinVision/Assets.xcassets/AppIcon.solidimagestack/Contents.json").exists():
        fail("visionOS layered app icon missing")
    if not (ROOT / "FiveMinTV/Assets.xcassets/App Icon & Top Shelf Image.brandassets/Contents.json").exists():
        fail("tvOS brand assets missing")
    tv_ui = (ROOT / "FiveMinTV/TVTimerView.swift").read_text()
    if "toggleStart()" not in tv_ui or "setPreset(" not in tv_ui:
        fail("tvOS timer must start, pause, and change duration")
    if "privacyLink" not in tv_ui or "termsLink" not in tv_ui or "TrustedURL.parse" not in tv_ui:
        fail("tvOS privacy gate must open official privacy and terms links")
    if "TVDimens.padX" not in tv_ui or "89" not in tv_ui:
        fail("tvOS layout must keep the 10-foot Fibonacci page inset")
    if "borderedProminent" not in tv_ui or "buttonStyle(.bordered)" not in tv_ui:
        fail("tvOS controls must use native bordered / prominent button styles")
    caps = (ROOT / "FiveMin/UI/PlatformCapabilities.swift").read_text()
    if "os(visionOS)" not in caps or "setIdleTimerDisabled" not in caps:
        fail("shared idle-timer helper must cover visionOS")


def check_duo_layout_hygiene() -> None:
    """iPhone Duo: no UIScreen.main / orientation-driven layout."""
    banned = re.compile(
        r"UIScreen\.main|UIDevice\.current\.orientation|statusBarOrientation"
    )
    for path in (ROOT / "FiveMin").rglob("*.swift"):
        text = path.read_text()
        if banned.search(text):
            fail(f"{path.relative_to(ROOT)} uses banned screen/orientation API")
    theme = (ROOT / "FiveMin/UI/FiveMinTheme.swift").read_text()
    if "PlatformDisplay" not in theme or "hairline" not in theme:
        fail("PlatformDisplay hairline helper missing")
    if "sidebarAdaptable" not in theme and "fiveMinAdaptiveTabs" not in theme:
        fail("adaptive tab style helper missing")
    root = (ROOT / "FiveMin/Features/Root/RootTabView.swift").read_text()
    if "fiveMinAdaptiveTabs" not in root:
        fail("RootTabView must use fiveMinAdaptiveTabs for iPad/Duo/Mac")
    timer = (ROOT / "FiveMin/Features/Timer/TimerView.swift").read_text()
    if "shouldUseWideLayout" not in timer or "GeometryReader" not in timer:
        fail("TimerView must size from GeometryReader for Duo")
    live = (ROOT / "FiveMin/Services/LiveActivityController.swift").read_text()
    if "targetEnvironment(macCatalyst)" not in live:
        fail("LiveActivityController must gate Mac Catalyst")
    attrs = (ROOT / "FiveMin/LiveActivity/TimerActivityAttributes.swift").read_text()
    if "targetEnvironment(macCatalyst)" not in attrs:
        fail("TimerActivityAttributes must gate Mac Catalyst")


def check_entitlements() -> None:
    ent = (ROOT / "FiveMin/FiveMin.entitlements").read_text()
    if "com.apple.security.app-sandbox" not in ent:
        fail("Mac Catalyst requires app sandbox entitlement")
    if "com.apple.security.network.client" not in ent:
        fail("network.client entitlement missing for cloud sync on Mac")
    if "group.chat.5min.app" not in ent:
        fail("application-groups missing")


def check_timer_surfaces() -> None:
    live = (ROOT / "FiveMinWidget/TimerLiveActivity.swift").read_text()
    if "PauseTimerIntent" not in live or "ResumeTimerIntent" not in live or "ResetTimerIntent" not in live:
        fail("Live Activity must expose Pause / Resume / Reset")
    if "surfaceSceneTitle" not in live:
        fail("Live Activity must hide scene names unless opted in")
    home = (ROOT / "FiveMinWidget/TimerHomeWidget.swift").read_text()
    if "PauseTimerIntent" not in home or "ResumeTimerIntent" not in home:
        fail("home widget must pause / resume while timing")
    lock = (ROOT / "FiveMinWidget/TimerLockWidget.swift").read_text()
    if "accessoryCircular" not in lock or "accessoryRectangular" not in lock:
        fail("lock screen widgets missing accessory families")
    if "brandSafe" not in lock:
        fail("lock screen widgets must use brand-safe copy")
    control = (ROOT / "FiveMinWidget/TimerControlWidget.swift").read_text()
    if "ToggleTimerIntent" not in control or "ControlWidgetButton" not in control:
        fail("Control Center timer control missing")
    bundle = (ROOT / "FiveMinWidget/FiveMinWidgetBundle.swift").read_text()
    if "TimerLockWidget" not in bundle or "TimerControlWidget" not in bundle:
        fail("widget bundle missing lock / Control Center widgets")
    shared = (ROOT / "FiveMin/LiveActivity/WidgetShared.swift").read_text()
    if "showSceneNames" not in shared or "saveSession" not in shared:
        fail("App Group session / scene privacy missing")
    if 'return isPlausibleSceneId(trimmed) ? trimmed : nil' not in shared:
        fail("invalid deep-link scene must be rejected")
    live_ctrl = (ROOT / "FiveMin/Services/LiveActivityController.swift").read_text()
    if "endAllImmediate" not in live_ctrl or "usableActivity" not in live_ctrl:
        fail("Live Activity start must await end and recreate dismissed activities")
    siri = (ROOT / "FiveMinWidget/StartToiletIntent.swift").read_text()
    if "LiveActivityIntent" not in siri or "openAppWhenRun = false" not in siri:
        fail("Siri start intents must run in the background")
    if "ToggleTimerIntent" not in siri or "PauseTimerIntent" not in siri:
        fail("App Shortcuts missing Action Button pause / toggle")
    if "systemLarge" not in home:
        fail("home widget missing StandBy large family")
    mine = (ROOT / "FiveMin/Features/Mine/MineView.swift").read_text()
    if "liveViewShowScene" not in mine:
        fail("Mine missing show-scene-names toggle")
    vm = (ROOT / "FiveMin/Features/Timer/TimerViewModel.swift").read_text()
    if 't("standRitualTitle")' not in vm:
        fail("lock-screen ritual hint must stay generic unless scene names are opted in")
    menu = (ROOT / "FiveMin/Features/Timer/MacMenuBarTimerView.swift").read_text()
    status = (ROOT / "FiveMin/Features/Timer/MacStatusItem.m").read_text()
    if "MacMenuBarController" not in menu or "NSStatusBar" not in status:
        fail("Mac menu bar countdown missing")
    timer = (ROOT / "FiveMin/Features/Timer/TimerView.swift").read_text()
    if "shouldUseOuterCompact" not in timer or "outerCompactContent" not in timer:
        fail("Duo outer-screen one-tap start missing")
    if "size.height <= 560" not in timer:
        fail("Duo outer compact height cap must stay below standard iPhone content height")
    if "A-Za-z0-9_" not in shared:
        fail("deep-link scene ids must accept camelCase catalog ids such as washHands")
    if not (ROOT / "FiveMinWatch/FiveMinWatchApp.swift").exists():
        fail("Apple Watch app missing")
    if not (ROOT / "FiveMinWatchWidget/TimerWatchComplication.swift").exists():
        fail("Watch complication missing")
    watch_model = (ROOT / "FiveMinWatch/WatchTimerModel.swift").read_text()
    if "applyLocal(cmd)" not in watch_model or "reconcile(cmd, reply)" not in watch_model:
        fail("Watch timer controls must update locally before waiting on the phone")
    watch_bridge = (ROOT / "FiveMin/Services/WatchSessionBridge.swift").read_text()
    if "resume(remainMs:" not in watch_bridge or "NSNumber(value: snap.remainMs)" not in watch_bridge:
        fail("Watch resume must carry remain time and a property-list snapshot")
    focus = (ROOT / "FiveMin/LiveActivity/TimerFocusFilterIntent.swift").read_text()
    if "default: false" not in focus:
        fail("Focus filter default must stay off so leaving Focus clears vibrate-only")
    notify = (ROOT / "FiveMin/Services/NotificationService.swift").read_text()
    if "focusVibrateOnly" not in notify:
        fail("in-app finish notifications must honor Focus vibrate-only")
    if "againActionId" not in notify or "didReceive" not in notify:
        fail("finish notifications must expose a 再来一次 action")
    watch_view = (ROOT / "FiveMinWatch/WatchTimerView.swift").read_text()
    if "handGestureShortcut" not in watch_view or "model.reset()" not in watch_view:
        fail("Watch timer must support reset and Double Tap")
    if "commonScenes" not in watch_view:
        fail("Watch timer must offer common scenes")
    if "ScrollView(.horizontal" not in watch_view or "ViewThatFits" not in watch_view:
        fail("Watch home chips must stay on one row and scroll horizontally when they overflow")
    timer_view = (ROOT / "FiveMin/Features/Timer/TimerView.swift").read_text()
    if "ChipFlowLayout" in timer_view:
        fail("home scene chips must not wrap onto extra rows")
    if "ScrollView(.horizontal" not in timer_view or "ViewThatFits" not in timer_view:
        fail("home scene chips must stay on one row and scroll horizontally when they overflow")
    if "hasUsableSize" not in timer_view or "compactControlMaxWidth" not in timer_view:
        fail("TimerView must ignore zero GeometryReader sizes and clamp compact control widths")
    tv_home = (ROOT / "FiveMinTV/TVTimerView.swift").read_text()
    if "LazyVGrid" in tv_home or "prefix(6)" in tv_home:
        fail("tvOS home chips must stay on one row")
    if "ScrollView(.horizontal" not in tv_home:
        fail("tvOS home chips must scroll horizontally when they overflow")
    if "startScene(sceneId)" not in watch_bridge:
        fail("Watch start must honor the selected scene")
    alarm = (ROOT / "FiveMin/Services/FinishAlarmService.swift").read_text()
    if "scheduleIfEnabled" not in alarm or "AlarmManager" not in alarm:
        fail("optional AlarmKit finish alert missing")
    info = (ROOT / "FiveMin/Info.plist").read_text()
    if "NSAlarmKitUsageDescription" not in info:
        fail("Info.plist missing AlarmKit usage description")
    mine_alarm = (ROOT / "FiveMin/Features/Mine/MineView.swift").read_text()
    if "prefFinishAlarm" not in mine_alarm:
        fail("Mine missing optional AlarmKit toggle")
    if "prefFinishAlarmDeniedTitle" not in mine_alarm or "openSettingsURLString" not in mine_alarm:
        fail("Mine must explain AlarmKit denial and offer Settings")
    vm = (ROOT / "FiveMin/Features/Timer/TimerViewModel.swift").read_text()
    if "finishAlarmPermissionDenied" not in vm or "refreshFinishAlarmAuthorization" not in vm:
        fail("finish alarm toggle must surface denied authorization")
    if "session.isPaired" not in watch_bridge:
        fail("Watch snapshot must skip unpaired sessions")
    pbx = (ROOT / "FiveMin.xcodeproj/project.pbxproj").read_text()
    for name in (
        "TimerSurfaceController.swift",
        "TimerControlIntents.swift",
        "TimerLockWidget.swift",
        "TimerControlWidget.swift",
        "StartToiletIntent.swift",
        "TimerFocusFilterIntent.swift",
        "WatchSessionBridge.swift",
        "FinishAlarmService.swift",
        "MacMenuBarTimerView.swift",
        "FiveMinWatch.app",
        "TimerWatchComplication.swift",
        "FiveMinVision.app",
        "FiveMinTV.app",
        "TVTimerView.swift",
        "PlatformCapabilities.swift",
    ):
        if name not in pbx:
            fail(f"{name} not registered in Xcode project")
    zh = (ROOT / "FiveMin/Resources/shared/locales/zh-CN.json").read_text()
    if "liveViewShowScene" not in zh or "liveViewBrandSafe" not in zh:
        fail("zh-CN locale missing lock-screen privacy strings")
    if '"liveViewBrandSafe": "如厕计时器"' not in zh:
        fail("zh-CN default surface copy must be 如厕计时器")
    zh_tw = (ROOT / "FiveMin/Resources/shared/locales/zh-TW.json").read_text()
    if '"liveViewBrandSafe": "如廁計時器"' not in zh_tw:
        fail("zh-TW default surface copy must be 如廁計時器")
    en = (ROOT / "FiveMin/Resources/shared/locales/en.json").read_text()
    if '"liveViewBrandSafe": "Toilet Timer"' not in en:
        fail("en default surface copy must be Toilet Timer")
    if '"statusIdle": "待开始"' not in zh:
        fail("zh-CN idle status copy must be 待开始")
    if '"again": "再来一次"' not in zh:
        fail("zh-CN again copy must be 再来一次")
    ja = (ROOT / "FiveMin/Resources/shared/locales/ja.json").read_text()
    if '"knowledgeTitle": "Toilet tips"' in ja or '"nudgeBannerTitle": "No session yet today"' in ja:
        fail("ja locale still has leftover English UI copy")
    if '"widgetOvertime": "已逾時"' not in zh_tw:
        fail("zh-TW overtime copy must be 已逾時")
    theme = (ROOT / "FiveMin/UI/FiveMinTheme.swift").read_text()
    if "Font.system" not in theme:
        fail("theme must use iOS system fonts")
    if "design: .default, weight: weight" not in theme:
        fail("theme fonts must bake Dynamic Type weight into the system text style")
    if "static let padX: CGFloat = 16" not in theme or "static let radiusCard: CGFloat = 12" not in theme:
        fail("theme tokens must keep the iOS 16pt / 12pt control grid")
    if "systemGroupedBackground" not in theme or "Color(uiColor: .label)" not in theme:
        fail("theme must use iOS semantic grouped colors")
    if "tertiaryLabel" not in theme or "preferredColorScheme" in theme:
        fail("theme must follow system appearance with semantic tertiary labels")
    app = (ROOT / "FiveMin/FiveMinApp.swift").read_text()
    if "preferredColorScheme" in app:
        fail("app appearance must follow the system color scheme")
    if "dialStrokeRatio" not in theme:
        fail("dial stroke must use the geometric ratio token")
    watch = (ROOT / "FiveMin/UI/DigitalWatch.swift").read_text()
    if "Canvas" not in watch or "digitSegs" not in watch or "drawColon" not in watch:
        fail("home timer digits must keep the seven-segment electronic watch")


def main() -> int:
    check_knowledge_catalogs()
    check_locale_packs()
    check_infoplist_lprojs()
    check_privacy_manifest()
    check_deployment_and_platforms()
    check_duo_layout_hygiene()
    check_entitlements()
    check_timer_surfaces()
    if errors:
        print("VERIFY FAIL")
        for e in errors:
            print(" -", e)
        return 1
    print("VERIFY OK — static functional / platform checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
