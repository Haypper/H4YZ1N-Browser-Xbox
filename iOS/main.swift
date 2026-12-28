import SwiftUI
import WebKit
import UIKit
import GameController
import AVFoundation

// H4YZ1N Better Cloud iOS — abre xbox.com/pt-BR/play/ ja com o script injetado
// Script embutido: H4YZ1N-Better-Cloud v9.8.1-domain (arquivo do Felipe)

let kGreen = Color(red: 0.32, green: 0.69, blue: 0.26)

final class BetterModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    let webView: WKWebView
    @Published var loading = true
    @Published var controllerName: String? = nil
    var bootPlayer: AVAudioPlayer?
    var clickPlayer: AVAudioPlayer?
    @Published var uaMode: String = UserDefaults.standard.string(forKey: "h4_ua") ?? "tv"

    override init() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        // Ponte nativa de controle Bluetooth (GCController -> navigator.getGamepads)
        let padJS = """
        (function(){ if(window.__H4_PAD_BRIDGE__) return; window.__H4_PAD_BRIDGE__=true;
          window.__H4_NATIVE_PAD=null;
          var orig=navigator.getGamepads?navigator.getGamepads.bind(navigator):function(){return[];};
          navigator.getGamepads=function(){
            var real=[]; try{real=orig()||[];}catch(e){}
            for(var i=0;i<real.length;i++){ if(real[i]&&real[i].connected) return real; }
            if(window.__H4_NATIVE_PAD) return [window.__H4_NATIVE_PAD,null,null,null];
            return real;
          };
        })();
        """
        config.userContentController.addUserScript(WKUserScript(source: padJS, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        // Sons: clique em qualquer botao/aba do painel toca click.wav
        let clickJS = "document.addEventListener('click',function(e){try{var t=e.target;if(t.closest('button,.bx-tab,[role=button],a,input,select')){window.webkit.messageHandlers.h4sound.postMessage('click');}}catch(_){}},true);"
        config.userContentController.addUserScript(WKUserScript(source: clickJS, injectionTime: .atDocumentEnd, forMainFrameOnly: false))
        // Injeta o Better Cloud no inicio de toda pagina do xbox.com
        if let url = Bundle.main.url(forResource: "better", withExtension: "js"),
           var js = try? String(contentsOf: url, encoding: .utf8) {
            if let iurl = Bundle.main.url(forResource: "identity", withExtension: "js"),
               let ijs = try? String(contentsOf: iurl, encoding: .utf8) {
                js = "if (/Tizen|SMART-TV/i.test(navigator.userAgent)) {\n" + ijs + "\n}\n" + js
            }
            let wrapped = """
            (function(){ try {
              var ua = navigator.userAgent || '';
              var tv = /Tizen|SMART-TV/i.test(ua);
              var def = function(k,v){ try{ Object.defineProperty(navigator,k,{get:function(){return v;},configurable:true}); }catch(e){} };
              def('platform', tv ? 'Linux armv7l' : 'Win32');
              def('vendor', tv ? 'Samsung' : 'Google Inc.');
              def('maxTouchPoints', 0);
              try{ Object.defineProperty(navigator,'userAgentData',{get:function(){return {brands:[{brand: tv?'Samsung':'Microsoft Edge',version:'130'}],mobile:false,platform: tv?'Tizen':'Windows'};},configurable:true}); }catch(e){}
              if (!/(^|\\.)xbox\\.com$/.test(location.hostname)) return;
              if (window.__H4_BETTER_INJECTED__) return;
              window.__H4_BETTER_INJECTED__ = true;
            } catch(e){} })();
            """ + js
            let script = WKUserScript(source: wrapped, injectionTime: .atDocumentStart, forMainFrameOnly: true)
            config.userContentController.addUserScript(script)
        }

        webView = WKWebView(frame: .zero, configuration: config)
        super.init()
        config.userContentController.add(self, name: "h4sound")
        playBoot()
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.scrollView.backgroundColor = .black
        webView.allowsBackForwardNavigationGestures = false
        // UA desktop pra o site liberar a experiencia completa
        applyUA(reload: false)

        NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] note in
            if let c = note.object as? GCController { self?.controllerName = c.vendorName ?? "Controle" }
        }
        NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            self?.controllerName = GCController.controllers().first?.vendorName
        }
        controllerName = GCController.controllers().first?.vendorName
        Timer.scheduledTimer(withTimeInterval: 1.0/30.0, repeats: true) { [weak self] _ in self?.pushPad() }
        loadPlay()
    }

    static let uaXbox = "Mozilla/5.0 (Windows NT 10.0; Win64; x64; Xbox; Xbox One) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/150.0.0.0 Safari/537.36 Edge/44.18363.8131"
    static let uaIPhone = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
    static let uaTV = "Mozilla/5.0 (SMART-TV; LINUX; Tizen 10.0) AppleWebKit/537.36 (KHTML, like Gecko) 130.0.6723.116/10.0 TV Safari/537.36"
    func applyUA(reload: Bool = true) {
        webView.customUserAgent = uaMode == "tv" ? Self.uaTV : (uaMode == "iphone" ? Self.uaIPhone : Self.uaXbox)
        UserDefaults.standard.set(uaMode, forKey: "h4_ua")
        if reload { loadPlay() }
    }
    func pushPad() {
        guard let c = GCController.controllers().first, let g = c.extendedGamepad else {
            webView.evaluateJavaScript("window.__H4_NATIVE_PAD=null;", completionHandler: nil); return
        }
        func b(_ v: Float) -> String { "{pressed:\(v > 0.35),touched:\(v > 0.1),value:\(v)}" }
        let btns: [Float] = [g.buttonA.value,g.buttonB.value,g.buttonX.value,g.buttonY.value,
                    g.leftShoulder.value,g.rightShoulder.value,g.leftTrigger.value,g.rightTrigger.value,
                    g.buttonOptions?.value ?? 0,g.buttonMenu.value,
                    g.leftThumbstickButton?.value ?? 0,g.rightThumbstickButton?.value ?? 0,
                    g.dpad.up.value,g.dpad.down.value,g.dpad.left.value,g.dpad.right.value,
                    g.buttonHome?.value ?? 0]
        let btnStr: String = btns.map { b($0) }.joined(separator: ",")
        let js: String = "window.__H4_NATIVE_PAD={id:'Xbox Wireless Controller (H4YZ1N)',index:0,connected:true,mapping:'standard',timestamp:performance.now(),axes:[\(g.leftThumbstick.xAxis.value),\(-g.leftThumbstick.yAxis.value),\(g.rightThumbstick.xAxis.value),\(-g.rightThumbstick.yAxis.value)],buttons:[\(btnStr)]};"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }
    func playBoot() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        if let u = Bundle.main.url(forResource: "boot", withExtension: "wav") {
            bootPlayer = try? AVAudioPlayer(contentsOf: u); bootPlayer?.play()
        }
        if let u = Bundle.main.url(forResource: "click", withExtension: "wav") {
            clickPlayer = try? AVAudioPlayer(contentsOf: u); clickPlayer?.prepareToPlay()
        }
    }
    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        if message.name == "h4sound" { clickPlayer?.currentTime = 0; clickPlayer?.play() }
    }
    func loadPlay() {
        loading = true
        webView.load(URLRequest(url: URL(string: "https://xbox.com/pt-BR/play/")!))
    }
    func loadConsoles() {
        loading = true
        webView.load(URLRequest(url: URL(string: "https://xbox.com/pt-BR/play/consoles")!))
    }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { loading = false }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { loading = false }
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
}

struct WebViewRepresentable: UIViewRepresentable {
    let model: BetterModel
    func makeUIView(context: Context) -> WKWebView { model.webView }
    func updateUIView(_ uiView: WKWebView, context: Context) { }
}

struct ContentView: View {
    @StateObject var model = BetterModel()
    @State private var showBar = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            WebViewRepresentable(model: model).ignoresSafeArea()
            if model.loading {
                VStack(spacing: 14) {
                    Text("H4YZ1N").font(.system(size: 44, weight: .black)).foregroundColor(kGreen)
                    Text("Better Cloud").font(.system(size: 22, weight: .bold)).foregroundColor(.white)
                    ProgressView().tint(kGreen)
                    Text(model.controllerName.map { "Controle: \($0) ✓" } ?? "Conecta o controle antes de abrir o jogo")
                        .font(.caption).foregroundColor(.gray)
                }
                .padding(28).background(Color.black.opacity(0.85)).cornerRadius(20)
            }
            VStack {
                HStack(spacing: 8) {
                    if showBar {
                        Button("Play") { model.loadPlay() }
                        Button("Consoles") { model.loadConsoles() }
                        Button("Recarregar") { model.webView.reload() }
                        Button(model.uaMode == "tv" ? "UA: TV Samsung" : (model.uaMode == "iphone" ? "UA: iPhone 14" : "UA: Xbox")) {
                            model.uaMode = model.uaMode == "tv" ? "xbox" : (model.uaMode == "xbox" ? "iphone" : "tv")
                            model.applyUA()
                        }
                        if let c = model.controllerName {
                            Text("🎮 \(c)").font(.caption2)
                        }
                    }
                    Button(showBar ? "Ocultar" : "H4") { showBar.toggle() }
                }
                .font(.caption.bold()).foregroundColor(kGreen)
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Color.black.opacity(0.65)).cornerRadius(14)
                Spacer()
            }.padding(.top, 6)
        }
        .preferredColorScheme(.dark)
        .statusBar(hidden: true)
    }
}

@main
struct H4BetterApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}
