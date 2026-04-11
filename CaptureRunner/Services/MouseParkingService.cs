using System.Drawing;
using System.Threading;
using System.Windows.Forms;

namespace CaptureRunner.Services;

public sealed class MouseParkingService : IDisposable
{
    private readonly TimeSpan _pollInterval;
    private System.Threading.Timer? _timer;
    private Point? _display4Center;
    private int _isTicking;

    public MouseParkingService(TimeSpan? pollInterval = null)
    {
        _pollInterval = pollInterval ?? TimeSpan.FromMilliseconds(250);
    }

    public void Start()
    {
        if (_timer is not null)
        {
            return;
        }

        var display4 = SelectDisplay4();
        if (display4 is null)
        {
            Console.WriteLine("Mouse parking skipped: DISPLAY4 was not found.");
            return;
        }

        _display4Center = CenterIn(display4.Bounds);
        EnsureMouseOnDisplay4(null);
        _timer = new System.Threading.Timer(EnsureMouseOnDisplay4, null, _pollInterval, _pollInterval);
        Console.WriteLine($"Mouse parking active on {display4.DeviceName}; cursor will be re-centered there when it leaves that display.");
    }

    public void Dispose()
    {
        _timer?.Dispose();
        _timer = null;
    }

    private void EnsureMouseOnDisplay4(object? state)
    {
        if (_display4Center is null)
        {
            return;
        }

        if (Interlocked.Exchange(ref _isTicking, 1) != 0)
        {
            return;
        }

        try
        {
            var cursorPosition = Cursor.Position;
            var currentScreen = Screen.FromPoint(cursorPosition);
            if (IsDisplay4(currentScreen))
            {
                return;
            }

            Cursor.Position = _display4Center.Value;
        }
        catch
        {
            // Best effort only.
        }
        finally
        {
            Interlocked.Exchange(ref _isTicking, 0);
        }
    }

    private static Screen? SelectDisplay4()
    {
        return Screen.AllScreens.FirstOrDefault(IsDisplay4);
    }

    private static bool IsDisplay4(Screen screen)
    {
        return screen.DeviceName.EndsWith("DISPLAY4", StringComparison.OrdinalIgnoreCase)
               || screen.DeviceName.EndsWith("\\\\.\\DISPLAY4", StringComparison.OrdinalIgnoreCase)
               || screen.DeviceName.EndsWith("4", StringComparison.OrdinalIgnoreCase) && screen.DeviceName.Contains("DISPLAY", StringComparison.OrdinalIgnoreCase);
    }

    private static Point CenterIn(Rectangle bounds)
    {
        return new Point(bounds.Left + (bounds.Width / 2), bounds.Top + (bounds.Height / 2));
    }
}
