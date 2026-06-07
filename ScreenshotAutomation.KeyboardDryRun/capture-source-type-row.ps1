param(
    [Parameter(Mandatory = $true)]
    [int]$WorkbookRow,

    [Parameter(Mandatory = $true)]
    [string]$SourceType,

    [int]$SourceTypeId = 0,

    [int]$SourceId = 1,

    [int]$ConnectorId = 1,

    [int]$ConnectorTypeId = 0,

    [switch]$UseTemporaryRepositoryState,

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
public static class SourceTypeMouseApi {
    [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
    [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
    [DllImport("user32.dll")] public static extern void mouse_event(uint flags, uint dx, uint dy, uint data, UIntPtr extra);
    public const uint LEFTDOWN = 0x0002;
    public const uint LEFTUP = 0x0004;
}
"@

if ($UseTemporaryRepositoryState) {
    Import-Module SQLPS -DisableNameChecking
    $ServerInstance = "HARBOURNE\ENT_DEV_25"
    $RepositoryDatabase = "repo_Northwind"
}

function Invoke-RepoNonQuery {
    param([string]$Query)
    Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query $Query | Out-Null
}

function Get-MainState {
    $proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
    [SourceTypeMouseApi]::SetForegroundWindow($proc.MainWindowHandle) | Out-Null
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
    [SourceTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    [SourceTypeMouseApi]::mouse_event([SourceTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
    Start-Sleep -Milliseconds 50
    [SourceTypeMouseApi]::mouse_event([SourceTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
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
            Start-Sleep -Milliseconds 1000
            return
        }
    }
}

function Open-SourceDetail {
    $state = Get-MainState
    if ((-not $UseTemporaryRepositoryState) -and (Find-ByAutomationId -Root $state.Root -AutomationId "cboSourceType")) {
        return
    }

    $abort = Find-ByAutomationId -Root $state.Root -AutomationId "cmdAbort"
    if (-not $abort) {
        $abort = Find-ByAutomationId -Root $state.Root -AutomationId "cmdBack"
    }
    if ($abort) {
        Invoke-Element -Element $abort -Description "current detail cancel"
        Click-No-If-Prompt
    }

    $state = Get-MainState
    $sourcesTab = Find-ByNameAndType -Root $state.Root -Name "Sources" -ControlType ([System.Windows.Automation.ControlType]::TabItem)
    if (-not $sourcesTab) {
        throw "Sources tab not found"
    }

    $selectionPattern = $null
    if (-not $sourcesTab.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionPattern)) {
        throw "Sources tab does not expose SelectionItemPattern"
    }
    $selectionPattern.Select()
    Start-Sleep -Milliseconds 800

    $state = Get-MainState
    $sourcesButton = Find-ByNameAndType -Root $state.Root -Name "Sources" -ControlType ([System.Windows.Automation.ControlType]::Button)
    Invoke-Element -Element $sourcesButton -Description "Sources ribbon button"

    $state = Get-MainState
    $grid = Find-ByAutomationId -Root $state.Root -AutomationId "dgSources"
    if (-not $grid) {
        throw "Source list grid (dgSources) not found"
    }

    $rows = $grid.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.PropertyCondition]::new(
            [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
            [System.Windows.Automation.ControlType]::DataItem))
    if ($rows.Count -lt 1) {
        throw "Source list has no rows"
    }

    $row = $rows.Item(0)
    $selectionItemPattern = $null
    if ($row.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionItemPattern)) {
        $selectionItemPattern.Select()
        Start-Sleep -Milliseconds 300
    }

    $rect = $row.Current.BoundingRectangle
    $x = [int]($rect.Left + 270)
    $y = [int]($rect.Top + ($rect.Height / 2))
    [SourceTypeMouseApi]::SetCursorPos($x, $y) | Out-Null
    Start-Sleep -Milliseconds 100
    1..2 | ForEach-Object {
        [SourceTypeMouseApi]::mouse_event([SourceTypeMouseApi]::LEFTDOWN, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 50
        [SourceTypeMouseApi]::mouse_event([SourceTypeMouseApi]::LEFTUP, 0, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 90
    }
    Start-Sleep -Milliseconds 2000

    $state = Get-MainState
    if (-not (Find-ByAutomationId -Root $state.Root -AutomationId "cboSourceType")) {
        throw "Source type combo (cboSourceType) did not appear after opening first source row"
    }
}

function Select-SourceType {
    param([string]$Value)

    $state = Get-MainState
    $combo = Find-ByAutomationId -Root $state.Root -AutomationId "cboSourceType"
    if (-not $combo) {
        throw "Source type combo (cboSourceType) not found"
    }

    $expandPattern = $null
    if (-not $combo.TryGetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern, [ref]$expandPattern)) {
        throw "Source type combo does not expose ExpandCollapsePattern"
    }
    $expandPattern.Expand()
    Start-Sleep -Milliseconds 500

    $normalizedValue = $Value.ToUpperInvariant()
    $all = [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition)

    $target = $null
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
        throw "Source type item '$Value' not found"
    }

    Click-Element -Element $target
    Start-Sleep -Milliseconds 800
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

$slug = $SourceType.ToLowerInvariant() -replace '[^a-z0-9]+', '-'
$slug = $slug.Trim('-')
$bundle = Join-Path $OutputRoot "reference-guide\entity-types\source-types\$slug"
New-Item -ItemType Directory -Force -Path $bundle | Out-Null

$originalSourceTypeId = $null
$originalConnectorTypeId = $null
$originalConnectorConnectionString = $null
$clearedConnectorConnectionString = $false
$usedTemporaryState = $false

try {
    if ($UseTemporaryRepositoryState) {
        if ($SourceTypeId -le 0 -or $ConnectorTypeId -le 0) {
            throw "SourceTypeId and ConnectorTypeId are required with UseTemporaryRepositoryState"
        }

        $originalSource = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query "SELECT SourceID, SourceTypeID, ConnectorID FROM CFG.SOURCES WHERE SourceID = $SourceId"
        if (-not $originalSource) {
            throw "SourceID $SourceId not found"
        }

        $originalConnector = Invoke-Sqlcmd -ServerInstance $ServerInstance -Database $RepositoryDatabase -Query "SELECT ConnectorID, ConnectorTypeID, ConnectionString FROM CFG.CONNECTORS WHERE ConnectorID = $ConnectorId"
        if (-not $originalConnector) {
            throw "ConnectorID $ConnectorId not found"
        }

        $originalSourceTypeId = [int]$originalSource.SourceTypeID
        $originalConnectorTypeId = [int]$originalConnector.ConnectorTypeID
        $originalConnectorConnectionString = $originalConnector.ConnectionString

        if ($originalSourceTypeId -ne $SourceTypeId) {
            Invoke-RepoNonQuery -Query "UPDATE CFG.SOURCES SET SourceTypeID = $SourceTypeId WHERE SourceID = $SourceId"
            $usedTemporaryState = $true
        }
        if ($originalConnectorTypeId -ne $ConnectorTypeId) {
            Invoke-RepoNonQuery -Query "UPDATE CFG.CONNECTORS SET ConnectorTypeID = $ConnectorTypeId WHERE ConnectorID = $ConnectorId"
            $usedTemporaryState = $true
        }
        if ($ConnectorTypeId -eq 7 -and -not [string]::IsNullOrEmpty($originalConnectorConnectionString)) {
            Invoke-RepoNonQuery -Query "UPDATE CFG.CONNECTORS SET ConnectionString = NULL WHERE ConnectorID = $ConnectorId"
            $clearedConnectorConnectionString = $true
            $usedTemporaryState = $true
        }
    }

    Open-SourceDetail
    if (-not $UseTemporaryRepositoryState) {
        Select-SourceType -Value $SourceType
    }

    $exportPath = Join-Path $bundle "export.png"
    $bounds = Save-FullscreenCapture -Path $exportPath

    $report = [PSCustomObject]@{
        workbook_row = $WorkbookRow
        sub_section = "Source types"
        topic = $SourceType
        selected_source_type = $SourceType
        capture_source_id = $SourceId
        used_temporary_repository_state = $usedTemporaryState
        original_source_type_id = $originalSourceTypeId
        original_connector_type_id = $originalConnectorTypeId
        cleared_connector_connection_string = $clearedConnectorConnectionString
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
        route = "Open app -> connect Northwind -> select Sources tab -> Sources -> open first source row -> show Source type $SourceType -> capture the fullscreen"
    }

    $report | ConvertTo-Json -Depth 8 | Set-Content -Encoding UTF8 -Path (Join-Path $bundle "report.json")

    Write-Host "captured_row=$WorkbookRow"
    Write-Host "selected_source_type=$SourceType"
    Write-Host "temporary_repository_state=$usedTemporaryState"
    Write-Host "export_png=$exportPath"
    Write-Host "bundle=$bundle"
} finally {
    if ($UseTemporaryRepositoryState -and $usedTemporaryState) {
        if ($null -ne $originalSourceTypeId) {
            Invoke-RepoNonQuery -Query "UPDATE CFG.SOURCES SET SourceTypeID = $originalSourceTypeId WHERE SourceID = $SourceId"
            Write-Host "restored_source_id=$SourceId original_source_type_id=$originalSourceTypeId"
        }
        if ($null -ne $originalConnectorTypeId) {
            Invoke-RepoNonQuery -Query "UPDATE CFG.CONNECTORS SET ConnectorTypeID = $originalConnectorTypeId WHERE ConnectorID = $ConnectorId"
            Write-Host "restored_connector_id=$ConnectorId original_connector_type_id=$originalConnectorTypeId"
        }
        if ($clearedConnectorConnectionString) {
            $escaped = $originalConnectorConnectionString.Replace("'", "''")
            Invoke-RepoNonQuery -Query "UPDATE CFG.CONNECTORS SET ConnectionString = N'$escaped' WHERE ConnectorID = $ConnectorId"
            Write-Host "restored_connector_id=$ConnectorId connection_string=true"
        }
    }
}
