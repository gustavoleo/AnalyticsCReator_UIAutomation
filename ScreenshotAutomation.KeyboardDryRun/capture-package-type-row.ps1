param(
    [Parameter(Mandatory = $true)]
    [int]$WorkbookRow,

    [Parameter(Mandatory = $true)]
    [string]$PackageType,

    [Parameter(Mandatory = $true)]
    [int]$PackageTypeId,

    [int]$PackageId = 2,

    [string]$OutputRoot = "E:\DDD\GitHub\gizmosql\CaptureRunner\Output\reference-guide-ui\reference-guide-entity-types-native-live-20260606"
)

$ErrorActionPreference = "Stop"

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class PackageTypeMouseApi {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
    public const uint LEFTDOWN = 0x0002;
    public const uint LEFTUP = 0x0004;
}
"@

Import-Module SQLPS -DisableNameChecking

$ServerInstance = "HARBOURNE\ENT_DEV_25"
$RepositoryDatabase = "repo_Northwind"

function Invoke-RepoNonQuery {
    param([string]$Query)
    Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query $Query | Out-Null
}

function Get-MainState {
    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
    [PackageTypeMouseApi]::SetForegroundWindow($proc.MainWindowHandle) | Out-Null
    return [PSCustomObject]@{
        Process = $proc
        Root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
    }
}

function Find-ByAutomationId {
    param([System.Windows.Automation.AutomationElement]$Root, [string]$AutomationId)
    return $Root.FindFirst(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::AutomationIdProperty,
            $AutomationId))
}

function Find-ByNameAndType {
    param(
        [System.Windows.Automation.AutomationElement]$Root,
        [string]$Name,
        [System.Windows.Automation.ControlType]$ControlType
    )

    return $Root.FindFirst(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.AndCondition]::new(
            [System.Windows.Automation.PropertyCondition]::new(
                [System.Windows.Automation.AutomationElement]::NameProperty,
                $Name),
            [System.Windows.Automation.PropertyCondition]::new(
                [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
                $ControlType)))
}

function Invoke-Element {
    param([System.Windows.Automation.AutomationElement]$Element, [string]$Description)
    if (-not $Element) {
        throw "$Description not found"
    }

    $invokePattern = $null
    if (-not $Element.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$invokePattern)) {
        throw "$Description does not expose InvokePattern"
    }
    $invokePattern.Invoke()
    Start-Sleep -Milliseconds 1000
}

function Click-Element {
    param([System.Windows.Automation.AutomationElement]$Element)
    $rect = $Element.Current.BoundingRectangle
    $x = [int]($rect.Left + ($rect.Width / 2))
    $y = [int]($rect.Top + ($rect.Height / 2))
    [PackageTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    [PackageTypeMouseApi]::mouse_event([PackageTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 50
    [PackageTypeMouseApi]::mouse_event([PackageTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
}

function Click-No-If-Prompt {
    $state = Get-MainState
    $all = $state.Root.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition)

    for ($i = 0; $i -lt $all.Count; $i++) {
        $element = $all.Item($i)
        if ($element.Current.Name -eq "No" -and $element.Current.AutomationId -eq "7") {
            Click-Element -Element $element
            Start-Sleep -Milliseconds 1200
            return
        }
    }
}

function Open-PackagesList {
    $state = Get-MainState
    $back = Find-ByAutomationId -Root $state.Root -AutomationId "cmdBack"
    if ($back) {
        Invoke-Element -Element $back -Description "current detail cancel"
        Click-No-If-Prompt
    }

    $state = Get-MainState
    $etlTab = Find-ByNameAndType -Root $state.Root -Name "ETL" -ControlType ([System.Windows.Automation.ControlType]::TabItem)
    if (-not $etlTab) {
        throw "ETL tab not found"
    }

    $selectionPattern = $null
    if (-not $etlTab.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionPattern)) {
        throw "ETL tab does not expose SelectionItemPattern"
    }
    $selectionPattern.Select()
    Start-Sleep -Milliseconds 800

    $state = Get-MainState
    $packagesButton = Find-ByNameAndType -Root $state.Root -Name "Packages" -ControlType ([System.Windows.Automation.ControlType]::Button)
    Invoke-Element -Element $packagesButton -Description "Packages ribbon button"

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "dgPackages")) {
        throw "Packages list grid (dgPackages) not found"
    }
}

function Open-PackageRow {
    param(
        [int]$TargetPackageId,
        [string]$TargetPackageName
    )

    $state = Get-MainState
    $grid = Find-ByAutomationId -Root $state.Root -AutomationId "dgPackages"
    if (-not $grid) {
        throw "Packages list grid (dgPackages) not found"
    }

    $rows = $grid.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::DataItem))
    if ($rows.Count -lt 1) {
        throw "Packages list has no rows"
    }

    $row = $null
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $candidate = $rows.Item($i)
        $descendants = $candidate.FindAll(
            [System.Windows.Automation.TreeScope]::Descendants,
            [System.Windows.Automation.Condition]::TrueCondition)
        $hasNameChild = $false
        for ($j = 0; $j -lt $descendants.Count; $j++) {
            if ($descendants.Item($j).Current.Name -eq $TargetPackageName) {
                $hasNameChild = $true
                break
            }
        }

        if ($candidate.Current.Name -eq $TargetPackageId.ToString() -or $hasNameChild) {
            $row = $candidate
            break
        }
    }

    if (-not $row) {
        throw "Package list row for $TargetPackageName not found in visible rows"
    }

    $selectionItemPattern = $null
    if ($row.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionItemPattern)) {
        $selectionItemPattern.Select()
        Start-Sleep -Milliseconds 300
    }

    $rect = $row.Current.BoundingRectangle
    $x = [int]($rect.Left + 180)
    $y = [int]($rect.Top + ($rect.Height / 2))
    [PackageTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    1..2 | ForEach-Object {
        [PackageTypeMouseApi]::mouse_event([PackageTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 50
        [PackageTypeMouseApi]::mouse_event([PackageTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 90
    }
    Start-Sleep -Milliseconds 1800

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "txtType")) {
        throw "Package detail type field (txtType) did not appear after opening $TargetPackageName"
    }
}

function Save-FullscreenCapture {
    param([string]$Path)
    $state = Get-MainState
    $screen = [System.Windows.Forms.Screen]::FromHandle($state.Process.MainWindowHandle)
    $bounds = $screen.Bounds
    $bitmap = [System.Drawing.Bitmap]::new($bounds.Width, $bounds.Height)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    try {
        $graphics.CopyFromScreen($bounds.Left, $bounds.Top, 0, 0, $bounds.Size)
        $bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
    } finally {
        $graphics.Dispose()
        $bitmap.Dispose()
    }
    return $bounds
}

$slug = $PackageType.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
$slug = $slug.Trim('-')
$bundle = Join-Path $OutputRoot "reference-guide\entity-types\package-types\$slug"
New-Item -ItemType Directory -Force -Path $bundle | Out-Null

$original = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query "SELECT PackageID, PackageName, PackageTypeID FROM CFG.PACKAGES WHERE PackageID = $PackageId"
if (-not $original) {
    throw "PackageID $PackageId not found in $RepositoryDatabase.CFG.PACKAGES"
}

$originalPackageTypeId = [int]$original.PackageTypeID
$packageName = [string]$original.PackageName
$usedTemporaryState = $false

try {
    if ($originalPackageTypeId -ne $PackageTypeId) {
        Invoke-RepoNonQuery -Query "UPDATE CFG.PACKAGES SET PackageTypeID = $PackageTypeId WHERE PackageID = $PackageId"
        $usedTemporaryState = $true
    }

    Open-PackagesList
    Open-PackageRow -TargetPackageId $PackageId -TargetPackageName $packageName

    $exportPath = Join-Path $bundle "export.png"
    $bounds = Save-FullscreenCapture -Path $exportPath

    $report = [PSCustomObject]@{
        workbook_row = $WorkbookRow
        sub_section = "Package types"
        topic = $PackageType
        requested_package_type_id = $PackageTypeId
        capture_package_id = $PackageId
        capture_package_name = $packageName
        used_temporary_repository_state = $usedTemporaryState
        original_package_type_id = $originalPackageTypeId
        capture_scope = "fullscreen"
        capture_bounds = [PSCustomObject]@{
            left = $bounds.Left
            top = $bounds.Top
            width = $bounds.Width
            height = $bounds.Height
        }
        export_png = $exportPath
        source_snagx = $null
        status = "native_fullscreen_captured_missing_snagit_source"
        route = "Open app -> connect Northwind -> select ETL tab -> Packages -> open package row -> show DetailPackages.xaml with package type $PackageType -> capture the fullscreen"
    }

    $report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -Path (Join-Path $bundle "report.json")

    Write-Host "captured_row=$WorkbookRow"
    Write-Host "package_type=$PackageType"
    Write-Host "temporary_repository_state=$usedTemporaryState"
    Write-Host "export_png=$exportPath"
    Write-Host "bundle=$bundle"
} finally {
    if ($usedTemporaryState) {
        Invoke-RepoNonQuery -Query "UPDATE CFG.PACKAGES SET PackageTypeID = $originalPackageTypeId WHERE PackageID = $PackageId"
        Write-Host "restored_package_id=$PackageId original_package_type_id=$originalPackageTypeId"
    }
}
