import SwiftUI
import WebKit
import UniformTypeIdentifiers

@main
struct OyunApp: App {
    var body: some Scene {
        WindowGroup {
            OyunView()
                .ignoresSafeArea()
                .background(Color(red: 0.051, green: 0.059, blue: 0.071))
                .preferredColorScheme(.dark)
        }
    }
}

/// Oyun dosyaları uygulamanın içinde (Web klasörü). "oyun://app/" adresinden sunulur;
/// böylece kayıt (localStorage) kalıcı olur ve internet sadece sunucu (Supabase) için gerekir.
struct OyunView: UIViewRepresentable {
    func makeCoordinator() -> Koordinator { Koordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let ayar = WKWebViewConfiguration()
        ayar.setURLSchemeHandler(context.coordinator, forURLScheme: "oyun")
        ayar.websiteDataStore = .default()
        ayar.allowsInlineMediaPlayback = true
        ayar.mediaTypesRequiringUserActionForPlayback = []
        // Tarayıcıdaki titreşimi telefonun dokunsal geri bildirimine bağla
        let betik = """
        navigator.vibrate=function(p){try{window.webkit.messageHandlers.titresim.postMessage(Array.isArray(p)?p:[p])}catch(e){}return true};
        """
        ayar.userContentController.addUserScript(WKUserScript(source: betik, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        ayar.userContentController.add(context.coordinator, name: "titresim")

        let w = WKWebView(frame: .zero, configuration: ayar)
        w.isOpaque = false
        w.backgroundColor = UIColor(red: 0.051, green: 0.059, blue: 0.071, alpha: 1)
        w.scrollView.backgroundColor = w.backgroundColor
        w.scrollView.contentInsetAdjustmentBehavior = .never
        w.scrollView.bounces = false
        w.allowsBackForwardNavigationGestures = false
        w.navigationDelegate = context.coordinator
        w.uiDelegate = context.coordinator
        if #available(iOS 16.4, *) { w.isInspectable = false }
        w.load(URLRequest(url: URL(string: "oyun://app/index.html")!))
        return w
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Koordinator: NSObject, WKURLSchemeHandler, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        private let kok = Bundle.main.resourceURL!.appendingPathComponent("Web")

        func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
            guard let url = task.request.url else { return }
            var yol = url.path.removingPercentEncoding ?? url.path
            if yol.isEmpty || yol == "/" { yol = "/index.html" }
            let dosya = kok.appendingPathComponent(String(yol.dropFirst())).standardizedFileURL
            guard dosya.path.hasPrefix(kok.standardizedFileURL.path), let veri = try? Data(contentsOf: dosya) else {
                task.didReceive(HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!)
                task.didFinish()
                return
            }
            let tur = UTType(filenameExtension: dosya.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
            let cevap = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
                                        headerFields: ["Content-Type": tur, "Content-Length": "\(veri.count)", "Cache-Control": "no-cache"])!
            task.didReceive(cevap)
            task.didReceive(veri)
            task.didFinish()
        }

        func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

        // Oyun dışı bağlantılar Safari'de açılır
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            if let u = action.request.url, let s = u.scheme, s != "oyun", action.navigationType == .linkActivated || action.targetFrame == nil {
                UIApplication.shared.open(u)
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let u = navigationAction.request.url { UIApplication.shared.open(u) }
            return nil
        }

        // Oyun içi onay pencereleri
        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler() })
            ustEkran()?.present(a, animated: true) ?? completionHandler()
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Vazgeç", style: .cancel) { _ in completionHandler(false) })
            a.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler(true) })
            if let e = ustEkran() { e.present(a, animated: true) } else { completionHandler(false) }
        }

        // İçerik süreci kapanırsa (bellek) oyunu yeniden yükle
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

        func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
            guard m.name == "titresim" else { return }
            let l = (m.body as? [NSNumber])?.map { $0.doubleValue } ?? []
            let ms = l.enumerated().filter { $0.offset % 2 == 0 }.map { $0.element }.reduce(0, +)
            guard ms > 0 else { return }
            let g = UIImpactFeedbackGenerator(style: ms >= 90 ? .heavy : ms >= 40 ? .medium : .light)
            g.impactOccurred()
        }

        private func ustEkran() -> UIViewController? {
            let s = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
            var v = s?.windows.first(where: { $0.isKeyWindow })?.rootViewController
            while let p = v?.presentedViewController { v = p }
            return v
        }
    }
}
