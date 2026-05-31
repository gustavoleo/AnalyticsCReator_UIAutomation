# ScreenshotAutomation.KeyboardDryRun

Keyboard-only screenshot runner for AnalyticsCreator reference-guide evidence capture.

This runner exists because the earlier FlaUI/UIA3 approach was unreliable for this workflow. It uses foreground keyboard automation, top-level window titles, saved-login handling, deterministic output names, and either a display capture backend or a Snagit hotkey backend.

## Current Best Command

```powershell
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\run-display-map-45.ps1 -Clean -NoPause
```

## Current Verified Output

```text
E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45
```

Current verification:

- `45` PNG files
- all `3840 x 2160`
- filenames match reference lowercase screen names
- `run.json` status is `success`
- `verification.json` documents the remaining mismatches
- AnalyticsCreator is closed after each capture

## Important Limitation

The current successful 45-screen pass used:

```text
--capture-backend=display
```

It did not use Snagit because the Snagit preset hotkey was not bound to a working output flow. These PNGs are evidence assets, not publication-approved wiki assets.

For publication, restore Snagit `.snagx` capture first and follow the CaptureRunner screenshot skill.

## Main Files

```text
Program.cs                 Runner implementation
App.config                 Default runner settings
display-map-45.json        Current 45-screen manifest
capture-checklist-45.csv   Reference filename and screen list
capture-map-45.json        Source-backed screen map
run-display-map-45.ps1     One-command 45-screen runner
AGENTS.md                  Agent rules and current state
NEXT_ACTIONS.md            Step-by-step continuation guide and prompts
```

## Runner Help

```powershell
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\bin\Debug\ScreenshotAutomation.KeyboardDryRun.exe --help
```

## Manifest Token Examples

```text
Esc
Enter
Tab
Right
Left
Up
Down
F10
Ctrl+F
Alt+1
Shift+Tab
Sleep:7000
WaitWindow:Connect to repository
FocusWindow:Connect to repository
```

## Step By Step

Read:

```text
NEXT_ACTIONS.md
```

That file contains the exact next prompts for route fixing, Snagit restoration, and publication promotion.
