using System;
using System.Collections.Generic;
using System.Linq;
using Windows.Storage;
using Windows.System;
using Windows.UI.Xaml;
using Windows.UI.Xaml.Controls;
using Windows.UI.Xaml.Input;
using Windows.Web.Http;

namespace H4Browser
{
    public sealed partial class MainPage : Page
    {
        const string HomeRemote = "https://haypper.github.io/H4YZ1N-Browser-Xbox/home.html";
        const string HomeLocal = "ms-appx-web:///home.html";
        static readonly string[] UaPresets = {
            "",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64; Xbox; Xbox One) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36 Edge/44.18363.8131",
            "Mozilla/5.0 (SMART-TV; LINUX; Tizen 10.0) AppleWebKit/537.36 (KHTML, like Gecko) 130.0.6723.116/10.0 TV Safari/537.36",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36"
        };
        const string AdblockJs = @"(function(){if(window.__h4ad)return;window.__h4ad=1;
var bad=['doubleclick.net','googlesyndication.com','google-analytics.com','googletagmanager.com','connect.facebook.net','amazon-adsystem.com','taboola.com','outbrain.com','scorecardresearch.com','hotjar.com'];
function clean(){document.querySelectorAll('iframe,script,img').forEach(function(e){var s=e.src||'';for(var i=0;i<bad.length;i++){if(s.indexOf(bad[i])>=0){e.remove();break;}}});}
clean();new MutationObserver(clean).observe(document.documentElement,{childList:true,subtree:true});})();";

        class Tab
        {
            public WebView View; public Button Header; public string SuspendedUrl;
            public double Zoom = 1.0;
        }
        readonly List<Tab> _tabs = new List<Tab>();
        Tab _active;
        bool _fullscreen;
        string _devtoolsJs;
        ApplicationDataContainer Settings => ApplicationData.Current.LocalSettings;

        public MainPage()
        {
            InitializeComponent();
            LoadSettings();
            NewTab(HomeRemote);
            var timer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(2) };
            timer.Tick += (s, e) => MemText.Text =
                "Abas: " + _tabs.Count + "   Memoria do app: " +
                Math.Round(GC.GetTotalMemory(false) / 1048576.0) + " MB";
            timer.Start();
        }

        // ---------- abas ----------
        Tab NewTab(string url)
        {
            var tab = new Tab { View = new WebView() };
            tab.Header = new Button { Content = "Nova aba  ✕", MaxWidth = 240 };
            tab.Header.Click += (s, e) => Activate(tab);
            tab.Header.RightTapped += (s, e) => CloseTab(tab);
            tab.View.NewWindowRequested += (s, e) => { e.Handled = true; NewTab(e.Uri.ToString()); };
            tab.View.NavigationStarting += (s, e) => { if (tab == _active) StatusText.Text = "Carregando " + e.Uri; };
            tab.View.NavigationCompleted += async (s, e) =>
            {
                tab.Header.Content = Truncate(tab.View.DocumentTitle, 22) + "  ✕";
                if (tab == _active)
                {
                    AddressBox.Text = tab.View.Source != null ? tab.View.Source.ToString() : "";
                    StatusText.Text = e.IsSuccess ? "Pronto — " + tab.View.DocumentTitle
                        : "Falha ao carregar (" + e.WebErrorStatus + ")";
                }
                if (e.IsSuccess && tab.View.Source != null &&
                    !tab.View.Source.ToString().StartsWith("ms-appx"))
                    AddHistory(tab.View.DocumentTitle, tab.View.Source.ToString());
                if (e.IsSuccess && ChkAdblock.IsChecked == true)
                { try { await tab.View.InvokeScriptAsync("eval", new[] { AdblockJs }); } catch { } }
            };
            tab.View.NavigationFailed += (s, e) =>
            {
                if (e.Uri != null && e.Uri.ToString() == HomeRemote)
                    tab.View.Navigate(new Uri(HomeLocal));
                else if (tab == _active) StatusText.Text = "Falha: " + e.WebErrorStatus;
            };
            _tabs.Add(tab);
            TabsPanel.Children.Add(tab.Header);
            WebHost.Children.Add(tab.View);
            Activate(tab);
            Navigate(tab, url);
            return tab;
        }

        void Activate(Tab tab)
        {
            if (_active != null && _active != tab && ChkSuspend.IsChecked == true &&
                _active.View.Source != null)
            {
                _active.SuspendedUrl = _active.View.Source.ToString();
                _active.View.Navigate(new Uri("about:blank"));
            }
            _active = tab;
            foreach (var t in _tabs)
            {
                t.View.Visibility = t == tab ? Visibility.Visible : Visibility.Collapsed;
                t.Header.Background = t == tab
                    ? new Windows.UI.Xaml.Media.SolidColorBrush(Windows.UI.Color.FromArgb(255, 16, 124, 16))
                    : new Windows.UI.Xaml.Media.SolidColorBrush(Windows.UI.Color.FromArgb(255, 16, 26, 18));
            }
            if (tab.SuspendedUrl != null)
            {
                var u = tab.SuspendedUrl; tab.SuspendedUrl = null; Navigate(tab, u);
            }
            AddressBox.Text = tab.View.Source != null ? tab.View.Source.ToString() : "";
        }

        void CloseTab(Tab tab)
        {
            if (_tabs.Count == 1) { Navigate(tab, HomeRemote); return; }
            int i = _tabs.IndexOf(tab);
            _tabs.Remove(tab);
            TabsPanel.Children.Remove(tab.Header);
            WebHost.Children.Remove(tab.View);
            Activate(_tabs[Math.Max(0, i - 1)]);
        }

        // ---------- navegacao ----------
        void Navigate(Tab tab, string input)
        {
            if (string.IsNullOrWhiteSpace(input)) return;
            input = input.Trim();
            Uri uri;
            if (input.StartsWith("ms-appx") || input.StartsWith("about:"))
                uri = new Uri(input);
            else if (input.StartsWith("http://") || input.StartsWith("https://"))
                uri = new Uri(input);
            else if (input.Contains(".") && !input.Contains(" "))
                uri = new Uri("https://" + input);
            else
                uri = new Uri("https://www.google.com/search?q=" + Uri.EscapeDataString(input));

            int ua = UaCombo.SelectedIndex;
            if (ua > 0 && (uri.Scheme == "http" || uri.Scheme == "https"))
            {
                var req = new HttpRequestMessage(HttpMethod.Get, uri);
                req.Headers.UserAgent.ParseAdd(UaPresets[ua]);
                tab.View.NavigateWithHttpRequestMessage(req);
            }
            else tab.View.Navigate(uri);
        }

        void Go() => Navigate(_active, AddressBox.Text);
        void BtnGo_Click(object s, RoutedEventArgs e) => Go();
        void AddressBox_KeyDown(object s, KeyRoutedEventArgs e)
        { if (e.Key == VirtualKey.Enter) Go(); }
        void BtnBack_Click(object s, RoutedEventArgs e)
        { if (_active.View.CanGoBack) _active.View.GoBack(); }
        void BtnFwd_Click(object s, RoutedEventArgs e)
        { if (_active.View.CanGoForward) _active.View.GoForward(); }
        void BtnReload_Click(object s, RoutedEventArgs e) => _active.View.Refresh();
        void BtnStop_Click(object s, RoutedEventArgs e) => _active.View.Stop();
        void BtnHome_Click(object s, RoutedEventArgs e) => Navigate(_active, HomeRemote);
        void BtnNewTab_Click(object s, RoutedEventArgs e) => NewTab(HomeRemote);

        async void SetZoom(double delta)
        {
            _active.Zoom = Math.Max(0.5, Math.Min(3.0, _active.Zoom + delta));
            try
            {
                await _active.View.InvokeScriptAsync("eval",
                    new[] { "document.body.style.zoom='" + _active.Zoom.ToString("0.00", System.Globalization.CultureInfo.InvariantCulture) + "'" });
            }
            catch { }
            StatusText.Text = "Zoom " + Math.Round(_active.Zoom * 100) + "%";
        }
        void BtnZoomIn_Click(object s, RoutedEventArgs e) => SetZoom(0.1);
        void BtnZoomOut_Click(object s, RoutedEventArgs e) => SetZoom(-0.1);

        void BtnFull_Click(object s, RoutedEventArgs e) => ToggleFullscreen();
        void ToggleFullscreen()
        {
            _fullscreen = !_fullscreen;
            var v = _fullscreen ? Visibility.Collapsed : Visibility.Visible;
            TabBar.Visibility = v; ToolBar.Visibility = v; StatusBar.Visibility = v;
            if (_fullscreen) SidePanel.Visibility = Visibility.Collapsed;
        }

        // ---------- DevTools ----------
        async void BtnDevTools_Click(object s, RoutedEventArgs e)
        {
            try
            {
                if (_devtoolsJs == null)
                {
                    var file = await Windows.ApplicationModel.Package.Current
                        .InstalledLocation.GetFileAsync("devtools.js");
                    _devtoolsJs = await FileIO.ReadTextAsync(file);
                }
                await _active.View.InvokeScriptAsync("eval", new[] { _devtoolsJs });
                StatusText.Text = "DevTools aberto na pagina (B/Esc fecha)";
            }
            catch (Exception ex) { StatusText.Text = "DevTools falhou: " + ex.Message; }
        }

        // ---------- favoritos / historico / ajustes ----------
        List<string> LoadList(string key) =>
            (Settings.Values[key] as string ?? "").Split(new[] { '\n' },
                StringSplitOptions.RemoveEmptyEntries).ToList();
        void SaveList(string key, List<string> items) =>
            Settings.Values[key] = string.Join("\n", items.Take(100));

        void RefreshLists()
        {
            FavList.ItemsSource = LoadList("fav").Select(x => x.Split('\t')[0]).ToList();
            HistList.ItemsSource = LoadList("hist").Select(x => x.Split('\t')[0]).ToList();
        }
        void BtnFav_Click(object s, RoutedEventArgs e)
        {
            if (_active.View.Source == null) return;
            var fav = LoadList("fav");
            string entry = _active.View.DocumentTitle + "\t" + _active.View.Source;
            if (!fav.Contains(entry)) { fav.Insert(0, entry); SaveList("fav", fav); }
            StatusText.Text = "Favoritado ⭐";
            RefreshLists();
        }
        void AddHistory(string title, string url)
        {
            var hist = LoadList("hist");
            hist.RemoveAll(x => x.EndsWith("\t" + url));
            hist.Insert(0, (string.IsNullOrEmpty(title) ? url : title) + "\t" + url);
            SaveList("hist", hist);
        }
        void OpenFromList(string key, int index)
        {
            var items = LoadList(key);
            if (index < 0 || index >= items.Count) return;
            var parts = items[index].Split('\t');
            if (parts.Length > 1) Navigate(_active, parts[1]);
            SidePanel.Visibility = Visibility.Collapsed;
        }
        void FavList_SelectionChanged(object s, SelectionChangedEventArgs e)
            => OpenFromList("fav", FavList.SelectedIndex);
        void HistList_SelectionChanged(object s, SelectionChangedEventArgs e)
            => OpenFromList("hist", HistList.SelectedIndex);
        void BtnClearHist_Click(object s, RoutedEventArgs e)
        { Settings.Values.Remove("hist"); RefreshLists(); }
        void BtnMenu_Click(object s, RoutedEventArgs e)
        {
            SidePanel.Visibility = SidePanel.Visibility == Visibility.Visible
                ? Visibility.Collapsed : Visibility.Visible;
            if (SidePanel.Visibility == Visibility.Visible) RefreshLists();
        }

        void LoadSettings()
        {
            ChkAdblock.IsChecked = Settings.Values["adblock"] as bool? ?? true;
            ChkSuspend.IsChecked = Settings.Values["suspend"] as bool? ?? false;
            UaCombo.SelectedIndex = Settings.Values["ua"] as int? ?? 0;
        }
        void Settings_Changed(object s, RoutedEventArgs e)
        {
            Settings.Values["adblock"] = ChkAdblock.IsChecked == true;
            Settings.Values["suspend"] = ChkSuspend.IsChecked == true;
            Settings.Values["ua"] = UaCombo.SelectedIndex;
        }

        // ---------- controle / teclado ----------
        void Page_KeyDown(object s, KeyRoutedEventArgs e)
        {
            bool ctrl = Window.Current.CoreWindow.GetKeyState(VirtualKey.Control)
                .HasFlag(Windows.UI.Core.CoreVirtualKeyStates.Down);
            switch (e.Key)
            {
                case VirtualKey.GamepadLeftShoulder:
                    Activate(_tabs[(_tabs.IndexOf(_active) + _tabs.Count - 1) % _tabs.Count]); break;
                case VirtualKey.GamepadRightShoulder:
                    Activate(_tabs[(_tabs.IndexOf(_active) + 1) % _tabs.Count]); break;
                case VirtualKey.GamepadX: NewTab(HomeRemote); break;
                case VirtualKey.GamepadY: AddressBox.Focus(FocusState.Programmatic); break;
                case VirtualKey.GamepadMenu: ToggleFullscreen(); break;
                case VirtualKey.GamepadB:
                    if (SidePanel.Visibility == Visibility.Visible)
                        SidePanel.Visibility = Visibility.Collapsed;
                    else if (_fullscreen) ToggleFullscreen();
                    else if (_active.View.CanGoBack) _active.View.GoBack();
                    break;
                case VirtualKey.F12: BtnDevTools_Click(s, e); break;
                case VirtualKey.F11: ToggleFullscreen(); break;
                case VirtualKey.T when ctrl: NewTab(HomeRemote); break;
                case VirtualKey.W when ctrl: CloseTab(_active); break;
                case VirtualKey.L when ctrl: AddressBox.Focus(FocusState.Programmatic); break;
                case VirtualKey.R when ctrl: _active.View.Refresh(); break;
            }
        }

        static string Truncate(string s, int n) =>
            string.IsNullOrEmpty(s) ? "Nova aba" : (s.Length <= n ? s : s.Substring(0, n) + "…");
    }
}
