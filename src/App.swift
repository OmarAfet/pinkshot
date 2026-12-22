import AppKit
import ServiceManagement

@MainActor
final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
	private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
	private var hotKey: HotKey?
	private var selecting: Process?
	private var editor: Editor?
	private var recorder: ShortcutRecorder?
	private var welcome: Welcome?

	private var isEnabled: Bool {
		get { UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true }
		set { UserDefaults.standard.set(newValue, forKey: "enabled") }
	}

	func applicationDidFinishLaunching(_ notification: Notification) {
		if Install.moveToApplications() { return }
		NSEvent.isMouseCoalescingEnabled = false
		hotKey = HotKey { [weak self] in self?.shortcutPressed() }
		let menu = NSMenu()
		menu.delegate = self
		item.menu = menu
		applyEnabled()

		// Start at login from the first run on. The menu turns it off.
		if !UserDefaults.standard.bool(forKey: "hasRun") {
			UserDefaults.standard.set(true, forKey: "hasRun")
			try? SMAppService.mainApp.register()
		}
		if !CGPreflightScreenCaptureAccess() {
			askForPermission()
		} else if !UserDefaults.standard.bool(forKey: "wasReady") {
			UserDefaults.standard.set(true, forKey: "wasReady")
			showReady()
		}
	}

	// MARK: The setup

	private func askForPermission() {
		guard welcome == nil else { return }
		// macOS shows its own question once. After that, only System Settings can change the answer.
		let wasAsked = UserDefaults.standard.bool(forKey: "wasAsked")
		welcome = Welcome(
			title: "One permission to turn on",
			text: wasAsked
				? "Turn on Pinkshot under Screen & System Audio Recording. If it is on already, restart Pinkshot."
				: "macOS asks this for every screenshot app. Turn on Pinkshot in the list, then choose Quit & Reopen.",
			main: .init(title: "Open Settings") {
				UserDefaults.standard.set(true, forKey: "wasAsked")
				if !wasAsked {
					CGRequestScreenCaptureAccess()
				} else if let pane = URL(
					string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")
				{
					NSWorkspace.shared.open(pane)
				}
			},
			second: wasAsked ? .init(title: "Restart Pinkshot") { Install.restart() } : nil
		) { [weak self] in self?.welcome = nil }
	}

	private func showReady() {
		welcome = Welcome(
			title: "Ready",
			text: "Press \(Shortcut.saved.label), select an area and draw. Press \(Shortcut.saved.label) again to copy it. Pinkshot is in the menu bar and opens at login.",
			main: .init(title: "Try it") { [weak self] in self?.shortcutPressed() }
		) { [weak self] in self?.welcome = nil }
	}

	// MARK: The shortcut

	/// First press: select an area. During the selection: cancel it. Over the drawing: copy it.
	private func shortcutPressed() {
		welcome?.close()
		if let editor {
			editor.copy()
		} else if let selecting {
			selecting.terminate()
		} else {
			select()
		}
	}

	/// The system's own selection, with its cursor, its Space key for a window and its Esc.
	private func select() {
		guard CGPreflightScreenCaptureAccess() else {
			askForPermission()
			return
		}
		let file = FileManager.default.temporaryDirectory
			.appendingPathComponent("pinkshot-\(UUID().uuidString).png")
		let clipboardBefore = NSPasteboard.general.changeCount
		let process = Process()
		process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
		process.arguments = ["-i", "-o", "-x", file.path]
		process.terminationHandler = { _ in
			Task { @MainActor in self.selected(file, clipboardBefore: clipboardBefore) }
		}
		do {
			try process.run()
			selecting = process
		} catch {
			NSSound.beep()
		}
	}

	private func selected(_ file: URL, clipboardBefore: Int) {
		selecting = nil
		var data = try? Data(contentsOf: file)
		try? FileManager.default.removeItem(at: file)
		// With Control held, macOS sends the picture to the clipboard and writes no file.
		if data == nil, NSPasteboard.general.changeCount != clipboardBefore {
			data = NSPasteboard.general.data(forType: .png)
		}
		let mouse = NSEvent.mouseLocation
		guard let data,
			let source = CGImageSourceCreateWithData(data as CFData, nil),
			let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
			let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main
		else { return }
		editor = Editor(
			image: image, on: screen, shortcut: Shortcut.saved.label, pasteboard: .general
		) { [weak self] copied in
			self?.editor = nil
			if copied { self?.showCopied() }
		}
	}

	// MARK: The menu bar

	private func icon(_ symbol: String) {
		item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "Pinkshot")
	}

	private func showCopied() {
		icon("checkmark")
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
			self?.icon("pencil.tip.crop.circle")
		}
	}

	private func applyEnabled() {
		icon("pencil.tip.crop.circle")
		item.button?.appearsDisabled = !isEnabled
		if isEnabled { hotKey?.register(Shortcut.saved) } else { hotKey?.unregister() }
	}

	func menuNeedsUpdate(_ menu: NSMenu) {
		menu.removeAllItems()
		add("Enabled", #selector(toggleEnabled), to: menu).state = isEnabled ? .on : .off
		menu.addItem(.separator())
		add("Shortcut: \(Shortcut.saved.label)  (change…)", #selector(changeShortcut), to: menu)
		add("Open at Login", #selector(toggleLogin), to: menu).state =
			SMAppService.mainApp.status == .enabled ? .on : .off
		menu.addItem(.separator())
		add("Quit Pinkshot", #selector(quit), to: menu)
	}

	@discardableResult
	private func add(_ title: String, _ action: Selector, to menu: NSMenu) -> NSMenuItem {
		let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
		entry.target = self
		menu.addItem(entry)
		return entry
	}

	@objc private func toggleEnabled() {
		isEnabled.toggle()
		applyEnabled()
	}

	@objc private func toggleLogin() {
		do {
			if SMAppService.mainApp.status == .enabled {
				try SMAppService.mainApp.unregister()
			} else {
				try SMAppService.mainApp.register()
			}
		} catch {
			SMAppService.openSystemSettingsLoginItems()
		}
	}

	@objc private func changeShortcut() {
		guard recorder == nil else { return }
		hotKey?.unregister()
		recorder = ShortcutRecorder { [weak self] shortcut in
			guard let self else { return }
			recorder = nil
			if let shortcut {
				if hotKey?.register(shortcut) == true { Shortcut.saved = shortcut } else { NSSound.beep() }
			}
			applyEnabled()
		}
	}

	@objc private func quit() { NSApp.terminate(nil) }
}
