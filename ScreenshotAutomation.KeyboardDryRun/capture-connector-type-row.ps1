param(
    [Parameter(Mandatory = $true)]
    [int]$WorkbookRow,

    [Parameter(Mandatory = $true)]
    [string]$ConnectorType,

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
public static class CaptureMouseApi {
    [DllImport("user32.dll")]
    public static extern bool SetCursorPos(int X, int Y);
    [DllImport("user32.dll")]
    public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
    public const uint LEFTDOWN = 0x0002;
    public const uint LEFTUP = 0x0004;
}
"@

$ConnectorOrder = @(
    "MSSQL",
    "Oracle",
    "CSV",
    "Excel",
    "Access",
    "OLEDB",
    "SAP",
    "ODBC",
    "Direct",
    "OLEDB.NET",
    "Azure BLOB",
    "Odata"
)

function Get-MainRoot {
    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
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

    $nameCondition = [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::NameProperty,
        $Name)
    $typeCondition = [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        $ControlType)

    return $Root.FindFirst(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.AndCondition]::new($nameCondition, $typeCondition))
}

function Invoke-Element {
    param(
        [System.Windows.Automation.AutomationElement]$Element,
        [string]$Description
    )

    $invokePattern = $null
    if (-not $Element.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$invokePattern)) {
        throw "$Description does not expose InvokePattern"
    }

    $invokePattern.Invoke()
}

function Select-SourcesTab {
    $state = Get-MainRoot
    $sources = Find-ByNameAndType -Root $state.Root -Name "Sources" -ControlType ([System.Windows.Automation.ControlType]::TabItem)
    if (-not $sources) {
        throw "Sources tab not found"
    }

    $selectionPattern = $null
    if (-not $sources.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionPattern)) {
        throw "Sources tab does not expose SelectionItemPattern"
    }

    $selectionPattern.Select()
    Start-Sleep -Milliseconds 800
}

function Open-ConnectorDetail {
    $state = Get-MainRoot
    if (Find-ByAutomationId -Root $state.Root -AutomationId "cboType") {
        return
    }

    Select-SourcesTab

    $state = Get-MainRoot
    $connectorsButton = Find-ByNameAndType -Root $state.Root -Name "Connectors" -ControlType ([System.Windows.Automation.ControlType]::Button)
    if (-not $connectorsButton) {
        throw "Connectors ribbon button not found"
    }

    Invoke-Element -Element $connectorsButton -Description "Connectors ribbon button"
    Start-Sleep -Milliseconds 1200

    $state = Get-MainRoot
    $newButton = Find-ByAutomationId -Root $state.Root -AutomationId "cmdNew"
    if (-not $newButton) {
        throw "Connector list New button (cmdNew) not found"
    }

    Invoke-Element -Element $newButton -Description "Connector list New button"
    Start-Sleep -Milliseconds 1200
}

function Select-ConnectorType {
    param([string]$Value)

    $state = Get-MainRoot
    $combo = Find-ByAutomationId -Root $state.Root -AutomationId "cboType"
    if (-not $combo) {
        throw "Connector type combo (cboType) not found"
    }

    $expandPattern = $null
    if (-not $combo.TryGetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern, [ref]$expandPattern)) {
        throw "Connector type combo does not expose ExpandCollapsePattern"
    }

    $expandPattern.Expand()
    Start-Sleep -Milliseconds 500

    $all = [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition)

    $target = $null
    $normalizedValue = $Value.ToUpperInvariant()
    for ($i = 0; $i -lt $all.Count; $i++) {
        $candidate = $all.Item($i)
        if ($candidate.Current.ControlType -ne [System.Windows.Automation.ControlType]::Text) {
            continue
        }

        if ($candidate.Current.Name.ToUpperInvariant() -eq $normalizedValue -and
            $candidate.Current.BoundingRectangle.Width -gt 0 -and
            $candidate.Current.BoundingRectangle.Height -gt 0) {
            $target = $candidate
            break
        }
    }

    if (-not $target) {
        throw "Connector type item '$Value' not found"
    }

    $rect = $target.Current.BoundingRectangle
    $x = [int]($rect.Left + ($rect.Width / 2))
    $y = [int]($rect.Top + ($rect.Height / 2))
    [CaptureMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    [CaptureMouseApi]::mouse_event([CaptureMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 50
    [CaptureMouseApi]::mouse_event([CaptureMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 800
}

function Get-SelectedConnectorType {
    $state = Get-MainRoot
    $combo = Find-ByAutomationId -Root $state.Root -AutomationId "cboType"
    if (-not $combo) {
        return $null
    }

    $selectionPattern = $null
    if (-not $combo.TryGetCurrentPattern([System.Windows.Automation.SelectionPattern]::Pattern, [ref]$selectionPattern)) {
        return $null
    }

    $items = @()
    foreach ($item in $selectionPattern.Current.GetSelection()) {
        $items += $item.Current.Name
    }

    $selected = ($items -join ",")
    $selectedNumber = 0
    if ([int]::TryParse($selected, [ref]$selectedNumber) -and
        $selectedNumber -ge 1 -and
        $selectedNumber -le $ConnectorOrder.Count) {
        return $ConnectorOrder[$selectedNumber - 1]
    }

    return $selected
}

function Save-FullscreenCapture {
    param([string]$Path)

    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
    $screen = [System.Windows.Forms.Screen]::FromHandle($proc.MainWindowHandle)
    if (-not $screen) {
        $screen = [System.Windows.Forms.Screen]::AllScreens |
            Sort-Object { $_.Bounds.Width * $_.Bounds.Height } -Descending |
            Select-Object -First 1
    }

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

$slug = $ConnectorType.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
$slug = $slug.Trim('-')
$bundle = Join-Path $OutputRoot "reference-guide\entity-types\connector-types\$slug"
New-Item -ItemType Directory -Force -Path $bundle | Out-Null

Open-ConnectorDetail
Select-ConnectorType -Value $ConnectorType
$selected = Get-SelectedConnectorType
if ($selected -ne $ConnectorType) {
    throw "Selected connector type mismatch. Expected '$ConnectorType', got '$selected'."
}

$exportPath = Join-Path $bundle "export.png"
$bounds = Save-FullscreenCapture -Path $exportPath

$report = [PSCustomObject]@{
    workbook_row = $WorkbookRow
    sub_section = "Connector types"
    topic = $ConnectorType
    selected_connector_type = $selected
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
    route = "Open app -> connect Northwind -> select Sources tab -> Connectors -> New -> set Connector type dropdown to $ConnectorType -> capture the fullscreen"
}

$report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -Path (Join-Path $bundle "report.json")

Write-Host "captured_row=$WorkbookRow"
Write-Host "selected_connector_type=$selected"
Write-Host "export_png=$exportPath"
Write-Host "bundle=$bundle"
