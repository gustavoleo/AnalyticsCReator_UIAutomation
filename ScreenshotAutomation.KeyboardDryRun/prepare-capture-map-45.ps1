$SCRIPT_DIR = Split-Path -Parent $MyInvocation.MyCommand.Path
$OUTPUT_ROOT = "E:\Clients\AnalyticsCreator\Project\Screenshots\capture-map-45"
$MAP_PATH = Join-Path $SCRIPT_DIR "capture-map-45.json"
$CHECKLIST_PATH = Join-Path $SCRIPT_DIR "capture-checklist-45.csv"

if (-not (Test-Path $MAP_PATH)) {
    $MAP_PATH = Join-Path $SCRIPT_DIR "bin\Debug\capture-map-45.json"
}

if (-not (Test-Path $CHECKLIST_PATH)) {
    $CHECKLIST_PATH = Join-Path $SCRIPT_DIR "bin\Debug\capture-checklist-45.csv"
}

if (-not (Test-Path $MAP_PATH)) {
    Write-Host "ERROR: capture-map-45.json not found."
    pause
    exit 1
}

New-Item -ItemType Directory -Force -Path $OUTPUT_ROOT | Out-Null

$snagitRegistryPath = "HKCU:\Software\TechSmith\Snagit"
$snagitCatalogRoot = ($OUTPUT_ROOT.TrimEnd('\') + '\')
if (Test-Path $snagitRegistryPath) {
    Set-ItemProperty -Path $snagitRegistryPath -Name "CatalogFolder" -Value $snagitCatalogRoot
    Set-ItemProperty -Path $snagitRegistryPath -Name "LastLibraryFolderIndexed" -Value $snagitCatalogRoot
    Set-ItemProperty -Path $snagitRegistryPath -Name "AutoSaveImageTextCaptures" -Value 1
    Set-ItemProperty -Path $snagitRegistryPath -Name "AllowOverrideHotkeyAssignments" -Value 1
}

$map = Get-Content $MAP_PATH -Raw | ConvertFrom-Json
$runnerReady = @($map.screens | Where-Object { $_.runner_status -eq "runner-ready" })
$sourceMapped = @($map.screens | Where-Object { $_.runner_status -eq "source-mapped" })

Write-Host ""
Write-Host "AnalyticsCreator capture map prepared"
Write-Host ""
Write-Host "Display target: 4"
Write-Host "Snagit output root: $OUTPUT_ROOT"
Write-Host "Mapped screens: $($map.mapped_screen_count)"
Write-Host "Runner-ready screens: $($runnerReady.Count)"
Write-Host "Source-mapped screens: $($sourceMapped.Count)"
Write-Host ""
Write-Host "First runner-ready screens:"
$runnerReady | Select-Object -First 10 | ForEach-Object {
    Write-Host ("- " + $_.screen_id + " " + $_.screen_name)
}
Write-Host ""
Write-Host "Map file:"
Write-Host $MAP_PATH
Write-Host ""
Write-Host "Checklist file:"
Write-Host $CHECKLIST_PATH
Write-Host ""
pause
