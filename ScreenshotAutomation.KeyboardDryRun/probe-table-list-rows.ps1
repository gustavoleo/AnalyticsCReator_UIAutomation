Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

$proc = Get-Process AnalyticsCreator64 -ErrorAction Stop | Select-Object -First 1
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)

$back = $root.FindFirst(
    [System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty,
        "cmdBack"))
if ($back) {
    $invokePattern = $null
    if ($back.TryGetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern, [ref]$invokePattern)) {
        $invokePattern.Invoke()
        Start-Sleep -Milliseconds 1000
    }
}

$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
$grid = $root.FindFirst(
    [System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::AutomationIdProperty,
        "dgObjects"))
if (-not $grid) {
    throw "dgObjects not found"
}

$rows = $grid.FindAll(
    [System.Windows.Automation.TreeScope]::Descendants,
    [System.Windows.Automation.PropertyCondition]::new(
        [System.Windows.Automation.AutomationElement]::ControlTypeProperty,
        [System.Windows.Automation.ControlType]::DataItem))

Write-Host "rows=$($rows.Count)"
for ($rowIndex = 0; $rowIndex -lt [Math]::Min($rows.Count, 60); $rowIndex++) {
    $row = $rows.Item($rowIndex)
    $texts = @()
    $children = $row.FindAll(
        [System.Windows.Automation.TreeScope]::Descendants,
        [System.Windows.Automation.Condition]::TrueCondition)
    for ($i = 0; $i -lt $children.Count; $i++) {
        $child = $children.Item($i)
        if ($child.Current.Name) {
            $texts += $child.Current.Name
        }
    }
    Write-Host "rowIndex=$rowIndex rowName=[$($row.Current.Name)] cells=[$($texts -join ' || ')]"
}
