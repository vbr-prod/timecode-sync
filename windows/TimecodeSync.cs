using System;
using System.Diagnostics;
using System.Net;
using System.Security.Cryptography;
using System.Web.Script.Serialization;
using System.Linq;
using System.Text.RegularExpressions;
using System.Drawing;
using System.IO;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using System.Reflection;

[assembly: AssemblyTitle("Timecode Sync")]
[assembly: AssemblyProduct("Timecode Sync")]
[assembly: AssemblyVersion("0.5.2.0")]

sealed class TimecodeWindow : Form
{
    readonly TableLayoutPanel layout = new TableLayoutPanel();
    readonly FlowLayoutPanel nav = new FlowLayoutPanel();
    readonly Label eyebrow = new Label(), title = new Label(), caption = new Label();
    readonly Panel body = new Panel();
    readonly System.Windows.Forms.Timer clock = new System.Windows.Forms.Timer();
    readonly Color ink = Color.FromArgb(25, 34, 45), blue = Color.FromArgb(22, 79, 155);
    readonly string root = AppDomain.CurrentDomain.BaseDirectory;
    int guideStep;
    bool duration, busy;

    [STAThread]
    static void Main()
    {
        bool first;
        using (var mutex = new Mutex(true, @"Local\TimecodeSyncCameraUI", out first))
        {
            if (!first) { MessageBox.Show("Timecode Sync est déjà ouvert."); return; }
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            using (var window = new TimecodeWindow()) Application.Run(window);
        }
    }

    public TimecodeWindow()
    {
        Text = "Timecode Sync";
        Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
        Font = new Font("Segoe UI", 11);
        AutoScaleMode = AutoScaleMode.Dpi;
        ClientSize = new Size(800, 570);
        MinimumSize = new Size(690, 530);
        StartPosition = FormStartPosition.CenterScreen;
        BackColor = Color.White;
        ForeColor = ink;
        layout.Dock = DockStyle.Fill;
        layout.Padding = new Padding(30, 22, 30, 18);
        layout.ColumnCount = 1;
        layout.RowCount = 5;
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 28));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 56));
        layout.RowStyles.Add(new RowStyle(SizeType.Percent, 100));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 78));
        layout.RowStyles.Add(new RowStyle(SizeType.Absolute, 56));
        eyebrow.ForeColor = blue;
        title.Font = new Font("Segoe UI", 23, FontStyle.Bold);
        foreach (Control c in new Control[] {eyebrow, title, body, caption, nav})
        {
            c.Dock = DockStyle.Fill;
            layout.Controls.Add(c);
        }
        caption.TextAlign = ContentAlignment.MiddleLeft;
        nav.WrapContents = false;
        Controls.Add(layout);
        FormClosing += (s,e) => { if (busy) { e.Cancel = true; System.Media.SystemSounds.Beep.Play(); } };
        clock.Interval = 25;
        clock.Tick += (s,e) => { if (clockLabel != null) clockLabel.Text = Timecode(DateTime.Now); };
        Home();
    }

    Label clockLabel;
    public static string Timecode(DateTime t)
    {
        return t.ToString("HH:mm:ss", System.Globalization.CultureInfo.InvariantCulture) + ":" + (t.Millisecond / 40).ToString("00");
    }
    void ClearChildren(Control parent)
    {
        while (parent.Controls.Count > 0) parent.Controls[0].Dispose();
    }
    void Page(string section, string heading, string text)
    {
        clock.Stop();
        clockLabel = null;
        ClearChildren(body);
        ClearChildren(nav);
        eyebrow.Text = section;
        title.Text = heading;
        caption.Text = text;
    }
    Button ActionButton(string text, Action action, bool primary = false)
    {
        var b = new Button {Text = text, AutoSize = true, MinimumSize = new Size(90, 43),
            Padding = new Padding(11, 2, 11, 2), Margin = new Padding(0, 4, 8, 4),
            FlatStyle = FlatStyle.Flat, BackColor = primary ? blue : Color.White,
            ForeColor = primary ? Color.White : ink, Cursor = Cursors.Hand};
        b.FlatAppearance.BorderColor = primary ? blue : Color.LightGray;
        b.Click += (s,e) => action();
        return b;
    }
    void Nav(string text, Action action, bool primary = false) { nav.Controls.Add(ActionButton(text, action, primary)); }
    void Home()
    {
        Page("SONY FX30", "Timecode Sync", "Référence de synchronisation : heure locale de ce PC.");
        var menu = new FlowLayoutPanel { Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false };
        menu.Controls.Add(ActionButton("Synchroniser une caméra", SyncPage, true));
        menu.Controls.Add(ActionButton("Comparer les timecodes", Compare));
        menu.Controls.Add(ActionButton("Afficher la durée de la prise", () => Guide(true, 0)));
        body.Controls.Add(menu);
        Nav("Rechercher une mise à jour…", CheckUpdate);
    }
    const string Repo = "https://github.com/vbr-prod/timecode-sync";
    const string Releases = "https://api.github.com/repos/vbr-prod/timecode-sync/releases";
    public sealed class Asset { public string name { get; set; } public string digest { get; set; } }
    public sealed class Release {
        public string tag_name { get; set; }
        public bool prerelease { get; set; }
        public bool draft { get; set; }
        public Asset[] assets { get; set; }
    }
    static Version StableVersion(Release r)
    {
        Version v;
        if (r.draft || r.prerelease || !Regex.IsMatch(r.tag_name ?? "", @"^v[0-9]+\.[0-9]+\.[0-9]+$") ||
            !Version.TryParse(r.tag_name.Substring(1), out v)) return null;
        return v;
    }
    static string SetupName(Version v) { return "Timecode-Sync-" + v + "-Windows-x64-Setup.exe"; }
    async void CheckUpdate()
    {
        if (busy) return;
        busy = true;
        layout.Enabled = false;
        string folder = null;
        bool launched = false;
        try {
            caption.Text = "Recherche des mises à jour Windows sur GitHub…";
            Version current = Assembly.GetExecutingAssembly().GetName().Version;
            Version latest = current;
            Asset setup = null;
            var parser = new JavaScriptSerializer();
            using (var client = new WebClient()) {
                client.Headers[HttpRequestHeader.UserAgent] = "Timecode-Sync-Windows";
                for (int page = 1; ; page++) {
                    var json = await client.DownloadStringTaskAsync(Releases + "?per_page=50&page=" + page);
                    var items = parser.Deserialize<Release[]>(json);
                    foreach (var item in items) {
                        var v = StableVersion(item);
                        if (v == null || v <= latest || item.assets == null) continue;
                        var asset = item.assets.FirstOrDefault(a => a.name == SetupName(v));
                        if (asset != null) { latest = v; setup = asset; }
                    }
                    if (items.Length < 50) break;
                }
                if (setup == null) { caption.Text = "Timecode Sync " + current.ToString(3) + " est à jour."; return; }
                if (MessageBox.Show(this, "Installer Timecode Sync " + latest + " pour Windows ?", "Mise à jour disponible",
                    MessageBoxButtons.YesNo, MessageBoxIcon.Question) != DialogResult.Yes) {
                    caption.Text = "Version " + latest + " disponible."; return;
                }
                if (!Regex.IsMatch(setup.digest ?? "", "^sha256:[0-9a-f]{64}$"))
                    throw new IOException("GitHub ne fournit pas d’empreinte valide pour cet installateur.");
                folder = Directory.CreateDirectory(Path.Combine(Path.GetTempPath(), "TimecodeSync-" + Guid.NewGuid().ToString("N"))).FullName;
                string file = Path.Combine(folder, setup.name);
                caption.Text = "Téléchargement de la version " + latest + "…";
                await client.DownloadFileTaskAsync(new Uri(Repo + "/releases/download/v" + latest + "/" + setup.name), file);
                using (var sha = SHA256.Create())
                using (var input = File.OpenRead(file)) {
                    string hash = BitConverter.ToString(sha.ComputeHash(input)).Replace("-", "").ToLowerInvariant();
                    if ("sha256:" + hash != setup.digest) throw new IOException("L’empreinte de l’installateur diffère de celle publiée par GitHub.");
                }
                Process.Start(new ProcessStartInfo(file) { UseShellExecute = true });
                launched = true;
            }
        } catch (Exception ex) { caption.Text = "Mise à jour interrompue. " + ex.Message; }
        finally {
            busy = false; layout.Enabled = true;
            if (launched) Close();
            else if (folder != null) { try { Directory.Delete(folder, true); } catch (IOException) {} }
        }
    }
    void Picture(string name)
    {
        var pic = new PictureBox { Dock = DockStyle.Fill, SizeMode = PictureBoxSizeMode.Zoom,
                                  ImageLocation = Path.Combine(root, "art", name) };
        body.Controls.Add(pic);
    }
    void SyncPage()
    {
        Page("SYNCHRONISATION  ·  1 / 2", "Connecter la FX30",
             "Branchez une seule FX30 en USB. Sélectionnez « Pdv à distance », puis revenez à l’écran de prise de vue.");
        Picture("usb.png");
        Nav("Accueil", Home);
        Nav("Tester la connexion", () => RunCamera(true), true);
    }
    void Ready()
    {
        Page("SYNCHRONISATION  ·  2 / 2", "Synchroniser avec le PC",
            "La caméra utilisera Free Run et Preset. L’écran de contrôle affichera la durée de la prise.");
        Clock();
        Nav("Retour", SyncPage);
        Nav("Synchroniser", () => RunCamera(false), true);
    }
    async void RunCamera(bool check)
    {
        if (busy) return;
        busy = true;
        nav.Enabled = false;
        caption.Text = check ? "Lecture du préréglage de la caméra…" : "Synchronisation et relecture du préréglage…";
        try
        {
            string dir = Path.Combine(root, "camera");
            var si = new ProcessStartInfo(Path.Combine(dir, "tc-camera.exe"), check ? "--check-access" : "--sync") {
                WorkingDirectory = dir, UseShellExecute = false, CreateNoWindow = true,
                RedirectStandardOutput = true, RedirectStandardError = true,
                StandardOutputEncoding = Encoding.UTF8, StandardErrorEncoding = Encoding.UTF8 };
            using (var p = Process.Start(si))
            {
                var stdout = p.StandardOutput.ReadToEndAsync();
                var stderr = p.StandardError.ReadToEndAsync();
                bool exited = await Task.Run(() => p.WaitForExit(60000));
                if (!exited) { p.Kill(); throw new IOException("Délai dépassé. Rebranchez la FX30 puis vérifiez son timecode."); }
                string[] lines = (await stdout).Split(new[] {'\r', '\n'}, StringSplitOptions.RemoveEmptyEntries);
                string error = (await stderr).Split(new[] {'\r', '\n'}, StringSplitOptions.RemoveEmptyEntries)
                    .LastOrDefault(line => line.StartsWith("TC_ERROR "));
                string result = lines.LastOrDefault(line => check ? line == "TC_ACCESS_OK" :
                    Regex.IsMatch(line, @"^TC_OK (?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d:00$"));
                if (p.ExitCode != 0 || result == null)
                    throw new IOException(error == null ? "Connexion impossible. Vérifiez le pilote Sony et le composant Visual C++ x64." : error.Substring(9));
                if (check) Ready();
                else
                {
                    Page("SYNCHRONISATION", "Préréglage confirmé", "La FX30 a relu " + result.Substring(6) + ". Vous pouvez maintenant comparer les écrans.");
                    Clock();
                    Nav("Accueil", Home);
                    Nav("Comparer les timecodes", Compare, true);
                }
            }
        }
        catch (Exception ex) { caption.Text = ex.Message; }
        finally { busy = false; nav.Enabled = true; }
    }
    void Clock()
    {
        clockLabel = new Label {Text = Timecode(DateTime.Now), Dock = DockStyle.Fill,
            TextAlign = ContentAlignment.MiddleCenter, Font = new Font("Consolas", 44, FontStyle.Bold)};
        body.Controls.Add(clockLabel);
        clock.Start();
    }
    void Compare()
    {
        Page("COMPARAISON VISUELLE", "Horloge du PC",
            "Comparez cet affichage à 25 images/s avec le timecode affiché sur la FX30.");
        Clock();
        Nav("Accueil", Home);
        Nav("Afficher le timecode sur la FX30", () => Guide(false, 0), true);
    }
    void Guide(bool showDuration, int step)
    {
        duration = showDuration;
        guideStep = step;
        string choice = duration ? "Durée" : "TC";
        string[] names = {"Appuyer sur MENU", "Ouvrir Réglage", "Choisir Option affichage", "Ouvrir Régl. d’aff. TC/UB", "Choisir " + choice};
        string[] text = {"Appuyez sur MENU au-dessus de l’écran du boîtier.", "Dans la colonne de gauche, sélectionnez la mallette jaune.",
            "Avec la molette, ouvrez le groupe Option affichage.", "Sélectionnez cette ligne et appuyez au centre de la molette.",
            "Validez " + choice + " puis revenez à l’écran de prise de vue."};
        string[] images = {"FX30.jpg", "setup.png", "display.png", "tcub.png", duration ? "duration.png" : "tc.png"};
        Page((duration ? "DURÉE DE LA PRISE" : "TIMECODE CAMÉRA") + "  ·  " + (step + 1) + " / 5", names[step], text[step]);
        Picture(images[step]);
        Nav("Fermer", () => { if (duration) Home(); else Compare(); });
        if (step > 0) Nav("Précédent", () => Guide(duration, guideStep - 1));
        if (step < 4) Nav("Suivant", () => Guide(duration, guideStep + 1), true);
        else Nav("Terminer", () => { if (duration) Home(); else Compare(); }, true);
    }
}
