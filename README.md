# AnalyticsCreator UI Automation

Automation assets for mapping and capturing AnalyticsCreator reference-guide screenshots.

## Current Version

This branch adds a segregated keyboard-only evidence capture package:

```text
ScreenshotAutomation.KeyboardDryRun/
ScreenshotEvidence/display-map-45/
```

The evidence bundle contains:

- `45` PNG screenshots
- `run.json`
- `verification.json`

The screenshots were captured from Display 4 at `3840 x 2160`.

## Important Capture Status

The current 45-screen pass used the `display` backend, not Snagit. Treat these PNG files as evidence assets until the Snagit `.snagx` workflow is restored and reviewed.

Start with:

```text
ScreenshotAutomation.KeyboardDryRun/README.md
ScreenshotAutomation.KeyboardDryRun/AGENTS.md
ScreenshotAutomation.KeyboardDryRun/NEXT_ACTIONS.md
ScreenshotEvidence/display-map-45/README.md
```

## Run The 45-Screen Evidence Batch

From Windows PowerShell:

```powershell
.\ScreenshotAutomation.KeyboardDryRun\run-display-map-45.ps1 -Clean -NoPause
```

## Existing CaptureRunner

The original UIA/FlaUI scanner remains under:

```text
CaptureRunner/
```

Use `ScreenshotAutomation.KeyboardDryRun` for the current keyboard-only evidence workflow.
