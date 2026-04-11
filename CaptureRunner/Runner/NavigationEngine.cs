using System.Windows.Forms;
using CaptureRunner.Models;
using CaptureRunner.Services;
using FlaUI.Core.AutomationElements;
using FlaUI.Core.Input;

namespace CaptureRunner.Runner;

public sealed class NavigationEngine
{
    private static readonly string[] TreePreferredControls =
    {
        "TreeItem",
        "MenuItem",
        "TabItem",
        "ListItem",
        "Button",
        "Hyperlink",
        "Text"
    };

    private readonly TreeService _treeService;
    private readonly Validator _validator;

    public NavigationEngine(TreeService treeService, Validator validator)
    {
        _treeService = treeService;
        _validator = validator;
    }

    public IReadOnlyList<NavigationMethod> GetMethods(ScreenPlan plan)
    {
        var methods = new List<NavigationMethod>();
        if (plan.Hints.TreePath.Count > 0)
        {
            methods.Add(NavigationMethod.TreeNavigation);
        }

        if (plan.Hints.Shortcut.Count > 0)
        {
            methods.Add(NavigationMethod.KeyboardShortcut);
        }

        methods.Add(NavigationMethod.FocusChange);
        return methods;
    }

    public bool TryNavigate(Window window, ScreenPlan plan, NavigationMethod method)
    {
        return method switch
        {
            NavigationMethod.TreeNavigation => TryTreeNavigation(window, plan),
            NavigationMethod.KeyboardShortcut => TryShortcutNavigation(window, plan),
            NavigationMethod.FocusChange => TryFocusFallback(window, plan),
            _ => false
        };
    }

    public static string ToReportMethod(NavigationMethod method)
    {
        return method switch
        {
            NavigationMethod.TreeNavigation => "tree_navigation",
            NavigationMethod.KeyboardShortcut => "keyboard",
            NavigationMethod.FocusChange => "focus_change",
            _ => "none"
        };
    }

    private bool TryTreeNavigation(Window window, ScreenPlan plan)
    {
        var path = plan.Hints.TreePath
            .Where(segment => !string.IsNullOrWhiteSpace(segment))
            .ToList();

        if (path.Count == 0)
        {
            return false;
        }

        for (var index = 0; index < path.Count; index++)
        {
            var segment = path[index];
            var target = _treeService.FindFirstMatchingDescendant(window, new[] { segment }, TreePreferredControls);
            if (target is null)
            {
                return false;
            }

            if (!ActivateNavigationElement(target, index < path.Count - 1))
            {
                return false;
            }

            if (index < path.Count - 1)
            {
                SendKeys.SendWait("{RIGHT}");
            }

            Thread.Sleep(400);
        }

        return true;
    }

    private bool TryShortcutNavigation(Window window, ScreenPlan plan)
    {
        var shortcut = plan.Hints.Shortcut.FirstOrDefault(value => !string.IsNullOrWhiteSpace(value));
        if (string.IsNullOrWhiteSpace(shortcut))
        {
            return false;
        }

        window.Focus();
        Thread.Sleep(150);
        SendKeys.SendWait(ShortcutEncoding.ToSendKeys(shortcut));
        Thread.Sleep(600);
        return true;
    }

    private bool TryFocusFallback(Window window, ScreenPlan plan)
    {
        window.Focus();
        Thread.Sleep(150);

        var candidateNames = TreeService.BuildExpectedNames(plan);
        var target = _treeService.FindFirstMatchingDescendant(window, candidateNames, TreePreferredControls);
        if (target is not null)
        {
            FocusAndClick(target);
            Thread.Sleep(400);
            return true;
        }

        SendKeys.SendWait("{TAB}");
        Thread.Sleep(200);
        SendKeys.SendWait("{TAB}");
        Thread.Sleep(300);

        return _validator.QuickMatch(window, plan);
    }

    private static void FocusAndClick(AutomationElement element)
    {
        try
        {
            element.Focus();
            Thread.Sleep(100);
        }
        catch
        {
            // Some WPF elements refuse SetFocus even though they still expose a clickable point.
        }

        try
        {
            var point = element.GetClickablePoint();
            Mouse.MoveTo(point);
            Mouse.Click(MouseButton.Left);
            return;
        }
        catch
        {
            // Fall through to keyboard activation.
        }

        SendKeys.SendWait("{ENTER}");
    }

    private static bool ActivateNavigationElement(AutomationElement element, bool expandAfterSelection)
    {
        try
        {
            element.Focus();
        }
        catch
        {
            // Continue with pattern or click fallback.
        }

        try
        {
            if (element.ControlType.ToString() == "TreeItem")
            {
                var treeItem = element.AsTreeItem();
                try
                {
                    treeItem.Select();
                }
                catch
                {
                    // Fall back to click activation below.
                }

                if (expandAfterSelection)
                {
                    try
                    {
                        treeItem.Expand();
                    }
                    catch
                    {
                        // Not all tree items are expandable.
                    }
                }

                Thread.Sleep(300);
                return true;
            }
        }
        catch
        {
            // Fall through to click fallback.
        }

        FocusAndClick(element);
        return true;
    }

}

public enum NavigationMethod
{
    TreeNavigation,
    KeyboardShortcut,
    FocusChange
}
