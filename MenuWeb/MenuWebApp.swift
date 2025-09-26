//
//  MenuWebApp.swift
//

import SwiftUI
import WebKit

@main
struct MenuWebApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    var body: some Scene { Settings { EmptyView() } }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var menu: NSMenu = NSMenu()
    private var prefsWC: NSWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Popover content + size restore
        applySavedPopoverSize()
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: WebPopoverView())

        // Status bar icon + left/right click handling
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "MenuWeb")
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp]) // <- enable right click
            button.action = #selector(statusItemClicked(_:))
        }

        // Right-click menu
        menu.removeAllItems()
        menu.addItem(withTitle: "Open", action: #selector(togglePopover), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openPreferences), keyEquivalent: ",")
        menu.addItem(withTitle: "Reload", action: #selector(reloadWebView), keyEquivalent: "r")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Quit MenuWeb", action: #selector(quitApp), keyEquivalent: "q")
        menu.items.forEach { $0.target = self }

        // Preferences → “Open” button tells us to reload
        NotificationCenter.default.addObserver(forName: Notification.Name("MenuWebForceReload"), object: nil, queue: .main) { [weak self] _ in
            self?.reloadWebView()
        }

        NotificationCenter.default.addObserver(forName: .popoverSizeChanged, object: nil, queue: .main) { [weak self] note in
            guard let self = self else { return }
            if let w = note.userInfo?["width"] as? Double, let h = note.userInfo?["height"] as? Double {
                self.applySavedPopoverSize(width: w, height: h)
            } else {
                self.applySavedPopoverSize()
            }
        }

        // Optional: save scroll on sleep
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(saveState),
                                                          name: NSWorkspace.willSleepNotification, object: nil)
    }

    @objc private func statusItemClicked(_ sender: Any?) {
        guard let event = NSApp.currentEvent else { togglePopover(); return }
        if event.type == .rightMouseUp || event.modifierFlags.contains(.control) {
            // Show context menu on right-click
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            togglePopover()
        }
    }

    @objc func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            applySavedPopoverSize()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    @objc private func openPreferences() {
        if let wc = prefsWC {
            wc.showWindow(nil)
            wc.window?.makeKeyAndOrderFront(nil)
            return
        }
        let hosting = NSHostingController(rootView: PreferencesView())
        let window = NSWindow(contentViewController: hosting)
        window.title = "MenuWeb Settings"
        window.setContentSize(NSSize(width: 460, height: 360))
        window.styleMask.insert([.titled, .closable, .miniaturizable, .resizable])
        prefsWC = NSWindowController(window: window)
        prefsWC?.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func reloadWebView() {
        if let host = popover.contentViewController as? NSHostingController<WebPopoverView> {
            host.rootView.triggerReload()
        }
    }

    @objc private func quitApp() { NSApp.terminate(nil) }

    @objc private func saveState() {
        NotificationCenter.default.post(name: .saveScrollPosition, object: nil)
    }

    private func applySavedPopoverSize(width: Double? = nil, height: Double? = nil) {
        let storedWidth = width ?? UserDefaults.standard.double(forKey: "popover_w")
        let storedHeight = height ?? UserDefaults.standard.double(forKey: "popover_h")
        let resolvedWidth = storedWidth > 0 ? storedWidth : 420
        let resolvedHeight = storedHeight > 0 ? storedHeight : 580
        popover.contentSize = NSSize(width: resolvedWidth, height: resolvedHeight)
    }
}

extension Notification.Name {
    static let saveScrollPosition = Notification.Name("SaveScrollPosition")
    static let popoverSizeChanged = Notification.Name("MenuWebPopoverSizeChanged")
}
