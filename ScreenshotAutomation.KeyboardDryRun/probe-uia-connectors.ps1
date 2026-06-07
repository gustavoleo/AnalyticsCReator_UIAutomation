Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
Write-Host "window=$($proc.MainWindowTitle) handle=$($proc.MainWindowHandle)"

$all = $root.FindAll(
    [System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.Condition]::TrueCondition)

Write-Host "descendants=$($all.Count)"

for ($i = 0; $i -lt $all.Count; $i++) {
    $element = $all.Item($i)
    $name = $element.Current.Name
    $automationId = $element.Current.AutomationId
    $controlType = $element.Current.ControlType.ProgrammaticName

    if ($name -match 'Connectors|Sources|New|Save|Test connection|Oracle|MSSQL' -or
        $automationId -match 'cmdNew|cboType|cmdSave') {
        $patterns = @()
        foreach ($pattern in @(
            [System.Windows.Automation.InvokePattern]::Pattern,
            [System.Windows.Automation.SelectionItemPattern]::Pattern,
            [System.Windows.Automation.ExpandCollapsePattern]::Pattern,
            [System.Windows.Automation.ValuePattern]::Pattern)) {
            try {
                if ($element.GetSupportedPatterns() -contains $pattern) {
                    $patterns += $pattern.ProgrammaticName
                }
            } catch {
            }
        }

        $rect = $element.Current.BoundingRectangle
        Write-Host "idx=$i name=[$name] aid=[$automationId] ct=[$controlType] enabled=$($element.Current.IsEnabled) rect=[$($rect.Left),$($rect.Top),$($rect.Width),$($rect.Height)] patterns=$($patterns -join ',')"
    }
}
