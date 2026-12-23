import AppKit
import WebKit

class Probe: NSObject, WKNavigationDelegate {
    let script: String
    let noJs: Bool
    init(script: String, noJs: Bool) {
        self.script = script
        self.noJs = noJs
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences, decisionHandler: @escaping (WKNavigationActionPolicy, WKWebpagePreferences) -> Void) {
        preferences.allowsContentJavaScript = !noJs
        decisionHandler(.allow, preferences)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            webView.callAsyncJavaScript(self.script, arguments: ["noJs": self.noJs], in: nil, in: .page) { result in
                switch result {
                case .success(let value):
                    print(value ?? "")
                    exit(0)
                case .failure(let error):
                    fputs("Browser check failed at \(webView.url?.path ?? "")\n\(error as NSError)\n", stderr)
                    exit(2)
                }
            }
        }
    }
}

let parent = DispatchSource.makeProcessSource(identifier: getppid(), eventMask: .exit, queue: .global())
parent.setEventHandler { exit(4) }
parent.activate()
let args = CommandLine.arguments
let script = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
let probe = Probe(script: script, noJs: args.last == "nojs")
let app = NSApplication.shared
let settings = WKWebViewConfiguration()
settings.mediaTypesRequiringUserActionForPlayback = []
let webView = WKWebView(frame: NSRect(x: 0, y: 0, width: CGFloat(Double(args[2])!), height: 900), configuration: settings)
let host = NSWindow(contentRect: webView.frame, styleMask: .borderless, backing: .buffered, defer: false)
host.contentView = webView
webView.navigationDelegate = probe
webView.load(URLRequest(url: URL(string: args[1])!))
DispatchQueue.main.asyncAfter(deadline: .now() + 9.0) { fputs("TIMEOUT\n", stderr); exit(3) }
app.run()
