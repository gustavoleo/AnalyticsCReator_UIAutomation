function Resolve-AnalyticsCreatorInstalledPath {
    $appsRoot = Join-Path $env:LOCALAPPDATA "Apps\2.0"
    if (-not (Test-Path $appsRoot)) {
        return $null
    }

    $candidates = Get-ChildItem -Path $appsRoot -Recurse -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -in @("AnalyticsCreator64.exe", "AnalyticsCreator.exe") } |
        Sort-Object @{ Expression = { if ($_.Name -eq "AnalyticsCreator64.exe") { 0 } else { 1 } } }, LastWriteTime -Descending

    return ($candidates | Select-Object -First 1).FullName
}

$process = Get-Process | Where-Object { $_.ProcessName -like "*AnalyticsCreator*" -or $_.Name -like "*AnalyticsCreator*" } | Select-Object -First 1
$appPath = Resolve-AnalyticsCreatorInstalledPath

if (-not $process -and -not $appPath) {
    Write-Host "ERROR: AnalyticsCreator is not running and no installed AnalyticsCreator executable was found."
    pause
    exit 1
}

# Set up paths
$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$OUTPUT_ROOT = "E:\Clients\AnalyticsCreator\Project\Screenshots\dry-run-5"
$STAGING_ROOT = $OUTPUT_ROOT
$TARGET_DISPLAY = "4"
$CAPTURE_EXTENSIONS = ".snagx,.snagproj,.png"

# Find executable
if (Test-Path "$SCRIPT_DIR\ScreenshotAutomation.KeyboardDryRun.exe") {
    $EXE_PATH = "$SCRIPT_DIR\ScreenshotAutomation.KeyboardDryRun.exe"
    $MANIFEST_PATH = "$SCRIPT_DIR\dry-run-5.json"
} else {
    $EXE_PATH = "$SCRIPT_DIR\bin\Debug\ScreenshotAutomation.KeyboardDryRun.exe"
    $MANIFEST_PATH = "$SCRIPT_DIR\bin\Debug\dry-run-5.json"
}

if (-not (Test-Path $EXE_PATH)) {
    Write-Host "ERROR: Dry-run executable not found: $EXE_PATH"
    pause
    exit 1
}

if (-not (Test-Path $MANIFEST_PATH)) {
    Write-Host "ERROR: Dry-run manifest not found: $MANIFEST_PATH"
    pause
    exit 1
}

# Create output directories if they don't exist
New-Item -ItemType Directory -Force -Path $OUTPUT_ROOT | Out-Null
New-Item -ItemType Directory -Force -Path $STAGING_ROOT | Out-Null

# Align Snagit library/raw capture location with the automation output folder.
$snagitRegistryPath = "HKCU:\Software\TechSmith\Snagit"
$snagitCatalogRoot = ($OUTPUT_ROOT.TrimEnd('\') + '\')
if (Test-Path $snagitRegistryPath) {
    Set-ItemProperty -Path $snagitRegistryPath -Name "CatalogFolder" -Value $snagitCatalogRoot
    Set-ItemProperty -Path $snagitRegistryPath -Name "LastLibraryFolderIndexed" -Value $snagitCatalogRoot
    Set-ItemProperty -Path $snagitRegistryPath -Name "AutoSaveImageTextCaptures" -Value 1
    Set-ItemProperty -Path $snagitRegistryPath -Name "AllowOverrideHotkeyAssignments" -Value 1
}

Write-Host ""
Write-Host "AnalyticsCreator keyboard dry run"
Write-Host ""
Write-Host "Required before continuing:"
Write-Host "1. AnalyticsCreator is on its main window and ready for capture."
Write-Host "2. Snagit is running with hotkey Ctrl+Shift+Alt+5 for Display $TARGET_DISPLAY."
Write-Host "3. Snagit raw capture folder is set to $OUTPUT_ROOT."
Write-Host "4. No modal dialog is left open."
Write-Host ""

if ($process) {
    Write-Host "Using running AnalyticsCreator process: $($process.ProcessName) (PID: $($process.Id))"
} else {
    Write-Host "AnalyticsCreator is not running. The runner will launch:"
    Write-Host $appPath
    Write-Host ""
    Write-Host "If login or repository prompts appear after launch, complete them before the runner starts."
    pause
}

$processName = if ($process) { $process.ProcessName } elseif ($appPath) { [System.IO.Path]::GetFileNameWithoutExtension($appPath) } else { "AnalyticsCreator" }

& $EXE_PATH --process-name="$processName" --app-path="$appPath" --manifest="$MANIFEST_PATH" --output-root="$OUTPUT_ROOT" --staging-root="$STAGING_ROOT" --capture-extensions="$CAPTURE_EXTENSIONS" --target-display="$TARGET_DISPLAY" --hide-console=false

$EXIT_CODE = $LASTEXITCODE

Write-Host ""
Write-Host "Exit code: $EXIT_CODE"
Write-Host "Log file: $OUTPUT_ROOT\run.json"
pause

exit $EXIT_CODE
