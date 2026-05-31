using System;
using System.Collections.Generic;
using System.Configuration;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

namespace ScreenshotAutomation.KeyboardDryRun
{
    internal static class Program
    {
        private delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

        private const int SwHide = 0;
        private const int SwShowMaximized = 3;
        private const int SwRestore = 9;
        private const uint KeyEventKeyUp = 0x0002;
        private const byte VkShift = 0x10;
        private const byte VkControl = 0x11;
        private const byte VkMenu = 0x12;

        [STAThread]
        private static int Main(string[] args)
        {
            RunnerOptions options = null;
            RunLog runLog = null;
            string runLogPath = null;

            try
            {
                if (ShouldShowHelp(args))
                {
                    PrintUsage();
                    return 0;
                }

                options = RunnerOptions.Load(args);
                TryEnableDpiAwareness();

                if (options.HideConsoleOnStart)
                    HideConsoleWindow();

                if (options.StartupDelayMs > 0)
                    Thread.Sleep(options.StartupDelayMs);

                string manifestPath = ResolvePath(options.ManifestPath);
                string outputRoot = ResolvePath(options.OutputRoot);
                string stagingRoot = ResolvePath(options.StagingRoot);
                Screen targetScreen = ResolveTargetScreen(options.TargetDisplay);

                Directory.CreateDirectory(outputRoot);
                Directory.CreateDirectory(stagingRoot);

                runLogPath = Path.Combine(outputRoot, "run.json");
                runLog = new RunLog
                {
                    started_utc = UtcNow(),
                    manifest_file = manifestPath,
                    output_root = outputRoot,
                    staging_root = stagingRoot,
                    process_name = options.ProcessName,
                    app_path = options.AppPath,
                    resolved_app_path = ResolveTargetAppPath(options.AppPath),
                    snagit_hotkey = options.SnagitHotkey,
                    target_display = options.TargetDisplay,
                    resolved_display = targetScreen == null ? null : DescribeScreen(targetScreen),
                    capture_extensions = string.Join(", ", options.CaptureExtensions),
                    status = "running",
                    steps = new List<StepRunLog>()
                };

                Manifest manifest = LoadManifest(manifestPath);
                if (manifest.steps == null || manifest.steps.Count == 0)
                    throw new InvalidOperationException("Manifest does not contain any steps.");

                foreach (CaptureStep step in manifest.steps)
                {
                    Process process = GetOrLaunchTargetProcess(options);
                    if (process == null)
                        throw new InvalidOperationException(string.Format(
                            "Process [{0}] was not found and app path [{1}] could not be launched.",
                            options.ProcessName,
                            options.AppPath ?? string.Empty));

                    ActivateMainWindow(process, options.StepDelayMs, targetScreen);
                    TryAcceptStartupLogin(process, options);

                    StepRunLog stepLog = ExecuteStep(process, step, options, targetScreen, stagingRoot, outputRoot);
                    runLog.steps.Add(stepLog);
                    PersistRunLog(runLogPath, runLog);

                    if (options.CloseAppAfterEachCapture)
                        CloseTargetProcess(process, options.AppCloseTimeoutMs);

                    if (!string.Equals(stepLog.status, "success", StringComparison.OrdinalIgnoreCase))
                    {
                        runLog.status = "failed";
                        runLog.error = stepLog.error;
                        runLog.completed_utc = UtcNow();
                        PersistRunLog(runLogPath, runLog);
                        return 1;
                    }
                }

                runLog.status = "success";
                runLog.completed_utc = UtcNow();
                PersistRunLog(runLogPath, runLog);
                return 0;
            }
            catch (Exception ex)
            {
                if (runLog == null)
                {
                    runLog = new RunLog
                    {
                        started_utc = UtcNow(),
                        completed_utc = UtcNow(),
                        status = "failed",
                        error = ex.Message,
                        steps = new List<StepRunLog>()
                    };
                }
                else
                {
                    runLog.status = "failed";
                    runLog.error = ex.Message;
                    runLog.completed_utc = UtcNow();
                }

                if (!string.IsNullOrWhiteSpace(runLogPath))
                    PersistRunLog(runLogPath, runLog);

                Console.Error.WriteLine(ex);
                return 1;
            }
        }

        private static bool ShouldShowHelp(IEnumerable<string> args)
        {
            return (args ?? Enumerable.Empty<string>())
                .Any(arg =>
                    string.Equals(arg, "--help", StringComparison.OrdinalIgnoreCase)
                    || string.Equals(arg, "-h", StringComparison.OrdinalIgnoreCase)
                    || string.Equals(arg, "/?", StringComparison.OrdinalIgnoreCase));
        }

        private static void PrintUsage()
        {
            Console.WriteLine("ScreenshotAutomation.KeyboardDryRun");
            Console.WriteLine();
            Console.WriteLine("Keyboard-only AnalyticsCreator screenshot runner.");
            Console.WriteLine("Launches or attaches to AnalyticsCreator, sends keyboard tokens, captures Display 4 or Snagit output, writes run.json, and can close the app after every capture.");
            Console.WriteLine();
            Console.WriteLine("Common 45-screen run:");
            Console.WriteLine("  ScreenshotAutomation.KeyboardDryRun.exe --process-name=AnalyticsCreator64 --app-path=\"%APPDATA%\\Microsoft\\Internet Explorer\\Quick Launch\\User Pinned\\TaskBar\\AnalyticsCreator64.appref-ms\" --manifest=display-map-45.json --output-root=\"E:\\Clients\\AnalyticsCreator\\Project\\Screenshots\\display-map-45\" --target-display=4 --capture-backend=display --close-app-after-each-capture=true --accept-login-dialog=true --hide-console=false");
            Console.WriteLine();
            Console.WriteLine("Options:");
            Console.WriteLine("  --manifest=<path>                     JSON manifest with ordered capture steps.");
            Console.WriteLine("  --output-root=<path>                  Final output folder for PNG/Snagit files and run.json.");
            Console.WriteLine("  --staging-root=<path>                 Snagit watch folder. Defaults to output root.");
            Console.WriteLine("  --process-name=<name>                 AnalyticsCreator process name, usually AnalyticsCreator64.");
            Console.WriteLine("  --app-path=<path>                     .appref-ms shortcut or installed AnalyticsCreator EXE.");
            Console.WriteLine("  --target-display=<number>             Display number or DISPLAYn device name. Use 4 for the LU28R55 monitor.");
            Console.WriteLine("  --capture-backend=display|snagit      display uses DPI-aware Graphics.CopyFromScreen; snagit watches staging output.");
            Console.WriteLine("  --hotkey=<keys>                       Snagit preset hotkey when capture-backend=snagit.");
            Console.WriteLine("  --capture-extensions=<list>           Snagit output extensions, for example .snagx,.snagproj,.png.");
            Console.WriteLine("  --close-app-after-each-capture=true   Enforces the rule that AnalyticsCreator is closed after every capture.");
            Console.WriteLine("  --accept-login-dialog=true            Accepts saved-login dialog by pressing Enter.");
            Console.WriteLine("  --login-window-title=<title>          Defaults to Login.");
            Console.WriteLine("  --login-submit-key=<key>              Defaults to Enter.");
            Console.WriteLine("  --hide-console=false                  Keep console visible while running.");
            Console.WriteLine();
            Console.WriteLine("Manifest key tokens:");
            Console.WriteLine("  Keyboard: Esc, Enter, Tab, Right, Left, Up, Down, F1-F12, Ctrl+F, Shift+Tab, Alt+1.");
            Console.WriteLine("  Timing: Sleep:<ms>, Wait:<ms>, Delay:<ms>.");
            Console.WriteLine("  Window title helpers: WaitWindow:<title>, FocusWindow:<title>.");
            Console.WriteLine("  Title wildcard: expected_window_title can be * to accept any foreground title.");
        }

        private static StepRunLog ExecuteStep(Process process, CaptureStep step, RunnerOptions options, Screen targetScreen, string stagingRoot, string outputRoot)
        {
            StepRunLog stepLog = new StepRunLog
            {
                name = step.name,
                started_utc = UtcNow(),
                key_sequence = step.keys ?? new List<string>(),
                expected_window_title = step.expected_window_title,
                capture_filename = step.capture_filename,
                status = "running"
            };

            try
            {
                ActivateMainWindow(process, options.StepDelayMs, targetScreen);
                SendToken("Esc");
                Thread.Sleep(options.StepDelayMs);
                SendToken("Esc");
                Thread.Sleep(options.StepDelayMs);

                foreach (string token in step.keys ?? Enumerable.Empty<string>())
                {
                    SendToken(token);
                    Thread.Sleep(options.StepDelayMs);
                }

                string actualTitle = WaitForExpectedWindow(step.expected_window_title, step.timeout_ms, options.WindowPollMs);
                if (string.IsNullOrWhiteSpace(actualTitle))
                {
                    throw new InvalidOperationException(string.Format(
                        "Expected window title [{0}] was not found. Current foreground title: [{1}].",
                        step.expected_window_title,
                        GetForegroundWindowTitle() ?? string.Empty));
                }

                stepLog.actual_window_title = actualTitle;
                Thread.Sleep(options.PostWindowDelayMs);
                stepLog.output_path = CaptureStepImage(step, options, targetScreen, stagingRoot, outputRoot);

                if (step.close_after_capture)
                {
                    SendToken("Esc");
                    Thread.Sleep(options.StepDelayMs);
                }

                stepLog.status = "success";
                stepLog.completed_utc = UtcNow();
                return stepLog;
            }
            catch (Exception ex)
            {
                stepLog.actual_window_title = GetForegroundWindowTitle();
                stepLog.status = "failed";
                stepLog.error = ex.Message;
                stepLog.completed_utc = UtcNow();
                return stepLog;
            }
        }

        private static Manifest LoadManifest(string manifestPath)
        {
            if (!File.Exists(manifestPath))
                throw new FileNotFoundException("Manifest file was not found.", manifestPath);

            JavaScriptSerializer serializer = new JavaScriptSerializer();
            string json = File.ReadAllText(manifestPath, Encoding.UTF8);
            Manifest manifest = serializer.Deserialize<Manifest>(json);

            if (manifest == null)
                throw new InvalidOperationException("Manifest could not be parsed.");

            return manifest;
        }

        private static void PersistRunLog(string path, RunLog runLog)
        {
            string directory = Path.GetDirectoryName(path);
            if (!string.IsNullOrWhiteSpace(directory))
                Directory.CreateDirectory(directory);

            JavaScriptSerializer serializer = new JavaScriptSerializer();
            serializer.MaxJsonLength = int.MaxValue;
            File.WriteAllText(path, serializer.Serialize(runLog), Encoding.UTF8);
        }

        private static Process FindTargetProcess(string processName)
        {
            // First, try exact match
            Process[] matches = Process.GetProcessesByName(processName);
            
            // If no exact match, try to find any process containing the search term (case-insensitive)
            if (matches.Length == 0)
            {
                var allProcesses = Process.GetProcesses();
                matches = allProcesses
                    .Where(p => p.ProcessName.IndexOf(processName, StringComparison.OrdinalIgnoreCase) >= 0)
                    .ToArray();
            }
            
            return matches
                .OrderByDescending(p => p.MainWindowHandle != IntPtr.Zero)
                .ThenByDescending(p => p.StartTime)
                .FirstOrDefault();
        }

        private static Process GetOrLaunchTargetProcess(RunnerOptions options)
        {
            Process process = FindTargetProcess(options.ProcessName);
            if (process != null)
                return process;

            string resolvedAppPath = ResolveTargetAppPath(options.AppPath);
            if (string.IsNullOrWhiteSpace(resolvedAppPath) || !File.Exists(resolvedAppPath))
                return null;

            ProcessStartInfo startInfo = new ProcessStartInfo
            {
                FileName = resolvedAppPath,
                WorkingDirectory = Path.GetDirectoryName(resolvedAppPath),
                UseShellExecute = true
            };

            Process.Start(startInfo);

            string launchedProcessName = Path.GetFileNameWithoutExtension(resolvedAppPath);
            DateTime deadline = DateTime.UtcNow.AddMilliseconds(Math.Max(options.AppLaunchTimeoutMs, 5000));
            while (DateTime.UtcNow <= deadline)
            {
                process = FindTargetProcess(options.ProcessName) ?? FindTargetProcess(launchedProcessName);
                if (process != null)
                    return process;

                Thread.Sleep(500);
            }

            return null;
        }

        private static string ResolveTargetAppPath(string appPath)
        {
            string resolvedAppPath = ResolvePath(appPath);
            if (!string.IsNullOrWhiteSpace(resolvedAppPath) && File.Exists(resolvedAppPath) && !resolvedAppPath.EndsWith(".appref-ms", StringComparison.OrdinalIgnoreCase))
                return resolvedAppPath;

            string localApps = Path.Combine(
                Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                "Apps",
                "2.0");

            if (!Directory.Exists(localApps))
                return resolvedAppPath;

            string[] candidates = Directory
                .GetFiles(localApps, "AnalyticsCreator*.exe", SearchOption.AllDirectories)
                .Where(path =>
                    string.Equals(Path.GetFileName(path), "AnalyticsCreator64.exe", StringComparison.OrdinalIgnoreCase)
                    || string.Equals(Path.GetFileName(path), "AnalyticsCreator.exe", StringComparison.OrdinalIgnoreCase))
                .OrderByDescending(path => string.Equals(Path.GetFileName(path), "AnalyticsCreator64.exe", StringComparison.OrdinalIgnoreCase))
                .ThenByDescending(File.GetLastWriteTimeUtc)
                .ToArray();

            return candidates.FirstOrDefault() ?? resolvedAppPath;
        }

        private static void ActivateMainWindow(Process process, int waitMs, Screen targetScreen)
        {
            IntPtr handle = WaitForMainWindow(process, Math.Max(waitMs * 10, 3000));
            if (handle == IntPtr.Zero)
                throw new InvalidOperationException("AnalyticsCreator main window was not found.");

            PositionWindowOnTargetScreen(handle, targetScreen);
            SetForegroundWindow(handle);
            TryWaitForInputIdle(process, waitMs);
            Thread.Sleep(Math.Max(waitMs, 100));
        }

        private static void CloseTargetProcess(Process process, int timeoutMs)
        {
            if (process == null)
                return;

            try
            {
                process.Refresh();
                if (process.HasExited)
                    return;

                if (process.MainWindowHandle != IntPtr.Zero)
                {
                    process.CloseMainWindow();
                    if (process.WaitForExit(Math.Max(timeoutMs, 1000)))
                        return;
                }

                process.Kill();
                process.WaitForExit(Math.Max(timeoutMs, 1000));
            }
            catch
            {
            }
        }

        private static void TryAcceptStartupLogin(Process process, RunnerOptions options)
        {
            if (!options.AcceptLoginDialog || process == null)
                return;

            DateTime deadline = DateTime.UtcNow.AddMilliseconds(Math.Max(options.LoginDetectTimeoutMs, 250));
            IntPtr loginHandle = IntPtr.Zero;

            while (DateTime.UtcNow <= deadline)
            {
                loginHandle = FindProcessWindowByTitle(process.Id, options.LoginWindowTitle);
                if (loginHandle != IntPtr.Zero)
                    break;

                Thread.Sleep(100);
            }

            if (loginHandle == IntPtr.Zero)
                return;

            SetForegroundWindow(loginHandle);
            Thread.Sleep(Math.Max(options.StepDelayMs, 100));
            SendToken(options.LoginSubmitKey);

            DateTime completeDeadline = DateTime.UtcNow.AddMilliseconds(Math.Max(options.LoginPostSubmitDelayMs, 250));
            while (DateTime.UtcNow <= completeDeadline)
            {
                if (FindProcessWindowByTitle(process.Id, options.LoginWindowTitle) == IntPtr.Zero)
                    break;

                Thread.Sleep(200);
            }

            Thread.Sleep(Math.Max(options.StepDelayMs, 100));
        }

        private static Screen ResolveTargetScreen(string targetDisplay)
        {
            if (string.IsNullOrWhiteSpace(targetDisplay))
                return null;

            Screen[] screens = Screen.AllScreens;
            if (screens == null || screens.Length == 0)
                throw new InvalidOperationException("No displays were detected.");

            string requested = targetDisplay.Trim();
            int displayIndex;
            if (int.TryParse(requested, out displayIndex))
            {
                if (displayIndex >= 1 && displayIndex <= screens.Length)
                    return screens[displayIndex - 1];

                string requestedDevice = "DISPLAY" + displayIndex;
                Screen deviceMatch = screens.FirstOrDefault(screen =>
                    string.Equals(NormalizeDisplayIdentifier(screen.DeviceName), requestedDevice, StringComparison.OrdinalIgnoreCase));

                if (deviceMatch != null)
                    return deviceMatch;
            }
            else
            {
                string normalizedTarget = NormalizeDisplayIdentifier(requested);
                Screen explicitMatch = screens.FirstOrDefault(screen =>
                    string.Equals(NormalizeDisplayIdentifier(screen.DeviceName), normalizedTarget, StringComparison.OrdinalIgnoreCase));

                if (explicitMatch != null)
                    return explicitMatch;
            }

            throw new InvalidOperationException(string.Format(
                "Target display [{0}] was not found. Available displays: {1}.",
                targetDisplay,
                string.Join("; ", screens.Select(DescribeScreen))));
        }

        private static string NormalizeDisplayIdentifier(string value)
        {
            string normalized = (value ?? string.Empty).Trim().ToUpperInvariant();
            if (normalized.StartsWith(@"\\.\", StringComparison.Ordinal))
                normalized = normalized.Substring(4);

            return normalized;
        }

        private static string DescribeScreen(Screen screen)
        {
            if (screen == null)
                return string.Empty;

            Screen[] screens = Screen.AllScreens;
            int screenIndex = Array.FindIndex(screens, candidate => candidate.DeviceName == screen.DeviceName) + 1;
            Rectangle bounds = screen.Bounds;

            return string.Format(
                "#{0} {1} [{2},{3} {4}x{5}]{6}",
                screenIndex,
                screen.DeviceName,
                bounds.X,
                bounds.Y,
                bounds.Width,
                bounds.Height,
                screen.Primary ? " primary" : string.Empty);
        }

        private static void PositionWindowOnTargetScreen(IntPtr handle, Screen targetScreen)
        {
            if (handle == IntPtr.Zero || targetScreen == null)
                return;

            Rectangle workingArea = targetScreen.WorkingArea;
            ShowWindow(handle, SwRestore);
            Thread.Sleep(150);

            if (!MoveWindow(handle, workingArea.Left, workingArea.Top, workingArea.Width, workingArea.Height, true))
                throw new InvalidOperationException(string.Format("Failed to move AnalyticsCreator to {0}.", DescribeScreen(targetScreen)));

            Thread.Sleep(150);
            ShowWindow(handle, SwShowMaximized);
            Thread.Sleep(150);
        }

        private static IntPtr WaitForMainWindow(Process process, int timeoutMs)
        {
            DateTime deadline = DateTime.UtcNow.AddMilliseconds(timeoutMs);

            while (DateTime.UtcNow <= deadline)
            {
                process.Refresh();
                if (process.MainWindowHandle != IntPtr.Zero)
                    return process.MainWindowHandle;

                Thread.Sleep(200);
            }

            return IntPtr.Zero;
        }

        private static void TryWaitForInputIdle(Process process, int waitMs)
        {
            try
            {
                process.WaitForInputIdle(Math.Max(waitMs, 100));
            }
            catch
            {
            }
        }

        private static string WaitForExpectedWindow(string expectedTitle, int timeoutMs, int pollMs)
        {
            DateTime deadline = DateTime.UtcNow.AddMilliseconds(timeoutMs);

            while (DateTime.UtcNow <= deadline)
            {
                string title = GetForegroundWindowTitle();
                if (TitleMatches(title, expectedTitle))
                    return title;

                Thread.Sleep(Math.Max(pollMs, 50));
            }

            return null;
        }

        private static bool TitleMatches(string actual, string expected)
        {
            if (string.IsNullOrWhiteSpace(expected))
                return false;

            string expectedValue = expected.Trim();
            if (expectedValue == "*")
                return !string.IsNullOrWhiteSpace(actual);

            if (string.IsNullOrWhiteSpace(actual))
                return false;

            string actualValue = actual.Trim();

            return string.Equals(actualValue, expectedValue, StringComparison.OrdinalIgnoreCase)
                || actualValue.IndexOf(expectedValue, StringComparison.OrdinalIgnoreCase) >= 0;
        }

        private static string CaptureWindowWithSnagit(string captureFileName, string hotkey, string stagingRoot, string outputRoot, IEnumerable<string> captureExtensions, int timeoutMs)
        {
            string[] normalizedExtensions = NormalizeCaptureExtensions(captureExtensions);
            string watchRoot = string.IsNullOrWhiteSpace(stagingRoot) ? outputRoot : stagingRoot;
            string[] beforeFiles = EnumerateCaptureFiles(watchRoot, normalizedExtensions)
                .ToArray();

            DateTime baselineUtc = DateTime.UtcNow;
            SendGlobalHotkey(hotkey);

            DateTime deadline = DateTime.UtcNow.AddMilliseconds(timeoutMs);
            while (DateTime.UtcNow <= deadline)
            {
                string newCapture;
                if (TryFindNewCapture(watchRoot, beforeFiles, normalizedExtensions, baselineUtc, out newCapture))
                {
                    string outputPath = ResolveCaptureOutputPath(outputRoot, captureFileName, newCapture);
                    PromoteCaptureFile(newCapture, outputPath);
                    return outputPath;
                }

                Thread.Sleep(200);
            }

            throw new TimeoutException(string.Format(
                "Snagit did not create a capture file ({0}) in [{1}] before timeout.",
                string.Join(", ", normalizedExtensions),
                watchRoot));
        }

        private static string CaptureStepImage(CaptureStep step, RunnerOptions options, Screen targetScreen, string stagingRoot, string outputRoot)
        {
            if (string.Equals(options.CaptureBackend, "display", StringComparison.OrdinalIgnoreCase))
                return CaptureDisplayToFile(step.capture_filename, targetScreen, outputRoot);

            return CaptureWindowWithSnagit(
                step.capture_filename,
                options.SnagitHotkey,
                stagingRoot,
                outputRoot,
                options.CaptureExtensions,
                options.CaptureTimeoutMs);
        }

        private static string CaptureDisplayToFile(string captureFileName, Screen targetScreen, string outputRoot)
        {
            Screen screen = targetScreen ?? Screen.PrimaryScreen;
            if (screen == null)
                throw new InvalidOperationException("No display was available for screenshot capture.");

            string fileName = string.IsNullOrWhiteSpace(captureFileName) ? "capture.png" : captureFileName;
            if (!string.Equals(Path.GetExtension(fileName), ".png", StringComparison.OrdinalIgnoreCase))
                fileName = Path.ChangeExtension(fileName, ".png");

            string outputPath = Path.Combine(outputRoot, fileName);
            string outputDirectory = Path.GetDirectoryName(outputPath);
            if (!string.IsNullOrWhiteSpace(outputDirectory))
                Directory.CreateDirectory(outputDirectory);

            Rectangle bounds = screen.Bounds;
            using (Bitmap bitmap = new Bitmap(bounds.Width, bounds.Height))
            using (Graphics graphics = Graphics.FromImage(bitmap))
            {
                graphics.CopyFromScreen(bounds.Left, bounds.Top, 0, 0, bounds.Size);
                bitmap.Save(outputPath, System.Drawing.Imaging.ImageFormat.Png);
            }

            return outputPath;
        }

        private static bool TryFindNewCapture(string stagingRoot, IEnumerable<string> beforeFiles, IEnumerable<string> captureExtensions, DateTime baselineUtc, out string newCapture)
        {
            newCapture = null;

            if (!Directory.Exists(stagingRoot))
                return false;

            HashSet<string> beforeSet = new HashSet<string>(beforeFiles, StringComparer.OrdinalIgnoreCase);
            List<FileInfo> candidates = EnumerateCaptureFiles(stagingRoot, NormalizeCaptureExtensions(captureExtensions))
                .Select(path => new FileInfo(path))
                .Where(info => !beforeSet.Contains(info.FullName) || info.LastWriteTimeUtc >= baselineUtc)
                .OrderByDescending(info => info.LastWriteTimeUtc)
                .ToList();

            foreach (FileInfo candidate in candidates)
            {
                if (CanOpenFile(candidate.FullName))
                {
                    newCapture = candidate.FullName;
                    return true;
                }
            }

            return false;
        }

        private static IEnumerable<string> EnumerateCaptureFiles(string root, IEnumerable<string> captureExtensions)
        {
            if (!Directory.Exists(root))
                return Enumerable.Empty<string>();

            HashSet<string> allowedExtensions = new HashSet<string>(NormalizeCaptureExtensions(captureExtensions), StringComparer.OrdinalIgnoreCase);
            return Directory
                .GetFiles(root, "*", SearchOption.TopDirectoryOnly)
                .Where(path => allowedExtensions.Contains(Path.GetExtension(path) ?? string.Empty));
        }

        private static string[] NormalizeCaptureExtensions(IEnumerable<string> captureExtensions)
        {
            string[] normalized = (captureExtensions ?? Enumerable.Empty<string>())
                .Select(extension => (extension ?? string.Empty).Trim())
                .Where(extension => !string.IsNullOrWhiteSpace(extension))
                .Select(extension => extension.StartsWith(".", StringComparison.Ordinal) ? extension : "." + extension)
                .Distinct(StringComparer.OrdinalIgnoreCase)
                .ToArray();

            return normalized.Length == 0
                ? new[] { ".snagx", ".snagproj", ".png" }
                : normalized;
        }

        private static string ResolveCaptureOutputPath(string outputRoot, string requestedFileName, string sourceCapturePath)
        {
            string fileName = requestedFileName;
            if (string.IsNullOrWhiteSpace(fileName))
                fileName = Path.GetFileName(sourceCapturePath);

            string sourceExtension = Path.GetExtension(sourceCapturePath) ?? string.Empty;
            if (string.IsNullOrWhiteSpace(Path.GetExtension(fileName)))
                fileName = fileName + sourceExtension;
            else if (!string.Equals(Path.GetExtension(fileName), sourceExtension, StringComparison.OrdinalIgnoreCase))
                fileName = Path.ChangeExtension(fileName, sourceExtension);

            return Path.Combine(outputRoot, fileName);
        }

        private static void PromoteCaptureFile(string sourcePath, string outputPath)
        {
            if (string.Equals(sourcePath, outputPath, StringComparison.OrdinalIgnoreCase))
                return;

            string outputDirectory = Path.GetDirectoryName(outputPath);
            if (!string.IsNullOrWhiteSpace(outputDirectory))
                Directory.CreateDirectory(outputDirectory);

            if (File.Exists(outputPath))
                File.Delete(outputPath);

            try
            {
                File.Move(sourcePath, outputPath);
            }
            catch (IOException)
            {
                File.Copy(sourcePath, outputPath, true);
            }
            catch (UnauthorizedAccessException)
            {
                File.Copy(sourcePath, outputPath, true);
            }
        }

        private static bool CanOpenFile(string path)
        {
            try
            {
                using (FileStream stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                {
                    return stream.Length >= 0;
                }
            }
            catch
            {
                return false;
            }
        }

        private static void SendToken(string token)
        {
            int sleepMs;
            if (TryParseSleepToken(token, out sleepMs))
            {
                Thread.Sleep(sleepMs);
                return;
            }

            if (TryHandleWindowToken(token))
                return;

            if (IsStandaloneAltToken(token))
            {
                PressVirtualKey(VkMenu);
                return;
            }

            string sendKeysValue = ToSendKeys(token);
            if (string.IsNullOrWhiteSpace(sendKeysValue))
                return;

            SendKeys.SendWait(sendKeysValue);
        }

        private static bool TryHandleWindowToken(string token)
        {
            if (string.IsNullOrWhiteSpace(token))
                return false;

            string value = token.Trim();
            if (value.StartsWith("FocusWindow:", StringComparison.OrdinalIgnoreCase))
            {
                string title = value.Substring("FocusWindow:".Length).Trim();
                IntPtr handle = FindVisibleWindowByTitle(title);
                if (handle == IntPtr.Zero)
                    throw new InvalidOperationException(string.Format("Window title [{0}] was not found for focus token.", title));

                SetForegroundWindow(handle);
                Thread.Sleep(100);
                return true;
            }

            if (value.StartsWith("WaitWindow:", StringComparison.OrdinalIgnoreCase))
            {
                string title = value.Substring("WaitWindow:".Length).Trim();
                DateTime deadline = DateTime.UtcNow.AddMilliseconds(5000);
                while (DateTime.UtcNow <= deadline)
                {
                    if (FindVisibleWindowByTitle(title) != IntPtr.Zero)
                        return true;

                    Thread.Sleep(100);
                }

                throw new TimeoutException(string.Format("Window title [{0}] was not found for wait token.", title));
            }

            return false;
        }

        private static bool IsStandaloneAltToken(string token)
        {
            string normalized = (token ?? string.Empty).Trim().ToUpperInvariant();
            return normalized == "ALT" || normalized == "MENU";
        }

        private static void PressVirtualKey(byte key)
        {
            keybd_event(key, 0, 0, UIntPtr.Zero);
            Thread.Sleep(20);
            keybd_event(key, 0, KeyEventKeyUp, UIntPtr.Zero);
            Thread.Sleep(100);
        }

        private static bool TryParseSleepToken(string token, out int sleepMs)
        {
            sleepMs = 0;
            if (string.IsNullOrWhiteSpace(token))
                return false;

            string value = token.Trim();
            string[] prefixes = { "Sleep:", "Wait:", "Delay:" };
            foreach (string prefix in prefixes)
            {
                if (!value.StartsWith(prefix, StringComparison.OrdinalIgnoreCase))
                    continue;

                string milliseconds = value.Substring(prefix.Length).Trim();
                if (!int.TryParse(milliseconds, out sleepMs))
                    throw new InvalidOperationException(string.Format("Invalid delay token [{0}].", token));

                sleepMs = Math.Max(sleepMs, 0);
                return true;
            }

            return false;
        }

        private static void SendGlobalHotkey(string token)
        {
            if (string.IsNullOrWhiteSpace(token))
                return;

            string[] parts = token
                .Split(new[] { '+' }, StringSplitOptions.RemoveEmptyEntries)
                .Select(part => part.Trim())
                .Where(part => !string.IsNullOrWhiteSpace(part))
                .ToArray();

            if (parts.Length == 0)
                return;

            List<byte> modifiers = new List<byte>();
            for (int index = 0; index < parts.Length - 1; index++)
            {
                switch (parts[index].Trim().ToUpperInvariant())
                {
                    case "CTRL":
                    case "CONTROL":
                        modifiers.Add(VkControl);
                        break;
                    case "ALT":
                    case "MENU":
                        modifiers.Add(VkMenu);
                        break;
                    case "SHIFT":
                        modifiers.Add(VkShift);
                        break;
                    default:
                        throw new InvalidOperationException(string.Format("Unsupported modifier [{0}] in token [{1}].", parts[index], token));
                }
            }

            byte mainKey = ToVirtualKeyCode(parts[parts.Length - 1]);

            foreach (byte modifier in modifiers)
            {
                keybd_event(modifier, 0, 0, UIntPtr.Zero);
                Thread.Sleep(20);
            }

            keybd_event(mainKey, 0, 0, UIntPtr.Zero);
            Thread.Sleep(20);
            keybd_event(mainKey, 0, KeyEventKeyUp, UIntPtr.Zero);

            for (int index = modifiers.Count - 1; index >= 0; index--)
            {
                keybd_event(modifiers[index], 0, KeyEventKeyUp, UIntPtr.Zero);
                Thread.Sleep(20);
            }

            Thread.Sleep(100);
        }

        private static string ToSendKeys(string token)
        {
            if (string.IsNullOrWhiteSpace(token))
                return string.Empty;

            string[] parts = token.Split(new[] { '+' }, StringSplitOptions.RemoveEmptyEntries);
            if (parts.Length == 0)
                return string.Empty;

            StringBuilder modifiers = new StringBuilder();
            int index;
            for (index = 0; index < parts.Length - 1; index++)
            {
                string part = parts[index].Trim().ToUpperInvariant();
                switch (part)
                {
                    case "CTRL":
                    case "CONTROL":
                        modifiers.Append("^");
                        break;
                    case "ALT":
                    case "MENU":
                        modifiers.Append("%");
                        break;
                    case "SHIFT":
                        modifiers.Append("+");
                        break;
                    default:
                        throw new InvalidOperationException(string.Format("Unsupported modifier [{0}] in token [{1}].", parts[index], token));
                }
            }

            return modifiers + TranslateKey(parts[parts.Length - 1]);
        }

        private static string TranslateKey(string token)
        {
            string normalized = (token ?? string.Empty).Trim().ToUpperInvariant();

            if (normalized.Length == 1)
            {
                char value = normalized[0];
                if ((value >= 'A' && value <= 'Z') || (value >= '0' && value <= '9'))
                    return normalized.ToLowerInvariant();
            }

            switch (normalized)
            {
                case "ESC":
                case "ESCAPE":
                    return "{ESC}";
                case "ENTER":
                case "RETURN":
                    return "{ENTER}";
                case "TAB":
                    return "{TAB}";
                case "RIGHT":
                    return "{RIGHT}";
                case "LEFT":
                    return "{LEFT}";
                case "UP":
                    return "{UP}";
                case "DOWN":
                    return "{DOWN}";
                case "F1":
                case "F2":
                case "F3":
                case "F4":
                case "F5":
                case "F6":
                case "F7":
                case "F8":
                case "F9":
                case "F10":
                case "F11":
                case "F12":
                    return "{" + normalized + "}";
                case "PRINTSCREEN":
                case "PRTSC":
                case "PRTSCN":
                    return "{PRTSC}";
                default:
                    throw new InvalidOperationException(string.Format("Unsupported key token [{0}].", token));
            }
        }

        private static byte ToVirtualKeyCode(string token)
        {
            string normalized = (token ?? string.Empty).Trim().ToUpperInvariant();

            if (normalized.Length == 1)
            {
                char value = normalized[0];
                if (value >= 'A' && value <= 'Z')
                    return (byte)value;

                if (value >= '0' && value <= '9')
                    return (byte)value;
            }

            switch (normalized)
            {
                case "ESC":
                case "ESCAPE":
                    return 0x1B;
                case "ENTER":
                case "RETURN":
                    return 0x0D;
                case "TAB":
                    return 0x09;
                case "RIGHT":
                    return 0x27;
                case "LEFT":
                    return 0x25;
                case "UP":
                    return 0x26;
                case "DOWN":
                    return 0x28;
                case "F1":
                    return 0x70;
                case "F2":
                    return 0x71;
                case "F3":
                    return 0x72;
                case "F4":
                    return 0x73;
                case "F5":
                    return 0x74;
                case "F6":
                    return 0x75;
                case "F7":
                    return 0x76;
                case "F8":
                    return 0x77;
                case "F9":
                    return 0x78;
                case "F10":
                    return 0x79;
                case "F11":
                    return 0x7A;
                case "F12":
                    return 0x7B;
                case "PRINTSCREEN":
                case "PRTSC":
                case "PRTSCN":
                    return 0x2C;
                default:
                    throw new InvalidOperationException(string.Format("Unsupported key token [{0}].", token));
            }
        }

        private static string GetForegroundWindowTitle()
        {
            IntPtr handle = GetForegroundWindow();
            if (handle == IntPtr.Zero)
                return null;

            return GetWindowTitle(handle);
        }

        private static string GetWindowTitle(IntPtr handle)
        {
            if (handle == IntPtr.Zero)
                return null;

            int length = GetWindowTextLength(handle);
            StringBuilder builder = new StringBuilder(length + 1);
            GetWindowText(handle, builder, builder.Capacity);
            return builder.ToString();
        }

        private static IntPtr FindProcessWindowByTitle(int processId, string title)
        {
            if (processId <= 0 || string.IsNullOrWhiteSpace(title))
                return IntPtr.Zero;

            IntPtr matchedHandle = IntPtr.Zero;
            string expectedTitle = title.Trim();

            EnumWindows(delegate (IntPtr handle, IntPtr parameter)
            {
                if (!IsWindowVisible(handle))
                    return true;

                uint windowProcessId;
                GetWindowThreadProcessId(handle, out windowProcessId);
                if (windowProcessId != processId)
                    return true;

                string actualTitle = GetWindowTitle(handle);
                if (TitleMatches(actualTitle, expectedTitle))
                {
                    matchedHandle = handle;
                    return false;
                }

                return true;
            }, IntPtr.Zero);

            return matchedHandle;
        }

        private static IntPtr FindVisibleWindowByTitle(string title)
        {
            if (string.IsNullOrWhiteSpace(title))
                return IntPtr.Zero;

            IntPtr matchedHandle = IntPtr.Zero;
            string expectedTitle = title.Trim();

            EnumWindows(delegate (IntPtr handle, IntPtr parameter)
            {
                if (!IsWindowVisible(handle))
                    return true;

                string actualTitle = GetWindowTitle(handle);
                if (TitleMatches(actualTitle, expectedTitle))
                {
                    matchedHandle = handle;
                    return false;
                }

                return true;
            }, IntPtr.Zero);

            return matchedHandle;
        }

        private static void HideConsoleWindow()
        {
            IntPtr consoleHandle = GetConsoleWindow();
            if (consoleHandle != IntPtr.Zero)
                ShowWindow(consoleHandle, SwHide);
        }

        private static void TryEnableDpiAwareness()
        {
            try
            {
                SetProcessDPIAware();
            }
            catch
            {
            }
        }

        private static string ResolvePath(string path)
        {
            if (string.IsNullOrWhiteSpace(path))
                return path;

            string expanded = Environment.ExpandEnvironmentVariables(path);
            if (Path.IsPathRooted(expanded))
                return expanded;

            return Path.GetFullPath(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, expanded));
        }

        private static string UtcNow()
        {
            return DateTime.UtcNow.ToString("o");
        }

        private sealed class Manifest
        {
            public List<CaptureStep> steps { get; set; }
        }

        private sealed class CaptureStep
        {
            public string name { get; set; }
            public List<string> keys { get; set; }
            public string expected_window_title { get; set; }
            public string capture_filename { get; set; }
            public bool close_after_capture { get; set; }
            public int timeout_ms { get; set; }
        }

        private sealed class RunLog
        {
            public string started_utc { get; set; }
            public string completed_utc { get; set; }
            public string manifest_file { get; set; }
            public string output_root { get; set; }
            public string staging_root { get; set; }
            public string process_name { get; set; }
            public string app_path { get; set; }
            public string resolved_app_path { get; set; }
            public string snagit_hotkey { get; set; }
            public string target_display { get; set; }
            public string resolved_display { get; set; }
            public string capture_extensions { get; set; }
            public string status { get; set; }
            public string error { get; set; }
            public List<StepRunLog> steps { get; set; }
        }

        private sealed class StepRunLog
        {
            public string name { get; set; }
            public string started_utc { get; set; }
            public string completed_utc { get; set; }
            public List<string> key_sequence { get; set; }
            public string expected_window_title { get; set; }
            public string actual_window_title { get; set; }
            public string capture_filename { get; set; }
            public string output_path { get; set; }
            public string status { get; set; }
            public string error { get; set; }
        }

        private sealed class RunnerOptions
        {
            public string ProcessName { get; private set; }
            public string AppPath { get; private set; }
            public string ManifestPath { get; private set; }
            public string OutputRoot { get; private set; }
            public string StagingRoot { get; private set; }
            public string SnagitHotkey { get; private set; }
            public string CaptureBackend { get; private set; }
            public string TargetDisplay { get; private set; }
            public string[] CaptureExtensions { get; private set; }
            public int StepDelayMs { get; private set; }
            public int WindowPollMs { get; private set; }
            public int PostWindowDelayMs { get; private set; }
            public int CaptureTimeoutMs { get; private set; }
            public int StartupDelayMs { get; private set; }
            public int AppLaunchTimeoutMs { get; private set; }
            public int AppCloseTimeoutMs { get; private set; }
            public int LoginDetectTimeoutMs { get; private set; }
            public int LoginPostSubmitDelayMs { get; private set; }
            public bool CloseAppAfterEachCapture { get; private set; }
            public bool HideConsoleOnStart { get; private set; }
            public bool AcceptLoginDialog { get; private set; }
            public string LoginWindowTitle { get; private set; }
            public string LoginSubmitKey { get; private set; }

            public static RunnerOptions Load(IEnumerable<string> args)
            {
                RunnerOptions options = new RunnerOptions
                {
                    ProcessName = GetSetting("ProcessName", "AnalyticsCreator"),
                    AppPath = GetSetting("AppPath", null),
                    ManifestPath = GetSetting("ManifestFile", "dry-run-5.json"),
                    OutputRoot = GetSetting("OutputRoot", @"E:\Clients\AnalyticsCreator\Project\Screenshots\dry-run-5"),
                    StagingRoot = GetSetting("StagingRoot", null),
                    SnagitHotkey = GetSetting("SnagitHotkey", "Ctrl+Shift+Alt+5"),
                    CaptureBackend = GetSetting("CaptureBackend", "snagit"),
                    TargetDisplay = GetSetting("TargetDisplay", null),
                    CaptureExtensions = NormalizeCaptureExtensions(SplitListSetting(GetSetting("CaptureExtensions", ".snagx,.snagproj,.png"))),
                    StepDelayMs = GetIntSetting("StepDelayMs", 250),
                    WindowPollMs = GetIntSetting("WindowPollMs", 100),
                    PostWindowDelayMs = GetIntSetting("PostWindowDelayMs", 500),
                    CaptureTimeoutMs = GetIntSetting("CaptureTimeoutMs", 10000),
                    StartupDelayMs = GetIntSetting("StartupDelayMs", 3000),
                    AppLaunchTimeoutMs = GetIntSetting("AppLaunchTimeoutMs", 15000),
                    AppCloseTimeoutMs = GetIntSetting("AppCloseTimeoutMs", 5000),
                    LoginDetectTimeoutMs = GetIntSetting("LoginDetectTimeoutMs", 4000),
                    LoginPostSubmitDelayMs = GetIntSetting("LoginPostSubmitDelayMs", 4000),
                    CloseAppAfterEachCapture = GetBoolSetting("CloseAppAfterEachCapture", true),
                    HideConsoleOnStart = GetBoolSetting("HideConsoleOnStart", true),
                    AcceptLoginDialog = GetBoolSetting("AcceptLoginDialog", true),
                    LoginWindowTitle = GetSetting("LoginWindowTitle", "Login"),
                    LoginSubmitKey = GetSetting("LoginSubmitKey", "Enter")
                };

                foreach (string rawArg in args ?? Enumerable.Empty<string>())
                {
                    string arg = rawArg ?? string.Empty;
                    if (!arg.StartsWith("--", StringComparison.Ordinal))
                        continue;

                    string[] pair = arg.Substring(2).Split(new[] { '=' }, 2);
                    string key = pair[0].Trim().ToLowerInvariant();
                    string value = pair.Length > 1 ? pair[1].Trim().Trim('"') : "true";

                    switch (key)
                    {
                        case "manifest":
                            options.ManifestPath = value;
                            break;
                        case "output-root":
                            options.OutputRoot = value;
                            break;
                        case "staging-root":
                            options.StagingRoot = value;
                            break;
                        case "hotkey":
                            options.SnagitHotkey = value;
                            break;
                        case "capture-backend":
                            options.CaptureBackend = value;
                            break;
                        case "capture-extensions":
                            options.CaptureExtensions = NormalizeCaptureExtensions(SplitListSetting(value));
                            break;
                        case "target-display":
                            options.TargetDisplay = value;
                            break;
                        case "process-name":
                            options.ProcessName = value;
                            break;
                        case "app-path":
                            options.AppPath = value;
                            break;
                        case "startup-delay-ms":
                            int startupDelay;
                            if (int.TryParse(value, out startupDelay))
                                options.StartupDelayMs = startupDelay;
                            break;
                        case "close-app-after-each-capture":
                            options.CloseAppAfterEachCapture = ParseBool(value, true);
                            break;
                        case "app-close-timeout-ms":
                            int closeTimeout;
                            if (int.TryParse(value, out closeTimeout))
                                options.AppCloseTimeoutMs = closeTimeout;
                            break;
                        case "accept-login-dialog":
                            options.AcceptLoginDialog = ParseBool(value, true);
                            break;
                        case "login-detect-timeout-ms":
                            int loginDetectTimeout;
                            if (int.TryParse(value, out loginDetectTimeout))
                                options.LoginDetectTimeoutMs = loginDetectTimeout;
                            break;
                        case "login-post-submit-delay-ms":
                            int loginPostSubmitDelay;
                            if (int.TryParse(value, out loginPostSubmitDelay))
                                options.LoginPostSubmitDelayMs = loginPostSubmitDelay;
                            break;
                        case "login-window-title":
                            options.LoginWindowTitle = value;
                            break;
                        case "login-submit-key":
                            options.LoginSubmitKey = value;
                            break;
                        case "hide-console":
                            options.HideConsoleOnStart = ParseBool(value, true);
                            break;
                    }
                }

                if (string.IsNullOrWhiteSpace(options.StagingRoot))
                    options.StagingRoot = options.OutputRoot;

                return options;
            }

            private static string GetSetting(string key, string defaultValue)
            {
                string value = ConfigurationManager.AppSettings[key];
                return string.IsNullOrWhiteSpace(value) ? defaultValue : value;
            }

            private static int GetIntSetting(string key, int defaultValue)
            {
                int value;
                return int.TryParse(ConfigurationManager.AppSettings[key], out value) ? value : defaultValue;
            }

            private static bool GetBoolSetting(string key, bool defaultValue)
            {
                string value = ConfigurationManager.AppSettings[key];
                return ParseBool(value, defaultValue);
            }

            private static bool ParseBool(string value, bool defaultValue)
            {
                bool parsed;
                return bool.TryParse(value, out parsed) ? parsed : defaultValue;
            }

            private static IEnumerable<string> SplitListSetting(string value)
            {
                return (value ?? string.Empty)
                    .Split(new[] { ',', ';' }, StringSplitOptions.RemoveEmptyEntries)
                    .Select(item => item.Trim())
                    .Where(item => !string.IsNullOrWhiteSpace(item));
            }
        }

        [DllImport("user32.dll")]
        private static extern bool SetForegroundWindow(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern IntPtr GetForegroundWindow();

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetWindowText(IntPtr hWnd, StringBuilder text, int maxCount);

        [DllImport("user32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetWindowTextLength(IntPtr hWnd);

        [DllImport("kernel32.dll")]
        private static extern IntPtr GetConsoleWindow();

        [DllImport("user32.dll")]
        private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

        [DllImport("user32.dll")]
        private static extern bool MoveWindow(IntPtr hWnd, int x, int y, int nWidth, int nHeight, bool bRepaint);

        [DllImport("user32.dll")]
        private static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [DllImport("user32.dll")]
        private static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

        [DllImport("user32.dll")]
        private static extern bool IsWindowVisible(IntPtr hWnd);

        [DllImport("user32.dll")]
        private static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
    }
}
