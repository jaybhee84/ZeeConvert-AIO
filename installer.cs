// Setup exe: carries ZeeConvert-AIO.ps1 inside and runs its -Install with a small progress window.
using System;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Windows.Forms;

static class Setup {
    const string Title = "ZeeConvert-AIO Setup";

    [STAThread]
    static void Main(string[] args) {
        Application.EnableVisualStyles();
        bool update = Array.IndexOf(args, "/update") >= 0;  // the app already asked
        if (!update && MessageBox.Show("Install ZeeConvert-AIO?\n\nThis adds a \"Convert to\" item to the right-click menu of documents, videos, audio and images. FFmpeg will be downloaded if it is missing.\n\nWindows will ask once for permission to trust ZeeConvert-AIO, so it can appear in the main right-click menu.",
                Title, MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;

        string dir = Path.Combine(Path.GetTempPath(), "ZeeConvert-AIO-setup-" + Guid.NewGuid());
        Directory.CreateDirectory(dir);
        string script = Path.Combine(dir, "ZeeConvert-AIO.ps1");
        foreach (var name in typeof(Setup).Assembly.GetManifestResourceNames())
            using (var res = typeof(Setup).Assembly.GetManifestResourceStream(name))
            using (var f = File.Create(Path.Combine(dir, name))) res.CopyTo(f);

        var form = new Form { Text = Title, Width = 420, Height = 130, FormBorderStyle = FormBorderStyle.FixedDialog,
            MaximizeBox = false, MinimizeBox = false, StartPosition = FormStartPosition.CenterScreen, ControlBox = false,
            Icon = new System.Drawing.Icon(Path.Combine(dir, "ZeeConvert-AIO.ico")) };
        form.Controls.Add(new Label { Text = "Installing... downloading FFmpeg can take a few minutes.", Left = 15, Top = 15, Width = 380 });
        form.Controls.Add(new ProgressBar { Style = ProgressBarStyle.Marquee, Left = 15, Top = 45, Width = 375 });

        int code = -1; string output = "";
        form.Shown += delegate {
            new Thread(() => {
                try {
                    var psi = new ProcessStartInfo("powershell.exe",
                        "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\" -Install") {
                        UseShellExecute = false, CreateNoWindow = true, RedirectStandardOutput = true, RedirectStandardError = true };
                    using (var p = Process.Start(psi)) {
                        var err = p.StandardError.ReadToEndAsync();
                        output = p.StandardOutput.ReadToEnd() + err.Result;
                        p.WaitForExit(); code = p.ExitCode;
                    }
                } catch (Exception e) { output = e.Message; }
                form.BeginInvoke((Action)delegate {
                    form.Hide();
                    var lines = output.Trim().Split('\n');  // the last line says which menu it went into
                    if (code == 0)
                        MessageBox.Show(lines[lines.Length - 1].Trim() + "\n\nRight-click a file and choose \"Convert with ZeeConvert-AIO\". Uninstall it from Settings > Apps.",
                            Title, MessageBoxButtons.OK, MessageBoxIcon.Information);
                    else
                        MessageBox.Show("Installation failed.\n\n" + output.Trim(), Title, MessageBoxButtons.OK, MessageBoxIcon.Error);
                    form.Close();
                });
            }) { IsBackground = true }.Start();
        };
        Application.Run(form);
        try { Directory.Delete(dir, true); } catch { }
    }
}
