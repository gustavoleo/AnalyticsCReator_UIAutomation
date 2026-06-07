param(
    [Parameter(Mandatory = $true)]
    [int]$WorkbookRow,

    [Parameter(Mandatory = $true)]
    [string]$TableType,

    [Parameter(Mandatory = $true)]
    [int]$TableTypeId,

    [int]$TableId = 3,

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
public static class TableTypeMouseApi {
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

function Invoke-RepoScalar {
    param([string]$Query)
    $result = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query $Query
    if ($null -eq $result) {
        return $null
    }
    return $result[0]
}

function Invoke-RepoNonQuery {
    param([string]$Query)
    Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query $Query | Out-Null
}

function Get-MainState {
    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
    [TableTypeMouseApi]::SetForegroundWindow($proc.MainWindowHandle) | Out-Null
    return [PSCustomObject]@{
        Process = $proc
        Root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
    }
}

function Find-ByAutomationId {
    param(
        [System.Windows.Automation.AutomationElement]$Root,
        [string]$AutomationId
    )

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
    param(
        [System.Windows.Automation.AutomationElement]$Element,
        [string]$Description
    )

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
    [TableTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    [TableTypeMouseApi]::mouse_event([TableTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 50
    [TableTypeMouseApi]::mouse_event([TableTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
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

function Open-TablesList {
    $state = Get-MainState
    $back = Find-ByAutomationId -Root $state.Root -AutomationId "cmdBack"
    if ($back) {
        Invoke-Element -Element $back -Description "current table detail cancel"
        Click-No-If-Prompt
    }

    $state = Get-MainState
    $dwhTab = Find-ByNameAndType -Root $state.Root -Name "DWH" -ControlType ([System.Windows.Automation.ControlType]::TabItem)
    if (-not $dwhTab) {
        throw "DWH tab not found"
    }

    $selectionPattern = $null
    if (-not $dwhTab.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionPattern)) {
        throw "DWH tab does not expose SelectionItemPattern"
    }
    $selectionPattern.Select()
    Start-Sleep -Milliseconds 800

    $state = Get-MainState
    $tablesButton = Find-ByNameAndType -Root $state.Root -Name "Tables" -ControlType ([System.Windows.Automation.ControlType]::Button)
    Invoke-Element -Element $tablesButton -Description "Tables ribbon button"

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "dgObjects")) {
        throw "Table list grid (dgObjects) not found"
    }
}

function Open-TableRowById {
    param([int]$TargetTableId)

    $state = Get-MainState
    $grid = Find-ByAutomationId -Root $state.Root -AutomationId "dgObjects"
    if (-not $grid) {
        throw "Table list grid (dgObjects) not found"
    }

    $rows = $grid.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::DataItem))
    if ($rows.Count -lt 1) {
        throw "Table list has no rows"
    }

    $row = $null
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $candidate = $rows.Item($i)
        if ($candidate.Current.Name -eq $TargetTableId.ToString()) {
            $row = $candidate
            break
        }
    }

    if (-not $row) {
        throw "Table list row for TableID $TargetTableId not found in visible rows"
    }

    $selectionItemPattern = $null
    if ($row.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionItemPattern)) {
        $selectionItemPattern.Select()
        Start-Sleep -Milliseconds 300
    }

    $rect = $row.Current.BoundingRectangle
    $x = [int]($rect.Left + 270)
    $y = [int]($rect.Top + ($rect.Height / 2))
    [TableTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    1..2 | ForEach-Object {
        [TableTypeMouseApi]::mouse_event([TableTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 50
        [TableTypeMouseApi]::mouse_event([TableTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 90
    }
    Start-Sleep -Milliseconds 2200

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "cboTableType")) {
        throw "Table type combo (cboTableType) did not appear after opening table row $TargetTableId"
    }
}

function Get-SelectedTableTypeLabel {
    $state = Get-MainState
    $combo = Find-ByAutomationId -Root $state.Root -AutomationId "cboTableType"
    if (-not $combo) {
        return $null
    }

    $expandPattern = $null
    if ($combo.TryGetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern, [ref]$expandPattern)) {
        $expandPattern.Expand()
        Start-Sleep -Milliseconds 500
    }

    $all = [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition)
    $labels = @()
    for ($i = 0; $i -lt $all.Count; $i++) {
        $candidate = $all.Item($i)
        if ($candidate.Current.ControlType -eq [System.Windows.Automation.ControlType]::Text -and
            $candidate.Current.BoundingRectangle.Width -gt 0 -and
            $candidate.Current.BoundingRectangle.Height -gt 0) {
            $name = $candidate.Current.Name
            if ($name -match "table|view|dimension|fact|DataVault|external|Persist|History|Hist") {
                $labels += $name
            }
        }
    }
    return ($labels | Select-Object -First 1)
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

$slug = $TableType.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
$slug = $slug.Trim('-')
$bundle = Join-Path $OutputRoot "reference-guide\entity-types\table-types\$slug"
New-Item -ItemType Directory -Force -Path $bundle | Out-Null

$original = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query "SELECT TableID, TableTypeID, Table_Name, SchemaID FROM CFG.TABLES WHERE TableID = $TableId"
if (-not $original) {
    throw "TableID $TableId not found in $RepositoryDatabase.CFG.TABLES"
}

$originalTableTypeId = [int]$original.TableTypeID
$originalTableName = [string]$original.Table_Name
$usedTemporaryState = $false

try {
    if ($originalTableTypeId -ne $TableTypeId) {
        Invoke-RepoNonQuery -Query "UPDATE CFG.TABLES SET TableTypeID = $TableTypeId WHERE TableID = $TableId"
        $usedTemporaryState = $true
    }

    Open-TablesList
    Open-TableRowById -TargetTableId $TableId

    $selectedLabel = Get-SelectedTableTypeLabel
    $exportPath = Join-Path $bundle "export.png"
    $bounds = Save-FullscreenCapture -Path $exportPath

    $report = [PSCustomObject]@{
        workbook_row = $WorkbookRow
        sub_section = "Table types"
        topic = $TableType
        selected_table_type = $selectedLabel
        requested_table_type_id = $TableTypeId
        capture_table_id = $TableId
        capture_table_name = $originalTableName
        used_temporary_repository_state = $usedTemporaryState
        original_table_type_id = $originalTableTypeId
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
        route = "Open app -> connect Northwind -> select DWH tab -> Tables -> open first table row -> show DetailObjects.xaml with Table type $TableType -> capture the fullscreen"
    }

    $report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -Path (Join-Path $bundle "report.json")

    Write-Host "captured_row=$WorkbookRow"
    Write-Host "selected_table_type=$selectedLabel"
    Write-Host "temporary_repository_state=$usedTemporaryState"
    Write-Host "export_png=$exportPath"
    Write-Host "bundle=$bundle"
} finally {
    if ($usedTemporaryState) {
        Invoke-RepoNonQuery -Query "UPDATE CFG.TABLES SET TableTypeID = $originalTableTypeId WHERE TableID = $TableId"
        Write-Host "restored_table_id=$TableId original_table_type_id=$originalTableTypeId"
    }
}
