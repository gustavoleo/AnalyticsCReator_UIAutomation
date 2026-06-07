Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
Write-Host "title=$($proc.MainWindowTitle)"

$combo = $root.FindFirst(
    [System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty,
        "cboSourceType"))

if (-not $combo) {
    Write-Host "NO_CBO_SOURCE_TYPE"
} else {
    $rect = $combo.Current.BoundingRectangle
    $patterns = ($combo.GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName }) -join ","
    Write-Host "CBO rect=[$($rect.Left),$($rect.Top),$($rect.Width),$($rect.Height)] patterns=[$patterns]"

    $selectionPattern = $null
    if ($combo.TryGetCurrentPattern([System.Windows.Automation.SelectionPattern]::Pattern, [ref]$selectionPattern)) {
        foreach ($item in $selectionPattern.Current.GetSelection()) {
            Write-Host "SELECTED name=[$($item.Current.Name)] aid=[$($item.Current.AutomationId)] ct=[$($item.Current.ControlType.ProgrammaticName)]"
        }
    }

    $expandPattern = $null
    if ($combo.TryGetCurrentPattern([System.Windows.Automation.ExpandCollapsePattern]::Pattern, [ref]$expandPattern)) {
        $expandPattern.Expand()
        Start-Sleep -Milliseconds 800
        Write-Host "EXPANDED"
    }
}

$all = [System.Windows.Automation.AutomationElement]::RootElement.FindAll(
    [System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)

for ($i = 0; $i -lt $all.Count; $i++) {
    $element = $all.Item($i)
    $name = $element.Current.Name
    $automationId = $element.Current.AutomationId
    $controlType = $element.Current.ControlType.ProgrammaticName
    $bounds = $element.Current.BoundingRectangle
    if ($bounds.Width -le 0 -or $bounds.Height -le 0) {
        continue
    }

    if ($name -match "Table|VIEW|Query|SAP_DELTAQ|SAP_ODP|Source type" -or
        $automationId -match "cboSourceType|cmdSave|cmdAbort|txtName") {
        $patterns = ($element.GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName }) -join ","
        Write-Host "idx=$i name=[$name] aid=[$automationId] ct=[$controlType] rect=[$($bounds.Left),$($bounds.Top),$($bounds.Width),$($bounds.Height)] patterns=[$patterns]"
    }
}
