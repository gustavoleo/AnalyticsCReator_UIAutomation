using System.Drawing;
using System.Threading;
using System.Windows.Forms;
using CaptureRunner.Models;

namespace CaptureRunner.Services;

public sealed class OperatorNoticeService : IDisposable
{
    private readonly string _message;
    private Thread? _uiThread;
    private OperatorNoticeForm? _form;
    private readonly ManualResetEventSlim _ready = new(false);

    public OperatorNoticeService(string message)
    {
        _message = string.IsNullOrWhiteSpace(message)
            ? ScannerOptions.DefaultOperatorMessage
            : message.Trim();
    }

    public void Show()
    {
        if (_uiThread is not null)
        {
            return;
        }

        var targetScreen = SelectTargetScreen();
        if (targetScreen is null)
        {
            Console.WriteLine("Operator notice skipped: no secondary screen other than DISPLAY4 was found.");
            return;
        }

        _uiThread = new Thread(() =>
        {
            Application.SetHighDpiMode(HighDpiMode.SystemAware);
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            _form = new OperatorNoticeForm(targetScreen, _message);
            _form.Shown += (_, _) => _ready.Set();
            Application.Run(_form);
        })
        {
            IsBackground = true,
            Name = "CaptureRunnerOperatorNotice"
        };

        _uiThread.SetApartmentState(ApartmentState.STA);
        _uiThread.Start();
        _ready.Wait(TimeSpan.FromSeconds(3));
    }

    public void Dispose()
    {
        if (_form is not null && !_form.IsDisposed)
        {
            try
            {
                _form.BeginInvoke(new Action(() => _form.Close()));
            }
            catch
            {
                // Best effort only.
            }
        }

        if (_uiThread is not null && _uiThread.IsAlive)
        {
            _uiThread.Join(TimeSpan.FromSeconds(2));
        }

        _ready.Dispose();
    }

    private static Screen? SelectTargetScreen()
    {
        var screens = Screen.AllScreens;

        static bool IsDisplay4(Screen screen)
        {
            return screen.DeviceName.EndsWith("DISPLAY4", StringComparison.OrdinalIgnoreCase)
                   || screen.DeviceName.EndsWith("\\\\.\\DISPLAY4", StringComparison.OrdinalIgnoreCase)
                   || screen.DeviceName.EndsWith("4", StringComparison.OrdinalIgnoreCase) && screen.DeviceName.Contains("DISPLAY", StringComparison.OrdinalIgnoreCase);
        }

        return screens.FirstOrDefault(screen => !screen.Primary && !IsDisplay4(screen))
               ?? screens.FirstOrDefault(screen => !IsDisplay4(screen));
    }

    private sealed class OperatorNoticeForm : Form
    {
        public OperatorNoticeForm(Screen targetScreen, string message)
        {
            Text = "CaptureRunner Operator Notice";
            TopMost = true;
            ShowInTaskbar = false;
            FormBorderStyle = FormBorderStyle.FixedToolWindow;
            StartPosition = FormStartPosition.Manual;
            BackColor = Color.FromArgb(32, 32, 32);
            ForeColor = Color.White;
            ClientSize = new Size(640, 220);
            Location = CenterIn(targetScreen.WorkingArea, ClientSize);

            var title = new Label
            {
                Dock = DockStyle.Top,
                Height = 60,
                Padding = new Padding(24, 18, 24, 0),
                Font = new Font("Segoe UI", 16, FontStyle.Bold),
                Text = "Automation Running",
                ForeColor = Color.Gold
            };

            var body = new Label
            {
                Dock = DockStyle.Fill,
                Padding = new Padding(24, 8, 24, 24),
                Font = new Font("Segoe UI", 13, FontStyle.Regular),
                Text = message,
                AutoSize = false
            };

            Controls.Add(body);
            Controls.Add(title);
        }

        private static Point CenterIn(Rectangle bounds, Size formSize)
        {
            return new Point(
                bounds.Left + Math.Max(0, (bounds.Width - formSize.Width) / 2),
                bounds.Top + Math.Max(0, (bounds.Height - formSize.Height) / 2));
        }
    }
}
