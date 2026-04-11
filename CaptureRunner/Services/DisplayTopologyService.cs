using System.Windows.Forms;
using CaptureRunner.Models;

namespace CaptureRunner.Services;

public sealed class DisplayTopologyService
{
    public IReadOnlyList<DisplayRuntimeInfo> GetDisplays()
    {
        return Screen.AllScreens
            .Select(screen => new DisplayRuntimeInfo
            {
                DeviceName = screen.DeviceName,
                Primary = screen.Primary,
                Left = screen.Bounds.Left,
                Top = screen.Bounds.Top,
                Width = screen.Bounds.Width,
                Height = screen.Bounds.Height,
                ScalePercent = 100
            })
            .ToList();
    }

    public DisplayRuntimeInfo? FindMatch(DisplayTarget? target)
    {
        if (target is null)
        {
            return null;
        }

        return GetDisplays().FirstOrDefault(display =>
            (string.IsNullOrWhiteSpace(target.DeviceName)
             || display.DeviceName.Equals(target.DeviceName, StringComparison.OrdinalIgnoreCase))
            && (!target.Primary.HasValue || display.Primary == target.Primary.Value)
            && (!target.Width.HasValue || display.Width == target.Width.Value)
            && (!target.Height.HasValue || display.Height == target.Height.Value)
            && (!target.ScalePercent.HasValue || display.ScalePercent == target.ScalePercent.Value));
    }
}
