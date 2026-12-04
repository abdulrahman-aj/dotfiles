#!/usr/bin/env python3
"""Fail if T3's settings files could leak a secret into this public repo.

T3 writes these files through the Stow links, so anything set in its UI lands
in git. It writes only keys that differ from its defaults, so a key appearing
for the first time means a setting changed and must be reviewed before it is
committed.

Usage: check-t3-settings.py [FILE...]
Picks the allowlist by file name. With no FILE, checks the repo's copies.
"""
import json
import re
import sys
from pathlib import Path

# Top-level keys reviewed as safe to publish, per file. Add a key only after
# checking what T3 stores under it.
ALLOWED = {
    "settings.json": {
        "favorites", "providerModelPreferences", "defaultModelSelection",
        "projectSettingsFolded", "idleCompaction", "autoResumeLimitedThreads",
        "linkedEnvironmentsEnabled", "sidebarAutoSettleOnMerge", "defaultTheme",
        "defaultThemeSetAt", "providerInstances",
    },
    "client-settings.json": {
        "notificationMode", "inAppNotificationsEnabled", "diffColorScheme",
        "chatWidth", "htmlPreviewWidth", "effortDisplay", "loadBalancingEnabled",
        "loadBalancingWeights", "appearanceContrast", "panelAnimationDurationMs",
        "browserDefaultViewport", "browserDefaultZoomFactor",
        "browserDefaultAppearance", "browserRecordingFrameRate",
        "browserRecordingShowKeyPresses", "browserRecordingShowMousePresses",
        "browserLinkTarget", "browserSearchEngine", "browserCustomSearchUrl",
        "browserAutoShowFloatingPreview", "browserProfiles",
        "browserDefaultProfileId", "confirmQuit", "confirmThreadArchive",
        "confirmTerminalClose", "confirmThreadDelete", "confirmThreadUnpin",
        "diffFilesCollapsed", "diffIgnoreWhitespace", "diffLayout",
        "environmentIdentificationMode", "glassOpacity", "fontSizeInterface",
        "fontSizePrompt", "fontSizeCode", "fontSizeTerminal", "fontFamilyCode",
        "fontFamilyComposer", "fontFamilySans", "fontFamilyTerminal",
        "fontSmoothing", "onboardingCompletedAt", "persistComposerContextStrip",
        "favorites", "providerModelPreferences", "pullRequestMergeMethodOverrides",
        "pullRequestLinksOpenInApp", "composerRichTextEnabled", "sendShortcut",
        "followUpBehavior", "sideThreadOpenTarget", "proactivePanelsEnabled",
        "showSkillsInSlashMenu", "boringSidebarEnabled",
        "boringSidebarMultilineRows", "toolCallVisibility",
        "screenReaderAnnouncements", "screenReaderWindowTitle",
        "threadDetailsUsageEnabled", "threadDetailsItems",
        "sidebarWorkingShelfEnabled", "sidebarProjectGroupingMode",
        "sidebarProjectGroupingOverrides", "sidebarProjectSortOrder",
        "sidebarThreadSortOrder", "timestampFormat", "voiceMicrophone",
        "voiceMicrophones", "voiceShortcutMode", "speechLanguage",
        "speechTranslateToEnglish", "speechCustomWords", "speechSilenceFiltering",
        "speechStreaming", "speechRemoveFillerWords", "speechPostProcessingPrompt",
        "speechCorrectionWord", "language", "snapShotEnabled",
        "snapShotIncludeAccessibility", "snapShotShortcut", "snapShotPlaySound",
        "snapShotSound", "snapShotFlash", "snapShotAnimations", "wordWrap",
        "mathRenderingEnabled",
    },
}

# T3 settings known to hold credentials, hosts or endpoints. They fail the
# allowlist anyway; naming them gives a clearer message.
SENSITIVE = {
    "cloudSpeechCredentials", "mcpServers", "deviceHosts", "easDeviceHosts",
    "simlockDeviceHosts", "secretProviders", "sourceControlHosts",
    "usageLimitSources", "observability",
}

SECRET_KEY = re.compile(
    r"pass(word|wd|phrase)|secret|token|api[-_]?key|credential|private[-_]?key"
    r"|cookie|bearer",
    re.IGNORECASE,
)


def has_value(value):
    # Booleans and numbers are settings such as token limits, not secrets.
    # Empty strings and containers are how T3 writes an unset field.
    if value is None or isinstance(value, (bool, int, float)):
        return False
    return value not in ("", [], {})


def secret_fields(value, path):
    if isinstance(value, dict):
        for key, child in value.items():
            child_path = f"{path}.{key}"
            if SECRET_KEY.search(key) and has_value(child):
                yield child_path
            else:
                yield from secret_fields(child, child_path)
    elif isinstance(value, list):
        for index, child in enumerate(value):
            yield from secret_fields(child, f"{path}[{index}]")


def problems(path):
    try:
        data = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError) as error:
        yield f"cannot read: {error}"
        return
    if not isinstance(data, dict):
        yield "top level is not a JSON object"
        return
    allowed = ALLOWED.get(path.name)
    if allowed is None:
        yield f"no allowlist for {path.name}"
        return
    for key, value in data.items():
        if key in SENSITIVE:
            if has_value(value):
                yield f"{key} holds credentials or hosts; clear it in T3"
            else:
                yield f"{key} is not reviewed; remove it"
        elif key not in allowed:
            yield (f"new top-level key {key!r}: review what it stores, then add "
                   f"it to ALLOWED in {Path(__file__).name}")
    instances = data.get("providerInstances")
    if isinstance(instances, dict):
        for name, instance in instances.items():
            if isinstance(instance, dict) and has_value(instance.get("environment")):
                yield f"providerInstances.{name}.environment is set; it can hold secrets"
    for field in secret_fields(data, ""):
        yield f"{field[1:]} looks like a secret"


def main(argv):
    repo = Path(__file__).resolve().parent.parent
    paths = [Path(arg) for arg in argv] or [
        repo / "home/.t3/userdata" / name for name in ALLOWED
    ]
    failed = False
    for path in paths:
        for problem in problems(path):
            print(f"{path}: {problem}", file=sys.stderr)
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
