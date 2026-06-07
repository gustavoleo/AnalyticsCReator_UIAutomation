Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)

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
    $condition = [System.Windows.Automation.AndCondition]::new($nameCondition, $typeCondition)

    return $Root.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condition)
}

$sources = Find-ByNameAndType -Root $root -Name "Sources" -ControlType ([System.Windows.Automation.ControlType]::TabItem)
if (-not $sources) {
    throw "Sources tab not found"
}

$selectionPattern = $null
if ($sources.TryGetCurrentPattern([System.Windows.Automation.SelectionItemPattern]::Pattern, [ref]$selectionPattern)) {
    $selectionPattern.Select()
    Write-Host "selected Sources tab"
} else {
    throw "Sources tab does not expose SelectionItemPattern"
}

Start-Sleep -Milliseconds 1000

$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
$all = $root.FindAll([System.Windows.Automation.TreeScope]::Descendants, [System.Windows.Automation.Condition]::TrueCondition)
Write-Host "descendants=$($all.Count)"

for ($i = 0; $i -lt $all.Count; $i++) {
    $element = $all.Item($i)
    $name = $element.Current.Name
    $automationId = $element.Current.AutomationId
    if ($name -match "Connectors|New" -or $automationId -match "cmdNew|dgConnectors") {
        $patterns = ($element.GetSupportedPatterns() | ForEach-Object { $_.ProgrammaticName }) -join ","
        $rect = $element.Current.BoundingRectangle
        Write-Host "idx=$i name=[$name] aid=[$automationId] ct=[$($element.Current.ControlType.ProgrammaticName)] rect=[$($rect.Left),$($rect.Top),$($rect.Width),$($rect.Height)] patterns=$patterns"
    }
}
