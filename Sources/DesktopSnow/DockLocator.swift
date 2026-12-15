import AppKit
import ApplicationServices

/// Where the snow can pile up, in the overlay window's coordinates
/// (origin at the bottom-left of the screen, in points).
struct DockGeometry: Equatable {
    var minX: CGFloat
    var maxX: CGFloat
    /// The top surface of the Dock, where snow rests.
    var surfaceY: CGFloat
    /// true when we measured the real Dock with Accessibility.
    var isExact: Bool
}

@MainActor
enum DockLocator {

    static func locate(on screen: NSScreen) -> DockGeometry {
        let frame = screen.frame

        // 1. Best: ask the Dock itself (needs Accessibility permission).
        if let ax = accessibilityDockFrame() {
            // AX uses a top-left origin anchored to the primary screen.
            let primaryHeight = NSScreen.screens.first?.frame.height ?? frame.height
            let cocoa = CGRect(x: ax.minX,
                               y: primaryHeight - ax.maxY,
                               width: ax.width, height: ax.height)
            let local = cocoa.offsetBy(dx: -frame.minX, dy: -frame.minY)
            let isHorizontal = local.width > local.height
            let isAtBottom = local.minY < frame.height * 0.25
            if isHorizontal && isAtBottom && local.width > 40 && local.maxY > 1 {
                return DockGeometry(minX: local.minX, maxX: local.maxX,
                                    surfaceY: local.maxY, isExact: true)
            }
        }

        // 2. Estimate from the screen's reserved area and the Dock's preferences.
        let bottomInset = screen.visibleFrame.minY - frame.minY
        if bottomInset > 4 {
            let width = min(estimatedDockWidth(dockHeight: bottomInset), frame.width)
            let minX = (frame.width - width) / 2
            // The reserved area includes a small gap above the Dock's glass; sit on the glass itself.
            return DockGeometry(minX: minX, maxX: minX + width,
                                surfaceY: max(0, bottomInset - 5), isExact: false)
        }

        // 3. Dock hidden or on the side: let the snow settle on the bottom edge of the screen.
        return DockGeometry(minX: 0, maxX: frame.width, surfaceY: 0, isExact: false)
    }

    // MARK: Accessibility

    static var hasAccessibility: Bool { AXIsProcessTrusted() }

    static func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private static func accessibilityDockFrame() -> CGRect? {
        guard AXIsProcessTrusted(),
              let dock = NSRunningApplication
                .runningApplications(withBundleIdentifier: "com.apple.dock").first
        else { return nil }

        let appElement = AXUIElementCreateApplication(dock.processIdentifier)
        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXChildrenAttribute as CFString,
                                            &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement]
        else { return nil }

        for child in children {
            var roleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef)
            guard (roleRef as? String) == (kAXListRole as String) else { continue }

            var posRef: CFTypeRef?
            var sizeRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(child, kAXPositionAttribute as CFString,
                                                &posRef) == .success,
                  AXUIElementCopyAttributeValue(child, kAXSizeAttribute as CFString,
                                                &sizeRef) == .success,
                  let posRef, let sizeRef,
                  CFGetTypeID(posRef) == AXValueGetTypeID(),
                  CFGetTypeID(sizeRef) == AXValueGetTypeID()
            else { continue }

            var pos = CGPoint.zero
            var size = CGSize.zero
            AXValueGetValue(posRef as! AXValue, .cgPoint, &pos)
            AXValueGetValue(sizeRef as! AXValue, .cgSize, &size)
            return CGRect(origin: pos, size: size)
        }
        return nil
    }

    // MARK: Estimate without Accessibility

    private static func estimatedDockWidth(dockHeight: CGFloat) -> CGFloat {
        let prefs = UserDefaults(suiteName: "com.apple.dock")
        var tile = CGFloat(prefs?.double(forKey: "tilesize") ?? 0)
        if tile < 16 { tile = max(32, dockHeight - 16) }

        let apps = prefs?.array(forKey: "persistent-apps") as? [[String: Any]] ?? []
        let pinnedIDs = Set(apps.compactMap {
            ($0["tile-data"] as? [String: Any])?["bundle-identifier"] as? String
        })
        let others = prefs?.array(forKey: "persistent-others")?.count ?? 0
        let showRecents = (prefs?.object(forKey: "show-recents") as? Bool) ?? true
        let recents = showRecents ? min(3, prefs?.array(forKey: "recent-apps")?.count ?? 0) : 0
        let runningUnpinned = NSWorkspace.shared.runningApplications.filter {
            $0.activationPolicy == .regular
                && $0.bundleIdentifier != "com.apple.finder"
                && !pinnedIDs.contains($0.bundleIdentifier ?? "")
        }.count

        let icons = 1 + apps.count + runningUnpinned + recents + others + 1   // Finder ... Trash
        let separators: CGFloat = recents > 0 ? 2 : 1
        return CGFloat(icons) * tile * 1.02 + separators * tile * 0.45 + tile * 0.5
    }
}
