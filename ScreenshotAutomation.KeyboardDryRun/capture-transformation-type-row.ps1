param(
    [Parameter(Mandatory = $true)]
    [int]$WorkbookRow,

    [Parameter(Mandatory = $true)]
    [string]$TransformationType,

    [Parameter(Mandatory = $true)]
    [int]$TransformationTypeId,

    [int]$TransformationId = 5,

    [int]$TransformationTableId = 1,

    [ValidateSet("TransformationType", "TransformationHistorizationType", "JoinHistorizationType")]
    [string]$VariantKind = "TransformationType",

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
public static class TransformationTypeMouseApi {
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

if ($VariantKind -eq "JoinHistorizationType") {
    $VariantSubSection = "Join historization types"
    $VariantFolder = "join-historization-types"
    $VariantIdColumn = "JoinHistTypeID"
    $DetailComboAutomationId = "dgTables"
    $VariantRouteLabel = "JoinHistType"
} elseif ($VariantKind -eq "TransformationHistorizationType") {
    $VariantSubSection = "Transformation historization types"
    $VariantFolder = "transformation-historization-types"
    $VariantIdColumn = "TransHistTypeID"
    $DetailComboAutomationId = "cboTransHistType"
    $VariantRouteLabel = "Hist Type"
} else {
    $VariantSubSection = "Transformation types"
    $VariantFolder = "transformation-types"
    $VariantIdColumn = "TransTypeID"
    $DetailComboAutomationId = "cboTransType"
    $VariantRouteLabel = "TransType"
}

function Invoke-RepoNonQuery {
    param([string]$Query)
    Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query $Query | Out-Null
}

function Get-MainState {
    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
    [TransformationTypeMouseApi]::SetForegroundWindow($proc.MainWindowHandle) | Out-Null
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

function Find-ButtonNameLike {
    param(
        [System.Windows.Automation.AutomationElement]$Root,
        [string]$Pattern
    )

    $buttons = $Root.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::Button))
    for ($i = 0; $i -lt $buttons.Count; $i++) {
        $button = $buttons.Item($i)
        if ($button.Current.Name -match $Pattern) {
            return $button
        }
    }
    return $null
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
    [TransformationTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    [TransformationTypeMouseApi]::mouse_event([TransformationTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 50
    [TransformationTypeMouseApi]::mouse_event([TransformationTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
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

function Open-TransformationsList {
    $state = Get-MainState
    $back = Find-ByAutomationId -Root $state.Root -AutomationId "cmdBack"
    if ($back) {
        Invoke-Element -Element $back -Description "current transformation detail cancel"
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
    $transformationsButton = Find-ButtonNameLike -Root $state.Root -Pattern "Transfor"
    Invoke-Element -Element $transformationsButton -Description "Transformations ribbon button"

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "dgTransformations")) {
        throw "Transformations list grid (dgTransformations) not found"
    }
}

function Open-TransformationRowById {
    param(
        [int]$TargetTransformationId,
        [string]$TargetTransformationName
    )

    $state = Get-MainState
    $grid = Find-ByAutomationId -Root $state.Root -AutomationId "dgTransformations"
    if (-not $grid) {
        throw "Transformations list grid (dgTransformations) not found"
    }

    $rows = $grid.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::DataItem))
    if ($rows.Count -lt 1) {
        throw "Transformations list has no rows"
    }

    $row = $null
    for ($i = 0; $i -lt $rows.Count; $i++) {
        $candidate = $rows.Item($i)
        if ($candidate.Current.Name -eq $TargetTransformationId.ToString() -or
            $candidate.Current.Name -eq $TargetTransformationName) {
            $row = $candidate
            break
        }
    }

    if (-not $row) {
        throw "Transformations list row for TransformationID $TargetTransformationId ($TargetTransformationName) not found in visible rows"
    }

    $selectionItemPattern = $null
    if ($row.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionItemPattern)) {
        $selectionItemPattern.Select()
        Start-Sleep -Milliseconds 300
    }

    $rect = $row.Current.BoundingRectangle
    $x = [int]($rect.Left + 270)
    $y = [int]($rect.Top + ($rect.Height / 2))
    [TransformationTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    1..2 | ForEach-Object {
        [TransformationTypeMouseApi]::mouse_event([TransformationTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 50
        [TransformationTypeMouseApi]::mouse_event([TransformationTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 90
    }
    Start-Sleep -Milliseconds 2400

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId $DetailComboAutomationId)) {
        throw "Transformation variant combo ($DetailComboAutomationId) did not appear after opening transformation row $TargetTransformationId"
    }
}

function Get-SelectedTransformationTypeLabel {
    $state = Get-MainState
    $combo = Find-ByAutomationId -Root $state.Root -AutomationId $DetailComboAutomationId
    if (-not $combo) {
        return $null
    }

    $valuePattern = $null
    if ($combo.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$valuePattern)) {
        $value = $valuePattern.Current.Value
        if (-not [string]::IsNullOrWhiteSpace($value)) {
            return $value
        }
    }

    if (-not [string]::IsNullOrWhiteSpace($combo.Current.Name)) {
        return $combo.Current.Name
    }

    return $TransformationType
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

$slug = $TransformationType.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
$slug = $slug.Trim('-')
$bundle = Join-Path $OutputRoot "reference-guide\entity-types\$VariantFolder\$slug"
New-Item -ItemType Directory -Force -Path $bundle | Out-Null

if ($VariantKind -eq "JoinHistorizationType") {
    $original = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query "SELECT tt.TransTableID, tt.TransformationID, tt.JoinHistTypeID, t.Transformation_Name FROM CFG.TRANSFORMATION_TABLES tt INNER JOIN CFG.TRANSFORMATIONS t ON t.TransformationID = tt.TransformationID WHERE tt.TransTableID = $TransformationTableId"
    if (-not $original) {
        throw "TransTableID $TransformationTableId not found in $RepositoryDatabase.CFG.TRANSFORMATION_TABLES"
    }
    $TransformationId = [int]$original.TransformationID
    $originalTransformationTypeId = [int]$original.JoinHistTypeID
    $originalTransformationName = [string]$original.Transformation_Name
} else {
    $original = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query "SELECT TransformationID, Transformation_Name, TransTypeID, TransHistTypeID, SchemaID FROM CFG.TRANSFORMATIONS WHERE TransformationID = $TransformationId"
    if (-not $original) {
        throw "TransformationID $TransformationId not found in $RepositoryDatabase.CFG.TRANSFORMATIONS"
    }

    $originalTransformationTypeId = [int]$original.$VariantIdColumn
    $originalTransformationName = [string]$original.Transformation_Name
}
$usedTemporaryState = $false

try {
    if ($originalTransformationTypeId -ne $TransformationTypeId) {
        if ($VariantKind -eq "JoinHistorizationType") {
            Invoke-RepoNonQuery -Query "UPDATE CFG.TRANSFORMATION_TABLES SET $VariantIdColumn = $TransformationTypeId WHERE TransTableID = $TransformationTableId"
        } else {
            Invoke-RepoNonQuery -Query "UPDATE CFG.TRANSFORMATIONS SET $VariantIdColumn = $TransformationTypeId WHERE TransformationID = $TransformationId"
        }
        $usedTemporaryState = $true
    }

    Open-TransformationsList
    Open-TransformationRowById -TargetTransformationId $TransformationId -TargetTransformationName $originalTransformationName

    $selectedLabel = Get-SelectedTransformationTypeLabel
    $exportPath = Join-Path $bundle "export.png"
    $bounds = Save-FullscreenCapture -Path $exportPath

    $report = [PSCustomObject]@{
        workbook_row = $WorkbookRow
        sub_section = $VariantSubSection
        topic = $TransformationType
        selected_transformation_variant = $selectedLabel
        requested_transformation_variant_id = $TransformationTypeId
        variant_kind = $VariantKind
        capture_transformation_id = $TransformationId
        capture_transformation_table_id = if ($VariantKind -eq "JoinHistorizationType") { $TransformationTableId } else { $null }
        capture_transformation_name = $originalTransformationName
        used_temporary_repository_state = $usedTemporaryState
        original_transformation_variant_id = $originalTransformationTypeId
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
        route = "Open app -> connect Northwind -> select ETL tab -> Transformations -> open transformation row -> show DetailTransformations.xaml with $VariantRouteLabel $TransformationType -> capture the fullscreen"
    }

    $report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -Path (Join-Path $bundle "report.json")

    Write-Host "captured_row=$WorkbookRow"
    Write-Host "selected_transformation_type=$selectedLabel"
    Write-Host "temporary_repository_state=$usedTemporaryState"
    Write-Host "export_png=$exportPath"
    Write-Host "bundle=$bundle"
} finally {
    if ($usedTemporaryState) {
        if ($VariantKind -eq "JoinHistorizationType") {
            Invoke-RepoNonQuery -Query "UPDATE CFG.TRANSFORMATION_TABLES SET $VariantIdColumn = $originalTransformationTypeId WHERE TransTableID = $TransformationTableId"
        } else {
            Invoke-RepoNonQuery -Query "UPDATE CFG.TRANSFORMATIONS SET $VariantIdColumn = $originalTransformationTypeId WHERE TransformationID = $TransformationId"
        }
        Write-Host "restored_transformation_id=$TransformationId original_transformation_variant_id=$originalTransformationTypeId"
    }
}
