// Watermelon Jellyfish: the studio in its own window.
// It opens dist/studio.html from the project, so every `python3 build.py` shows up on Reload.
// If the project folder is gone, it opens the copy packed in the app.
import AppKit
import WebKit

@MainActor final class App: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate {
  var window: NSWindow!, web: WKWebView!
  let connect = Connect()
  let live = URL(fileURLWithPath: NSHomeDirectory() + "/Projects/watermelon jellyfish/content-studio/dist/studio.html")
  var page: URL { FileManager.default.isReadableFile(atPath: live.path) ? live : Bundle.main.url(forResource: "studio", withExtension: "html")! }

  func applicationDidFinishLaunching(_ n: Notification) {
    let dark = NSColor(red: 12/255, green: 3/255, blue: 6/255, alpha: 1)
    let conf = WKWebViewConfiguration()
    conf.userContentController.addScriptMessageHandler(connect, contentWorld: .page, name: "wj")
    web = WKWebView(frame: .zero, configuration: conf)
    web.navigationDelegate = self; web.uiDelegate = self
    web.underPageBackgroundColor = dark
    window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1440, height: 900), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    window.title = "Watermelon Jellyfish"
    window.titlebarAppearsTransparent = true
    window.appearance = NSAppearance(named: .darkAqua)
    window.backgroundColor = dark
    window.minSize = NSSize(width: 420, height: 600)
    window.collectionBehavior = .fullScreenPrimary
    window.isReleasedWhenClosed = false
    window.contentView = web
    window.center(); window.setFrameAutosaveName("studio")
    window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true)
    reload(nil)
  }
  @objc func reload(_ s: Any?) { web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent()) }
  func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }

  // Links such as the Drive folder open in the normal browser, never in this window.
  func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? { external(a.request.url); return nil }
  func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    if a.targetFrame?.isMainFrame == true, a.request.url?.isFileURL == false { external(a.request.url); decisionHandler(.cancel) } else { decisionHandler(.allow) }
  }
  func external(_ u: URL?) { if let u, u.scheme == "https" { NSWorkspace.shared.open(u) } }
  func webViewWebContentProcessDidTerminate(_ w: WKWebView) { reload(nil) }

  // Test only: `--snapshot file.png` saves what the window shows, then quits.
  func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
    guard let i = CommandLine.arguments.firstIndex(of: "--snapshot"), CommandLine.arguments.count > i + 1 else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
      w.takeSnapshot(with: nil) { img, _ in
        if let t = img?.tiffRepresentation, let r = NSBitmapImageRep(data: t) { try? r.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: CommandLine.arguments[i + 1])) }
        NSApp.terminate(nil)
      }
    }
  }
}

func menu(_ title: String, _ items: [(String, Selector, String)]) -> NSMenuItem {
  let top = NSMenuItem(), m = NSMenu(title: title)
  for (t, s, k) in items { m.addItem(withTitle: t, action: s, keyEquivalent: k) }
  top.submenu = m; return top
}
let app = NSApplication.shared, delegate = MainActor.assumeIsolated { App() }, bar = NSMenu()
bar.addItem(menu("Watermelon Jellyfish", [("About Watermelon Jellyfish", #selector(NSApplication.orderFrontStandardAboutPanel(_:)), ""), ("Hide Watermelon Jellyfish", #selector(NSApplication.hide(_:)), "h"), ("Quit Watermelon Jellyfish", #selector(NSApplication.terminate(_:)), "q")]))
bar.addItem(menu("Edit", [("Cut", #selector(NSText.cut(_:)), "x"), ("Copy", #selector(NSText.copy(_:)), "c"), ("Paste", #selector(NSText.paste(_:)), "v"), ("Select All", #selector(NSText.selectAll(_:)), "a")]))
bar.addItem(menu("View", [("Reload", #selector(App.reload(_:)), "r"), ("Enter Full Screen", #selector(NSWindow.toggleFullScreen(_:)), "f")]))
bar.addItem(menu("Window", [("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"), ("Close", #selector(NSWindow.performClose(_:)), "w")]))
bar.items[2].submenu!.items[1].keyEquivalentModifierMask = [.command, .control]
app.mainMenu = bar; app.delegate = delegate; app.setActivationPolicy(.regular); app.run()
