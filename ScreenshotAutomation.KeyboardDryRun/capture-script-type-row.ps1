param(
    [Parameter(Mandatory = $true)]
    [int]$WorkbookRow,

    [Parameter(Mandatory = $true)]
    [string]$ScriptType,

    [Parameter(Mandatory = $true)]
    [int]$ScriptTypeId,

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
public static class ScriptTypeMouseApi {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
    public const uint LEFTDOWN = 0x0002;
    public const uint LEFTUP = 0x0004;
}
"@

function Get-MainState {
    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
    [ScriptTypeMouseApi]::SetForegroundWindow($proc.MainWindowHandle) | Out-Null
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
    [ScriptTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    [ScriptTypeMouseApi]::mouse_event([ScriptTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 50
    [ScriptTypeMouseApi]::mouse_event([ScriptTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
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

function Open-ScriptDetail {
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
    $scriptsButton = Find-ByNameAndType -Root $state.Root -Name "Scripts" -ControlType ([System.Windows.Automation.ControlType]::Button)
    Invoke-Element -Element $scriptsButton -Description "Scripts ribbon button"

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "dgScripts")) {
        throw "Scripts list grid (dgScripts) not found"
    }

    $newButton = Find-ByAutomationId -Root $state.Root -AutomationId "cmdNewScript"
    Invoke-Element -Element $newButton -Description "New script button"

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "cboScriptType")) {
        throw "Script type combo (cboScriptType) not found after opening DetailScript.xaml"
    }
}

function Select-ScriptType {
    param([string]$TargetName)

    $state = Get-MainState
    $combo = Find-ByAutomationId -Root $state.Root -AutomationId "cboScriptType"
    if (-not $combo) {
        throw "Script type combo not found"
    }

    $expandPattern = $null
    if ($combo.TryGetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern, [ref]$expandPattern)) {
        $expandPattern.Expand()
        Start-Sleep -Milliseconds 500
    }

    $all = [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition)
    for ($i = 0; $i -lt $all.Count; $i++) {
        $candidate = $all.Item($i)
        if ($candidate.Current.Name -eq $TargetName -and
            $candidate.Current.BoundingRectangle.Width -gt 0 -and
            $candidate.Current.BoundingRectangle.Height -gt 0) {
            Click-Element -Element $candidate
            Start-Sleep -Milliseconds 700
            return
        }
    }
    throw "Script type option '$TargetName' not found"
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

$slug = $ScriptType.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
$slug = $slug.Trim('-')
$bundle = Join-Path $OutputRoot "reference-guide\entity-types\sql-script-types\$slug"
New-Item -ItemType Directory -Force -Path $bundle | Out-Null

Open-ScriptDetail
Select-ScriptType -TargetName $ScriptType

$exportPath = Join-Path $bundle "export.png"
$bounds = Save-FullscreenCapture -Path $exportPath

$report = [PSCustomObject]@{
    workbook_row = $WorkbookRow
    sub_section = "SQL Script types"
    topic = $ScriptType
    requested_script_type_id = $ScriptTypeId
    used_unsaved_detail_page = $true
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
    route = "Open app -> connect Northwind -> select ETL tab -> Scripts -> New -> select Script type $ScriptType -> capture the fullscreen"
}

$report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -Path (Join-Path $bundle "report.json")

Write-Host "captured_row=$WorkbookRow"
Write-Host "script_type=$ScriptType"
Write-Host "export_png=$exportPath"
Write-Host "bundle=$bundle"
