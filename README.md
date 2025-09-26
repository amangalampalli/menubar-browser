# MenuWeb

MenuWeb is a macOS-only menu-bar utility that keeps your favorite website just one click away. A compact popover wraps a `WKWebView`, remembers where you left off, and stays out of your way until you need it.

## Features
- **Menu-bar popover browser** – Left-click the status item to toggle the embedded site; right-click for a context menu with Open, Settings, Reload, and Quit actions.
- **Custom start location** – Set any URL in the preferences window. The "Save & Reload" button persists it to `UserDefaults` and refreshes the live popover immediately.
- **Live-resizing popover** – Width and height sliders auto-save as you drag and the popover updates on the next open (and even while it is visible).
- **State restoration** – The app stores scroll offsets and the most recent in-site navigation so reopening the popover drops you back where you left off.
- **Hidden navigation chrome** – Hover near the left edge of the popover to reveal back/forward buttons without sacrificing screen real estate.
- **Quick reloads** – Trigger reload from the menu-bar menu or the preferences window without restarting the app.

## How It Works
- `MenuWebApp` registers an `NSStatusItem` and manages the popover and preference window lifecycle.
- `WebPopoverView` hosts the `WKWebView`, wires up JavaScript to capture scroll/route state, and exposes a SwiftUI bridge so `AppDelegate` can reload the page on demand.
- `PreferencesView` provides controls for the target URL and popover size. Changes propagate through `NotificationCenter`, keeping the popover in sync even while it is open.
- Persistent values (URL, popover dimensions, scroll offsets, last visited URL) live in `UserDefaults`.

## Getting Started
1. Open `MenuWeb.xcodeproj` in Xcode 15 or newer on macOS Ventura or later.
2. Choose the `MenuWeb` scheme and build/run. The status item should appear in the menu bar as a checklist glyph.
3. Left-click the icon to display the site in a popover. The default target is `https://example.com`.

## Using MenuWeb
- **Change the site:** Open **Settings…** from the right-click menu, enter a URL, then click **Save & Reload**. The popover reloads instantly.
- **Resize the popover:** Drag the width and height sliders in Settings. The dimensions are saved automatically and applied the next time the popover opens.
- **Navigation:** Hover near the left edge to reveal Back/Forward buttons. Hover anywhere else and they fade away.
- **Reload:** Use the menu-bar context menu’s **Reload** item or reopen the popover after changing settings.
- **Quit:** Pick **Quit MenuWeb** from the context menu or press `⌘Q` while the app is focused.

## Preferences Reference
- **Target Website**
  - Text field for the base URL.
  - **Save & Reload** stores the URL and forces the popover’s `WKWebView` to refresh.
- **Popover Size**
  - Width slider: 300–700 pt range.
  - Height slider: 300–900 pt range.
  - Values persist automatically and broadcast through `.popoverSizeChanged` so the popover adjusts on the fly.
- **Utilities**
  - **Clear Saved Scroll/Route** removes cached scroll offsets and the last visited in-site URL.

## Data Persistence
UserDefaults keys used by the app:
- `targetURL` – The site opened in the popover.
- `popover_w`, `popover_h` – Last width and height chosen in preferences.
- `scrollX`, `scrollY` – Scroll offsets captured from injected JavaScript.
- `lastHref` – Most recent navigated URL inside the same host as the target site.

## Project Structure
- `MenuWebApp.swift` – App entry point, menu-bar item, popover management, preference window orchestration.
- `WebPopoverView.swift` – `NSViewRepresentable` wrapper, navigation delegate, scroll-state bridge, hover navigation chrome.
- `PreferencesView.swift` – SwiftUI preferences UI, bindings to `UserDefaults`, notifications for reload and size updates.

## Contributing
This repository currently targets a personal workflow, but contributions are welcome. Please:
1. Fork or clone the project.
2. Create feature branches for changes.
3. Run through basic smoke tests (launch, resize popover, update URL, verify reload) before opening a pull request.

## License
You may use this software under the MIT License. If you use this software to make new software, please acknowledge this, that's all!
