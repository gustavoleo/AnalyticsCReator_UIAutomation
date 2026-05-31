# Next Actions For AnalyticsCreator Screenshot Automation

## Current Result

A complete 45-file evidence pass exists:

```text
E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45
```

It contains:

- `45` PNG files
- `run.json`
- `verification.json`

All PNG files are `3840 x 2160` and use reference-style lowercase names.

## Step By Step: Verify Current Output

1. Open the output folder.

```powershell
explorer.exe "E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45"
```

2. Confirm file count and dimensions.

```powershell
$root = "E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45"
(Get-ChildItem $root -Filter *.png).Count
Get-Content "$root\verification.json"
```

3. Confirm there are no leftover processes.

```powershell
Get-Process AnalyticsCreator*,ScreenshotAutomation.KeyboardDryRun -ErrorAction SilentlyContinue
```

Expected result: no process output.

## Step By Step: Run The 45-Screen Batch Again

1. Build the runner.

```powershell
& "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\MSBuild.exe" "E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\ScreenshotAutomation.KeyboardDryRun.csproj" /t:Build /p:Configuration=Debug /p:Platform=x86 /v:minimal
```

2. Run the batch.

```powershell
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\run-display-map-45.ps1 -Clean -NoPause
```

3. Review:

```powershell
Get-Content "E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45\run.json"
Get-Content "E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45\verification.json"
```

## Step By Step: Fix The Nine Mismatches

1. Read current mismatch report.

```powershell
Get-Content "E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45\verification.json"
```

2. Pick one mismatch.

Recommended first target:

```text
04-load-project-folder-dialog.png
```

3. Create a small probe manifest with only that screen.

Use this pattern:

```json
{
  "steps": [
    {
      "name": "04-load-project-folder-dialog",
      "keys": [
        "Alt+1",
        "Ctrl+Tab",
        "Ctrl+Tab",
        "Ctrl+Tab",
        "Enter",
        "Sleep:1500"
      ],
      "expected_window_title": "*",
      "capture_filename": "04-load-project-folder-dialog.png",
      "close_after_capture": true,
      "timeout_ms": 8000
    }
  ]
}
```

4. Run only the probe.

```powershell
$exe = "E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\bin\Debug\ScreenshotAutomation.KeyboardDryRun.exe"
$manifest = "E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\probe-04.json"
$output = "E:\Clients\AnalyticsCreator\Project\Screenshots\probe-04"
$appRef = "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\AnalyticsCreator64.appref-ms"
& $exe --process-name=AnalyticsCreator64 --app-path="$appRef" --manifest="$manifest" --output-root="$output" --target-display=4 --capture-backend=display --close-app-after-each-capture=true --accept-login-dialog=true --hide-console=false
```

5. Inspect `probe-04\run.json`.

6. If the title is correct, patch `display-map-45.json`.

7. Repeat for each mismatch.

8. Rerun the full 45-screen batch only after the small probes pass.

## Step By Step: Restore True Snagit Capture

The current successful batch used the `display` backend because Snagit hotkey capture did not produce output.

1. Open Snagit Capture manually.

2. Create or edit preset:

```text
name: ac_refguide_4k_png
capture type: image
region: Display 4 or active window, depending on target
output: direct file save
editor: disabled
folder: E:\Clients\AnalyticsCreator\Project\Screenshots\snagit-staging
hotkey: Ctrl+Shift+Alt+5
```

3. Test manually.

Press:

```text
Ctrl+Shift+Alt+5
```

Expected: a new `.snagx`, `.snagproj`, or `.png` appears in the staging folder.

4. Run one screen with Snagit backend.

```powershell
$exe = "E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\bin\Debug\ScreenshotAutomation.KeyboardDryRun.exe"
$manifest = "E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\display-smoke-one.json"
$output = "E:\Clients\AnalyticsCreator\Project\Screenshots\snagit-smoke"
$staging = "E:\Clients\AnalyticsCreator\Project\Screenshots\snagit-staging"
$appRef = "$env:APPDATA\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\AnalyticsCreator64.appref-ms"
& $exe --process-name=AnalyticsCreator64 --app-path="$appRef" --manifest="$manifest" --output-root="$output" --staging-root="$staging" --target-display=4 --capture-backend=snagit --hotkey="Ctrl+Shift+Alt+5" --close-app-after-each-capture=true --accept-login-dialog=true --hide-console=false
```

5. Do not mark Snagit as working until `run.json` shows success and the output file came from the Snagit staging folder.

## Prompt For The Next Agent: Continue Route Fixes

```text
Use the AnalyticsCreator screenshot automation docs in:
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun

Read AGENTS.md and NEXT_ACTIONS.md first.

Current completed evidence output:
E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45

Task:
Fix the nine route mismatches listed in verification.json.
Do not rerun the full 45-screen batch until each corrected route has passed as a one-screen probe.
Preserve lowercase reference filenames.
Keep close-app-after-each-capture=true.
Use keyboard automation only.
```

## Prompt For The Next Agent: Restore Snagit

```text
Use the AnalyticsCreator screenshot automation docs in:
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun

Task:
Make Snagit preset hotkey capture work for the runner.
Verify the preset Ctrl+Shift+Alt+5 creates a file in:
E:\Clients\AnalyticsCreator\Project\Screenshots\snagit-staging

Then run display-smoke-one.json with --capture-backend=snagit.
Do not claim success unless run.json shows success and the output file is produced by Snagit.
```

## Prompt For The Next Agent: Promote To Publication Assets

```text
Use the CaptureRunner screenshot skill.

Task:
Treat display-map-45 PNG files as evidence only.
Create a publication plan that captures the approved routes with Snagit .snagx editable source packages.
Each publication image must have a matching .snagx source, exported PNG, and review metadata.
Do not publish display-backend PNG files directly unless the user explicitly accepts evidence quality.
```
