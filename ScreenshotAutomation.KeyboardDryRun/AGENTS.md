# AnalyticsCreator Screenshot Automation Agent Notes

## Mission

Maintain and run the keyboard-only screenshot automation for AnalyticsCreator reference-guide capture.

The current production evidence lane is:

- runner: `ScreenshotAutomation.KeyboardDryRun.exe`
- manifest: `display-map-45.json`
- output: `E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45`
- target display: Display 4, `3840 x 2160`
- app: `AnalyticsCreator64.appref-ms`, resolved to the installed ClickOnce EXE
- repository: saved `Northwind` repository
- capture backend: `display`

## Non-Negotiable Rules

- Close AnalyticsCreator after every screen capture.
- Preserve reference-based filenames using lowercase screen names, for example `17-list-connectors.png`.
- Do not rename output files to generic names.
- Treat display-backend PNG files as evidence, not final publication assets.
- Do not claim Snagit success unless the Snagit preset actually produces `.snagx` or PNG output from its hotkey.
- Log every run with `run.json`.
- Keep `verification.json` current after each 45-screen run.

## Known Current State

The latest completed evidence run is:

```text
E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45
```

Verification summary:

- `run.json` status: `success`
- PNG count: `45`
- dimensions: `3840 x 2160`
- Display: `#4 \\.\DISPLAY5 [0,0 3840x2160] primary`
- process cleanup: no AnalyticsCreator or runner process remained at final check
- mismatch count: `9`

The mismatch list is stored in:

```text
E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45\verification.json
```

## Working Keyboard Patterns

### Start And Login

The runner resolves the pinned taskbar shortcut:

```text
C:\Users\lainoborgo\AppData\Roaming\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\AnalyticsCreator64.appref-ms
```

It then resolves to the installed ClickOnce EXE and starts it with the EXE folder as working directory. This avoids the `.\x64\librfc32.dll` path error.

The saved login dialog is accepted by detecting the top-level `Login` window and pressing `Enter`.

### Connect To Northwind

The stable keyboard connection sequence is:

```text
Alt+1
Ctrl+Tab
Ctrl+Tab
Right
Enter
WaitWindow:Connect to repository
FocusWindow:Connect to repository
Enter
Sleep:7000
```

After success, the foreground title usually contains:

```text
[HARBOURNE\ENT_DEV_25]\[Northwind]
```

### Connected Ribbon Navigation

After connecting:

```text
F10
Right repeated N times to the target tab
Down
Right repeated N times to the target button
Enter
Sleep:2000
```

Known tab offsets from File:

```text
Sources: 1
DWH: 2
Data mart: 3
ETL: 4
Deployment: 5
Options: 6
Help: 7
```

## Commands

Build:

```powershell
& "C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\MSBuild.exe" "E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\ScreenshotAutomation.KeyboardDryRun.csproj" /t:Build /p:Configuration=Debug /p:Platform=x86 /v:minimal
```

Show runner help:

```powershell
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\bin\Debug\ScreenshotAutomation.KeyboardDryRun.exe --help
```

Run 45-screen display evidence pass:

```powershell
E:\Clients\AnalyticsCreator\Project\SourceCode_Version_3_7_0_7\ScreenshotAutomation.KeyboardDryRun\run-display-map-45.ps1 -Clean -NoPause
```

## What To Fix Next

Prioritize the nine mismatches listed in `verification.json`.

Do not rerun all 45 until the route corrections are in `display-map-45.json`. Instead, make a small probe manifest, test only the target routes, then patch the main manifest.

The biggest blockers are:

- File-tab folder/file dialog routes use unstable focus order.
- `Reference diagram` needs a real object/context selection route.
- `Help` is not exposed by the current ribbon XAML, even though `cmdHelp` exists in code.
- `List tests` is reachable from the tree context menu, not from the ribbon.
- Snagit preset hotkey is not bound yet.
