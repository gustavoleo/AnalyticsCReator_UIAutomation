using CaptureRunner.Models;
using CaptureRunner.Services;
using FlaUI.Core.AutomationElements;

namespace CaptureRunner.Runner;

public sealed class Validator
{
    private readonly TreeService _treeService;

    public Validator(TreeService treeService)
    {
        _treeService = treeService;
    }

    public ValidationResult Validate(Window? window, ScreenPlan plan, UiaDetectionResult detection)
    {
        var titleMatch = MatchesWindowTitle(window, plan);
        var selectedNavigationMatch = window is not null
            && _treeService.HasSelectedNavigationMatch(window, GetNavigationNames(plan));
        var expectedTargetsDefined = plan.Hints.ExpectedControls.Count > 0 || plan.Hints.ExpectedAutomationIds.Count > 0;
        var expectedControlMatch = expectedTargetsDefined && detection.MissingElements.Count == 0;
        var controlMatch = selectedNavigationMatch || expectedControlMatch;

        return new ValidationResult
        {
            TitleMatch = titleMatch,
            SelectedNavigationMatch = selectedNavigationMatch,
            ExpectedControlMatch = expectedControlMatch,
            ControlMatch = controlMatch,
            TargetElementFound = controlMatch || detection.ElementsFound.Count > 0
        };
    }

    public bool QuickMatch(Window? window, ScreenPlan plan)
    {
        if (window is null)
        {
            return false;
        }

        if (MatchesWindowTitle(window, plan))
        {
            return true;
        }

        if (_treeService.HasSelectedNavigationMatch(window, GetNavigationNames(plan)))
        {
            return true;
        }

        if (plan.Hints.RequireSelectedNavigation)
        {
            return false;
        }

        var expectedTargetsDefined = plan.Hints.ExpectedControls.Count > 0 || plan.Hints.ExpectedAutomationIds.Count > 0;
        if (!expectedTargetsDefined)
        {
            return false;
        }

        return _treeService.ContainsAllNamedDescendants(window, plan.Hints.ExpectedControls)
               && _treeService.ContainsAllAutomationIdDescendants(window, plan.Hints.ExpectedAutomationIds);
    }

    public string? SafeWindowTitle(Window? window)
    {
        if (window is null)
        {
            return null;
        }

        try
        {
            return string.IsNullOrWhiteSpace(window.Title) ? window.Name : window.Title;
        }
        catch
        {
            return null;
        }
    }

    private static bool MatchesWindowTitle(Window? window, ScreenPlan plan)
    {
        if (window is null)
        {
            return false;
        }

        var title = string.Empty;
        try
        {
            title = string.IsNullOrWhiteSpace(window.Title) ? window.Name : window.Title;
        }
        catch
        {
            title = string.Empty;
        }

        if (Contains(title, plan.ScreenName))
        {
            return true;
        }

        return !string.IsNullOrWhiteSpace(plan.Module) && Contains(title, plan.Module);
    }

    private static bool Contains(string? candidate, string value)
    {
        return !string.IsNullOrWhiteSpace(candidate)
               && candidate.Contains(value, StringComparison.OrdinalIgnoreCase);
    }

    private static IReadOnlyList<string> GetNavigationNames(ScreenPlan plan)
    {
        var names = new List<string>();
        if (!string.IsNullOrWhiteSpace(plan.ScreenName))
        {
            names.Add(plan.ScreenName);
        }

        if (plan.Hints.TreePath.Count > 0)
        {
            names.Add(plan.Hints.TreePath[^1]);
        }

        return names.Distinct(StringComparer.OrdinalIgnoreCase).ToList();
    }
}
