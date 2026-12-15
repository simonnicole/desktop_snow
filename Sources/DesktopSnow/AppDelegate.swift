import AppKit
import ServiceManagement
import WebKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, WKNavigationDelegate {

    private var window: NSWindow!
    private var webView: WKWebView!
    private var statusItem: NSStatusItem!
    private var dockTimer: Timer?
    private var pageReady = false
    private var lastDock: DockGeometry?
    private let defaults = UserDefaults.standard

    private enum Key {
        static let rate = "snowfall"
        static let depth = "plowDepth"
        static let speed = "pileSpeed"
        static let paused = "paused"
        static let pile = "pileOnDock"          // false: snow falls past the Dock without settling
        static let edgeAdjust = "edgeAdjust"     // extra points added to each end of the pile
        static let heightAdjust = "heightAdjust" // points the pile is raised above the Dock top
    }

    private var rate: String { defaults.string(forKey: Key.rate) ?? "medium" }
    private var depth: Double { defaults.double(forKey: Key.depth) }
    private var speed: Double { defaults.double(forKey: Key.speed) }
    private var paused: Bool { defaults.bool(forKey: Key.paused) }
    private var pile: Bool { defaults.bool(forKey: Key.pile) }

    // The screen with the menu bar, which is where the Dock normally lives.
    private var targetScreen: NSScreen { NSScreen.screens.first ?? NSScreen.main! }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        defaults.register(defaults: [Key.rate: "medium", Key.depth: 14.0, Key.pile: true,
                                     Key.speed: 1.0, Key.paused: false,
                                     Key.edgeAdjust: 0.0, Key.heightAdjust: 0.0])
        if speed > 4 { defaults.set(4.0, forKey: Key.speed) }   // the 10× option was removed
        if ![8.0, 14.0, 22.0].contains(depth) { defaults.set(14.0, forKey: Key.depth) }   // depths from older versions
        buildWindow()
        buildStatusItem()
        dockTimer = Timer.scheduledTimer(timeInterval: 2.0, target: self,
                                         selector: #selector(refreshDock),
                                         userInfo: nil, repeats: true)
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    /// A borderless, see-through window just above the Dock that never takes clicks.
    /// Like the Dock, the snow stays in front of app windows.
    private func buildWindow() {
        let frame = targetScreen.frame
        window = NSWindow(contentRect: frame, styleMask: [.borderless],
                          backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]

        let config = WKWebViewConfiguration()
        config.suppressesIncrementalRendering = true
        webView = WKWebView(frame: NSRect(origin: .zero, size: frame.size), configuration: config)
        webView.setValue(false, forKey: "drawsBackground")   // transparent page background
        webView.autoresizingMask = [.width, .height]
        webView.navigationDelegate = self
        window.contentView = webView
        window.setFrame(frame, display: true)
        webView.loadHTMLString(SnowPage.html, baseURL: nil)
        window.alphaValue = paused ? 0 : 1
        window.orderFrontRegardless()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pageReady = true
        lastDock = nil
        pushSettings()
        refreshDock()
    }

    /// Opening the app again (for example double-clicking it in Finder) shows the menu
    /// right where the pointer is, in case the menu bar icon is hidden behind the notch.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menuNeedsUpdate(menu)
        NSApp.activate(ignoringOtherApps: true)
        menu.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
        return false
    }

    // MARK: Keeping up with the Dock

    @objc private func screensChanged() {
        window.setFrame(targetScreen.frame, display: true)
        lastDock = nil
        refreshDock()
    }

    @objc private func refreshDock() {
        guard pageReady else { return }
        let frame = targetScreen.frame
        if window.frame != frame {
            window.setFrame(frame, display: true)
            lastDock = nil
        }
        var dock = DockLocator.locate(on: targetScreen)
        let edge = CGFloat(defaults.double(forKey: Key.edgeAdjust))
        dock.minX -= edge
        dock.maxX += edge
        dock.surfaceY += CGFloat(defaults.double(forKey: Key.heightAdjust))
        guard dock != lastDock else { return }
        lastDock = dock
        run("setDock({minX:\(Double(dock.minX)),maxX:\(Double(dock.maxX)),surfaceY:\(Double(dock.surfaceY))})")
    }

    private func pushSettings() {
        run("setSettings({rate:'\(rate)',thr:\(depth),speed:\(speed),paused:\(paused),pile:\(pile)})")
    }

    private func run(_ script: String) {
        guard pageReady else { return }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    // MARK: Menu bar

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let image = NSImage(systemSymbolName: "snowflake", accessibilityDescription: "Desktop Snow") {
            image.isTemplate = true
            statusItem.button?.image = image
        } else {
            statusItem.button?.title = "❄︎"
        }
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(header("Snowfall"))
        for (label, value) in [("Off", "off"), ("Light", "light"), ("Medium", "medium"), ("Heavy", "heavy")] {
            menu.addItem(choice(label, #selector(setRate(_:)), value, rate == value))
        }

        menu.addItem(.separator())
        let settle = item("Snow Piles Up on Dock", #selector(togglePile))
        settle.state = pile ? .on : .off
        menu.addItem(settle)
        menu.addItem(header("Plow comes when snow is"))
        for (label, value) in [("Shallow", 8.0), ("Medium", 14.0), ("Deep", 22.0)] {
            menu.addItem(choice(label, #selector(setDepth(_:)), value, abs(depth - value) < 0.5))
        }

        menu.addItem(.separator())
        menu.addItem(header("Snow piles up"))
        for (label, value) in [("At a natural pace", 1.0), ("4× faster", 4.0)] {
            menu.addItem(choice(label, #selector(setSpeed(_:)), value, abs(speed - value) < 0.01))
        }

        menu.addItem(.separator())
        menu.addItem(item("Send the Plow Now", #selector(sendPlow)))
        menu.addItem(item("Clear the Dock", #selector(clearDock)))
        menu.addItem(item(paused ? "Show Snow" : "Hide Snow", #selector(togglePause)))

        menu.addItem(.separator())
        let fit = item("Fit Snow to Dock Icons…", #selector(requestAccessibility))
        fit.state = DockLocator.hasAccessibility ? .on : .off
        fit.toolTip = "Lets Desktop Snow measure the Dock exactly (Accessibility permission)."
        menu.addItem(fit)
        let tune = NSMenuItem(title: "Fine-Tune Snow Position", action: nil, keyEquivalent: "")
        let sub = NSMenu()
        sub.autoenablesItems = false
        for (label, key, delta) in [("Make Wider", Key.edgeAdjust, 2.0), ("Make Narrower", Key.edgeAdjust, -2.0),
                                    ("Move Up", Key.heightAdjust, 1.0), ("Move Down", Key.heightAdjust, -1.0)] {
            let it = item(label, #selector(nudge(_:)))
            it.representedObject = [key: delta]
            sub.addItem(it)
        }
        sub.addItem(.separator())
        sub.addItem(item("Reset Position", #selector(resetPosition)))
        tune.submenu = sub
        menu.addItem(tune)
        let login = item("Open at Login", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Desktop Snow",
                              action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private func header(_ title: String) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        it.isEnabled = false
        return it
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
        it.target = self
        return it
    }

    private func choice(_ title: String, _ action: Selector, _ value: Any, _ selected: Bool) -> NSMenuItem {
        let it = item(title, action)
        it.representedObject = value
        it.state = selected ? .on : .off
        it.indentationLevel = 1
        return it
    }

    // MARK: Actions

    @objc private func setRate(_ sender: NSMenuItem) {
        if let v = sender.representedObject as? String { defaults.set(v, forKey: Key.rate) }
        pushSettings()
    }

    @objc private func setDepth(_ sender: NSMenuItem) {
        if let v = sender.representedObject as? Double { defaults.set(v, forKey: Key.depth) }
        pushSettings()
    }

    @objc private func setSpeed(_ sender: NSMenuItem) {
        if let v = sender.representedObject as? Double { defaults.set(v, forKey: Key.speed) }
        pushSettings()
    }

    @objc private func nudge(_ sender: NSMenuItem) {
        guard let change = sender.representedObject as? [String: Double] else { return }
        for (key, delta) in change {
            defaults.set(defaults.double(forKey: key) + delta, forKey: key)
        }
        refreshDock()
    }

    @objc private func resetPosition() {
        defaults.set(0.0, forKey: Key.edgeAdjust)
        defaults.set(0.0, forKey: Key.heightAdjust)
        refreshDock()
    }

    @objc private func togglePile() {
        defaults.set(!pile, forKey: Key.pile)
        pushSettings()
    }

    @objc private func sendPlow() { run("sendPlow()") }

    @objc private func clearDock() { run("clearSnow()") }

    @objc private func togglePause() {
        defaults.set(!paused, forKey: Key.paused)
        pushSettings()
        window.alphaValue = paused ? 0 : 1
    }

    @objc private func requestAccessibility() {
        DockLocator.requestAccessibility()
        lastDock = nil
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSSound.beep()
        }
    }
}
