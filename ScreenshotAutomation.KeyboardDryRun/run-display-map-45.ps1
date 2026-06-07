param(
    [string]$OutputRoot = "E:\Clients\AnalyticsCreator\Project\Screenshots\display-map-45",
    [string]$TargetDisplay = "4",
    [switch]$Clean,
    [switch]$NoPause
)

$ErrorActionPreference = "Stop"

function Resolve-RunnerPath {
    param([string]$ScriptDir)

    $localExe = Join-Path $ScriptDir "ScreenshotAutomation.KeyboardDryRun.exe"
    if (Test-Path $localExe) {
        return $localExe
    }

    $debugExe = Join-Path $ScriptDir "bin\Debug\ScreenshotAutomation.KeyboardDryRun.exe"
    if (Test-Path $debugExe) {
        return $debugExe
    }

    throw "Runner executable was not found. Build ScreenshotAutomation.KeyboardDryRun first."
}

function Resolve-ManifestPath {
    param([string]$ScriptDir)

    $localManifest = Join-Path $ScriptDir "display-map-45.json"
    if (Test-Path $localManifest) {
        return $localManifest
    }

    $debugManifest = Join-Path $ScriptDir "bin\Debug\display-map-45.json"
    if (Test-Path $debugManifest) {
        return $debugManifest
    }

    throw "display-map-45.json was not found."
}

function Resolve-AnalyticsCreatorShortcut {
    $shortcut = Join-Path $env:APPDATA "Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\AnalyticsCreator64.appref-ms"
    if (Test-Path $shortcut) {
        return $shortcut
    }

    $fallback = Join-Path $env:APPDATA "Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\AnalyticsCreator.appref-ms"
    if (Test-Path $fallback) {
        return $fallback
    }

    return $shortcut
}

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$exePath = Resolve-RunnerPath -ScriptDir $scriptDir
$manifestPath = Resolve-ManifestPath -ScriptDir $scriptDir
$appPath = Resolve-AnalyticsCreatorShortcut

if ($Clean -and (Test-Path $OutputRoot)) {
    Remove-Item -LiteralPath $OutputRoot -Recurse -Force
}

New-Item -ItemType Directory -Force -Path $OutputRoot | Out-Null

Write-Host ""
Write-Host "AnalyticsCreator 45-screen keyboard/display run"
Write-Host "Manifest: $manifestPath"
Write-Host "Output:   $OutputRoot"
Write-Host "Display:  $TargetDisplay"
Write-Host ""
Write-Host "Behavior:"
Write-Host "- Launches AnalyticsCreator64 from the pinned taskbar appref."
Write-Host "- Accepts the saved Login dialog."
Write-Host "- Connects to the saved Northwind repository when needed."
Write-Host "- Captures Display $TargetDisplay as PNG."
Write-Host "- Closes AnalyticsCreator after every capture."
Write-Host ""

& $exePath `
    --process-name=AnalyticsCreator64 `
    --app-path="$appPath" `
    --manifest="$manifestPath" `
    --output-root="$OutputRoot" `
    --staging-root="$OutputRoot" `
    --target-display="$TargetDisplay" `
    --capture-backend=display `
    --close-app-after-each-capture=true `
    --accept-login-dialog=true `
    --login-post-submit-delay-ms=5000 `
    --hide-console=false

$exitCode = $LASTEXITCODE

Write-Host ""
Write-Host "Exit code: $exitCode"
Write-Host "Run log:   $OutputRoot\run.json"
Write-Host "Verify:    $OutputRoot\verification.json"

if (-not $NoPause) {
    pause
}

exit $exitCode
