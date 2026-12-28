import SwiftUI
import WebKit
import UIKit

// H4Browser iOS — navegador gamer do H4YZ1N (@XzFelipeZs)
// Motor: WebKit do iOS (WKWebView). Sem Chromium; RAM/JIT limitados pelo iOS.

let kGreen = Color(red: 0.32, green: 0.69, blue: 0.26)
let kDark = Color(red: 0.02, green: 0.03, blue: 0.05)
let kPanel = Color(red: 0.05, green: 0.09, blue: 0.07)

struct Bookmark: Codable, Identifiable {
    var id = UUID()
    var title: String
    var url: String
}

enum UAPreset: String, CaseIterable, Identifiable {
    case iphone = "iPhone Safari (padrão)"
    case xbox = "Xbox One S"
    case tv = "Smart TV Samsung Tizen 10.0"
    case desktop = "Desktop Chrome"
    var id: String { rawValue }
    var value: String? {
        switch self {
        case .iphone: return nil
        case .xbox: return "Mozilla/5.0 (Windows NT 10.0; Win64; x64; Xbox; Xbox One) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36 Edge/44.18363.8131"
        case .tv: return "Mozilla/5.0 (SMART-TV; LINUX; Tizen 10.0) AppleWebKit/537.36 (KHTML, like Gecko) 130.0.6723.116/10.0 TV Safari/537.36"
        case .desktop: return "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36"
        }
    }
}

final class Tab: NSObject, ObservableObject, Identifiable, WKNavigationDelegate, WKUIDelegate {
    let id = UUID()
    let webView: WKWebView
    @Published var title: String = "Nova aba"
    @Published var urlString: String = ""
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var progress: Double = 0
    var suspendedURL: URL? = nil
    var onNewWindow: ((URLRequest) -> Void)? = nil
    var onNavigate: ((String, String) -> Void)? = nil
    private var observations: [NSKeyValueObservation] = []

    init(blockList: WKContentRuleList?) {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        if let list = blockList {
            config.userContentController.add(list)
        }
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.scrollView.backgroundColor = .black
        observations = [
            webView.observe(\.title, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.title = wv.title ?? "Sem título" }
            },
            webView.observe(\.url, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.urlString = wv.url?.absoluteString ?? "" }
            },
            webView.observe(\.canGoBack, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.canGoBack = wv.canGoBack }
            },
            webView.observe(\.canGoForward, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.canGoForward = wv.canGoForward }
            },
            webView.observe(\.isLoading, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.isLoading = wv.isLoading }
            },
            webView.observe(\.estimatedProgress, options: [.new]) { [weak self] wv, _ in
                DispatchQueue.main.async { self?.progress = wv.estimatedProgress }
            }
        ]
    }

    func loadHome() {
        if let url = Bundle.main.url(forResource: "home", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
    }

    func load(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        let lower = t.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            if let u = URL(string: t) { webView.load(URLRequest(url: u)) }
        } else if t.contains(".") && !t.contains(" ") {
            if let u = URL(string: "https://" + t) { webView.load(URLRequest(url: u)) }
        } else {
            let q = t.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? t
            if let u = URL(string: "https://www.google.com/search?q=" + q) {
                webView.load(URLRequest(url: u))
            }
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let u = webView.url, u.scheme == "http" || u.scheme == "https" {
            onNavigate?(webView.title ?? u.absoluteString, u.absoluteString)
        }
    }

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            onNewWindow?(navigationAction.request)
        }
        return nil
    }
}

final class BrowserModel: ObservableObject {
    @Published var tabs: [Tab] = []
    @Published var activeIndex: Int = 0
    @Published var favorites: [Bookmark] = []
    @Published var history: [Bookmark] = []
    @Published var uaPreset: UAPreset = .iphone
    @Published var blockTrackers: Bool = true
    @Published var suspendInactive: Bool = false
    @Published var zoom: Double = 1.0
    private var blockList: WKContentRuleList? = nil

    var active: Tab { tabs[min(activeIndex, max(tabs.count - 1, 0))] }

    init() {
        loadSaved()
        compileBlockList { [weak self] in
            self?.newTab(home: true)
        }
    }

    // MARK: Bloqueio leve de rastreadores (WKContentRuleList)
    private func compileBlockList(done: @escaping () -> Void) {
        let domains = ["doubleclick.net", "googletagmanager.com", "google-analytics.com",
                       "connect.facebook.net", "hotjar.com", "fullstory.com",
                       "scorecardresearch.com", "quantserve.com", "adservice.google.com"]
        let rules = domains.map {
            "{\"trigger\":{\"url-filter\":\".*\($0.replacingOccurrences(of: ".", with: "\\\\.")).*\"},\"action\":{\"type\":\"block\"}}"
        }.joined(separator: ",")
        WKContentRuleListStore.default().compileContentRuleList(
            forIdentifier: "H4BlockTrackers", encodedContentRuleList: "[\(rules)]"
        ) { [weak self] list, _ in
            DispatchQueue.main.async {
                self?.blockList = list
                done()
            }
        }
    }

    func newTab(home: Bool = false, request: URLRequest? = nil) {
        let tab = Tab(blockList: blockTrackers ? blockList : nil)
        tab.webView.customUserAgent = uaPreset.value
        tab.webView.pageZoom = CGFloat(zoom)
        tab.onNewWindow = { [weak self] req in self?.newTab(request: req) }
        tab.onNavigate = { [weak self] title, url in self?.addHistory(title: title, url: url) }
        tabs.append(tab)
        activate(tabs.count - 1)
        if let req = request {
            tab.webView.load(req)
        } else if home {
            tab.loadHome()
        }
    }

    func closeTab(at index: Int) {
        guard tabs.count > 1, tabs.indices.contains(index) else { return }
        tabs[index].webView.stopLoading()
        tabs.remove(at: index)
        if activeIndex >= tabs.count { activeIndex = tabs.count - 1 }
        activate(activeIndex)
    }

    func activate(_ index: Int) {
        guard tabs.indices.contains(index) else { return }
        if suspendInactive {
            for (i, t) in tabs.enumerated() where i != index && t.suspendedURL == nil {
                if let u = t.webView.url, u.scheme == "http" || u.scheme == "https" {
                    t.suspendedURL = u
                    t.webView.load(URLRequest(url: URL(string: "about:blank")!))
                }
            }
        }
        activeIndex = index
        let tab = tabs[index]
        if let u = tab.suspendedURL {
            tab.suspendedURL = nil
            tab.webView.load(URLRequest(url: u))
        }
    }

    func applyUA() {
        for t in tabs { t.webView.customUserAgent = uaPreset.value }
        active.webView.reload()
    }

    func applyZoom() {
        for t in tabs { t.webView.pageZoom = CGFloat(zoom) }
    }

    func toggleBlockers() {
        for t in tabs {
            let ucc = t.webView.configuration.userContentController
            if blockTrackers, let list = blockList {
                ucc.add(list)
            } else if let list = blockList {
                ucc.remove(list)
            }
        }
        active.webView.reload()
    }

    func openDevTools() {
        guard let url = Bundle.main.url(forResource: "devtools", withExtension: "js"),
              let js = try? String(contentsOf: url, encoding: .utf8) else { return }
        active.webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func clearSiteData() {
        let types = WKWebsiteDataStore.allWebsiteDataTypes()
        WKWebsiteDataStore.default().removeData(ofTypes: types,
                                               modifiedSince: Date(timeIntervalSince1970: 0)) { }
    }

    // MARK: Favoritos / histórico
    func addFavorite() {
        let url = active.urlString
        guard url.hasPrefix("http"), !favorites.contains(where: { $0.url == url }) else { return }
        favorites.insert(Bookmark(title: active.title, url: url), at: 0)
        save()
    }

    private func addHistory(title: String, url: String) {
        if history.first?.url == url { return }
        history.insert(Bookmark(title: title, url: url), at: 0)
        if history.count > 200 { history = Array(history.prefix(200)) }
        save()
    }

    private func save() {
        let enc = JSONEncoder()
        if let d = try? enc.encode(favorites) { UserDefaults.standard.set(d, forKey: "h4_favorites") }
        if let d = try? enc.encode(history) { UserDefaults.standard.set(d, forKey: "h4_history") }
    }

    private func loadSaved() {
        let dec = JSONDecoder()
        if let d = UserDefaults.standard.data(forKey: "h4_favorites"),
           let v = try? dec.decode([Bookmark].self, from: d) { favorites = v }
        if let d = UserDefaults.standard.data(forKey: "h4_history"),
           let v = try? dec.decode([Bookmark].self, from: d) { history = v }
    }
}

struct WebViewRepresentable: UIViewRepresentable {
    let tab: Tab
    func makeUIView(context: Context) -> WKWebView { tab.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) { }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) { }
}

struct ContentView: View {
    @StateObject var model = BrowserModel()
    @State private var address: String = ""
    @State private var editingAddress = false
    @State private var fullscreen = false
    @State private var showTabs = false
    @State private var showLibrary = false
    @State private var showSettings = false
    @State private var showShare = false
    @FocusState private var addressFocused: Bool

    var body: some View {
        ZStack {
            kDark.ignoresSafeArea()
            VStack(spacing: 0) {
                if !fullscreen { topBar }
                ZStack {
                    ForEach(Array(model.tabs.enumerated()), id: \.element.id) { i, tab in
                        WebViewRepresentable(tab: tab)
                            .opacity(i == model.activeIndex ? 1 : 0)
                            .allowsHitTesting(i == model.activeIndex)
                    }
                    if model.tabs.isEmpty {
                        VStack(spacing: 12) {
                            Text("H4").font(.system(size: 54, weight: .black)).foregroundColor(kGreen)
                            Text("Abrindo o H4Browser...").foregroundColor(.gray)
                        }
                    }
                }
                if !fullscreen { bottomBar }
            }
            if fullscreen {
                VStack {
                    HStack {
                        Spacer()
                        Button { fullscreen = false } label: {
                            Image(systemName: "arrow.down.right.and.arrow.up.left")
                                .padding(10).background(Color.black.opacity(0.55))
                                .foregroundColor(kGreen).clipShape(Circle())
                        }
                    }
                    Spacer()
                }.padding(.top, 8).padding(.trailing, 12)
            }
        }
        .preferredColorScheme(.dark)
        .onReceive(model.objectWillChange) { _ in syncAddress() }
        .sheet(isPresented: $showTabs) { tabsSheet }
        .sheet(isPresented: $showLibrary) { librarySheet }
        .sheet(isPresented: $showSettings) { settingsSheet }
        .sheet(isPresented: $showShare) {
            if let u = URL(string: model.active.urlString) {
                ShareSheet(items: [u])
            }
        }
    }

    private func syncAddress() {
        if !editingAddress && !model.tabs.isEmpty {
            address = model.active.urlString
        }
    }

    private var topBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text("H4").font(.system(size: 20, weight: .black)).foregroundColor(kGreen)
                Button { model.active.webView.goBack() } label: {
                    Image(systemName: "chevron.left")
                }.disabled(model.tabs.isEmpty || !model.active.canGoBack)
                Button { model.active.webView.goForward() } label: {
                    Image(systemName: "chevron.right")
                }.disabled(model.tabs.isEmpty || !model.active.canGoForward)
                Button {
                    if model.active.isLoading { model.active.webView.stopLoading() }
                    else { model.active.webView.reload() }
                } label: {
                    Image(systemName: model.tabs.isEmpty || !model.active.isLoading ? "arrow.clockwise" : "xmark")
                }
                TextField("Buscar ou digitar endereço...", text: $address)
                    .textFieldStyle(.plain)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .focused($addressFocused)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(Color.white.opacity(0.08))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(kGreen.opacity(0.5), lineWidth: 1))
                    .cornerRadius(12)
                    .onSubmit {
                        editingAddress = false
                        model.active.load(address)
                    }
                    .onChange(of: addressFocused) { focused in
                        editingAddress = focused
                        if focused { address = model.active.urlString }
                    }
                Button { model.active.loadHome() } label: {
                    Image(systemName: "house.fill")
                }
            }
            .foregroundColor(kGreen)
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(kPanel)
            if !model.tabs.isEmpty && model.active.isLoading {
                ProgressView(value: model.active.progress)
                    .progressViewStyle(.linear)
                    .tint(kGreen)
            }
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 4) {
            barButton("square.on.square", "\(model.tabs.count)") { showTabs = true }
            barButton("plus", "Aba") { model.newTab(home: true) }
            barButton("star", "Favoritos") { showLibrary = true }
            barButton("hammer.fill", "DevTools") { model.openDevTools() }
            barButton("square.and.arrow.up", "Compartilhar") { showShare = true }
            barButton("arrow.up.left.and.arrow.down.right", "Tela cheia") { fullscreen = true }
            barButton("gearshape.fill", "Ajustes") { showSettings = true }
        }
        .padding(.horizontal, 6).padding(.vertical, 6)
        .background(kPanel)
    }

    private func barButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: icon).font(.system(size: 17, weight: .semibold))
                Text(label).font(.system(size: 9))
            }
            .foregroundColor(kGreen)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
    }

    private var tabsSheet: some View {
        NavigationView {
            List {
                ForEach(Array(model.tabs.enumerated()), id: \.element.id) { i, tab in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(tab.title).lineLimit(1)
                                .foregroundColor(i == model.activeIndex ? kGreen : .primary)
                            Text(tab.urlString).font(.caption).foregroundColor(.gray).lineLimit(1)
                        }
                        Spacer()
                        if model.tabs.count > 1 {
                            Button { model.closeTab(at: i) } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.gray)
                            }
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        model.activate(i)
                        showTabs = false
                    }
                }
            }
            .navigationTitle("Abas (\(model.tabs.count))")
            .toolbar {
                Button("Nova aba") { model.newTab(home: true); showTabs = false }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var librarySheet: some View {
        NavigationView {
            List {
                Section("Favoritos") {
                    Button {
                        model.addFavorite()
                    } label: {
                        Label("Adicionar página atual", systemImage: "star.fill")
                    }
                    ForEach(model.favorites) { fav in
                        Button(fav.title) {
                            model.active.load(fav.url)
                            showLibrary = false
                        }
                    }
                    .onDelete { idx in
                        model.favorites.remove(atOffsets: idx)
                    }
                }
                Section("Histórico") {
                    ForEach(model.history.prefix(60)) { item in
                        Button(item.title) {
                            model.active.load(item.url)
                            showLibrary = false
                        }
                    }
                    if !model.history.isEmpty {
                        Button("Limpar histórico", role: .destructive) {
                            model.history = []
                        }
                    }
                }
            }
            .navigationTitle("Favoritos e histórico")
        }
        .preferredColorScheme(.dark)
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section("User agent (funciona de verdade no iOS)") {
                    Picker("Aparelho", selection: $model.uaPreset) {
                        ForEach(UAPreset.allCases) { p in
                            Text(p.rawValue).tag(p)
                        }
                    }
                    .onChange(of: model.uaPreset) { _ in model.applyUA() }
                }
                Section("Performance") {
                    Toggle("Bloquear rastreadores", isOn: $model.blockTrackers)
                        .onChange(of: model.blockTrackers) { _ in model.toggleBlockers() }
                    Toggle("Suspender abas inativas", isOn: $model.suspendInactive)
                    VStack(alignment: .leading) {
                        Text("Zoom da página: \(Int(model.zoom * 100))%")
                        Slider(value: $model.zoom, in: 0.5...2.0, step: 0.1)
                            .onChange(of: model.zoom) { _ in model.applyZoom() }
                    }
                }
                Section("Página atual") {
                    Button("Copiar link") {
                        UIPasteboard.general.string = model.active.urlString
                    }
                    Button("Abrir H4 DevTools") {
                        showSettings = false
                        model.openDevTools()
                    }
                    Button("Limpar dados dos sites", role: .destructive) {
                        model.clearSiteData()
                    }
                }
                Section("Sobre") {
                    Text("H4Browser iOS v1.0.0 — por H4YZ1N · @XzFelipeZs")
                    Text("Motor WebKit do iOS. RAM e JIT limitados pelo iOS; WebAssembly depende do WebKit — a tela inicial mostra o suporte real.")
                        .font(.caption).foregroundColor(.gray)
                }
            }
            .navigationTitle("Ajustes")
        }
        .preferredColorScheme(.dark)
    }
}

@main
struct H4BrowserApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
