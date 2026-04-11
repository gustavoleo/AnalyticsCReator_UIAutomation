using CaptureRunner.Models;
using FlaUI.Core.AutomationElements;
using System.Runtime.InteropServices;

namespace CaptureRunner.Services;

public sealed class WindowPlacementService
{
    private readonly DisplayTopologyService _displayTopologyService;
    private readonly WindowService _windowService;

    public WindowPlacementService(DisplayTopologyService displayTopologyService, WindowService windowService)
    {
        _displayTopologyService = displayTopologyService;
        _windowService = windowService;
    }

    public PlacementResult Place(Window? window, ScannerOptions options)
    {
        if (window is null)
        {
            return new PlacementResult
            {
                Attempted = false,
                Success = false,
                Note = "No window available for placement."
            };
        }

        var target = options.EnvironmentProfile?.DisplayProfile.CaptureDisplay;
        if (target is null)
        {
            return new PlacementResult
            {
                Attempted = false,
                Success = true,
                Note = "No certified capture display was configured."
            };
        }

        var display = _displayTopologyService.FindMatch(target);
        if (display is null)
        {
            return new PlacementResult
            {
                Attempted = true,
                Success = false,
                Note = "Configured capture display was not found."
            };
        }

        try
        {
            var handle = GetWindowHandle(window);
            if (handle != IntPtr.Zero)
            {
                ShowWindow(handle, SwRestore);
                MoveWindow(handle, display.Left, display.Top, display.Width, display.Height, true);
            }
        }
        catch
        {
            // Best effort only.
        }

        _windowService.TryBringToFront(window);

        try
        {
            var rect = window.BoundingRectangle;
            return new PlacementResult
            {
                Attempted = true,
                Success = rect.Width > 0 && rect.Height > 0,
                DeviceName = display.DeviceName,
                Left = (int)rect.Left,
                Top = (int)rect.Top,
                Width = (int)rect.Width,
                Height = (int)rect.Height,
                Note = "Window placement attempted against the certified capture display."
            };
        }
        catch (Exception ex)
        {
            return new PlacementResult
            {
                Attempted = true,
                Success = false,
                DeviceName = display.DeviceName,
                Note = ex.Message
            };
        }
    }

    private static IntPtr GetWindowHandle(Window window)
    {
        try
        {
            if (window.Properties.NativeWindowHandle.TryGetValue(out var handle))
            {
                return new IntPtr(handle);
            }
        }
        catch
        {
            // Best effort only.
        }

        return IntPtr.Zero;
    }

    private const int SwRestore = 9;

    [DllImport("user32.dll")]
    private static extern bool MoveWindow(IntPtr hWnd, int x, int y, int nWidth, int nHeight, bool bRepaint);

    [DllImport("user32.dll")]
    private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
