import AppKit
import ServiceManagement

@MainActor
final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
	private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
	private var hotKeys: HotKeys?
	private var selecting: Process?
	private var editor: Editor?
	private var recorder: ShortcutRecorder?
	private var welcome: Welcome?

	/// The tests put their own here.
	var pasteboard = NSPasteboard.general

	private var isEnabled: Bool {
		get { UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true }
		set { UserDefaults.standard.set(newValue, forKey: "enabled") }
	}

	func applicationDidFinishLaunching(_ notification: Notification) {
		if Install.moveToApplications() { return }
		NSEvent.isMouseCoalescingEnabled = false
		hotKeys = HotKeys { [weak self] action in self?.shortcutPressed(action) }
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
			text: "Press \(Action.draw.shortcut.label), select an area and draw. Press it again to copy. \(Action.quick.shortcut.label) copies at once, without drawing. Pinkshot is in the menu bar and opens at login.",
			main: .init(title: "Try it") { [weak self] in self?.shortcutPressed(.draw) }
		) { [weak self] in self?.welcome = nil }
	}

	// MARK: The shortcut

	/// First press: select an area. During the selection: cancel it. Over the drawing: copy it with
	/// the ink, whichever shortcut it is, so a wrong key never loses a drawing.
	private func shortcutPressed(_ action: Action) {
		welcome?.close()
		if let editor {
			editor.copy()
		} else if let selecting {
			selecting.terminate()
		} else {
			select(for: action)
		}
	}

	/// The system's own selection, with its cursor, its Space key for a window and its Esc.
	private func select(for action: Action) {
		guard CGPreflightScreenCaptureAccess() else {
			askForPermission()
			return
		}
		let file = FileManager.default.temporaryDirectory
			.appendingPathComponent("pinkshot-\(UUID().uuidString).png")
		let clipboardBefore = pasteboard.changeCount
		let process = Process()
		process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
		process.arguments = ["-i", "-o", "-x", file.path]
		process.terminationHandler = { _ in
			Task { @MainActor in self.selected(file, for: action, clipboardBefore: clipboardBefore) }
		}
		do {
			try process.run()
			selecting = process
		} catch {
			NSSound.beep()
		}
	}

	func selected(_ file: URL, for action: Action, clipboardBefore: Int) {
		selecting = nil
		var data = try? Data(contentsOf: file)
		try? FileManager.default.removeItem(at: file)
		// With Control held, macOS sends the picture to the clipboard and writes no file.
		if data == nil, pasteboard.changeCount != clipboardBefore {
			data = pasteboard.data(forType: .png)
		}
		if action == .quick {
			guard let data else { return }
			pasteboard.clearContents()
			if pasteboard.setData(data, forType: .png) { showCopied() } else { NSSound.beep() }
			return
		}
		let mouse = NSEvent.mouseLocation
		guard let data,
			let source = CGImageSourceCreateWithData(data as CFData, nil),
			let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
			let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main
		else { return }
		editor = Editor(
			image: image, on: screen, shortcut: Action.draw.shortcut.label, pasteboard: pasteboard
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
		hotKeys?.unregisterAll()
		guard isEnabled else { return }
		for action in Action.allCases { hotKeys?.register(action.shortcut, for: action) }
	}

	func menuNeedsUpdate(_ menu: NSMenu) {
		menu.removeAllItems()
		add("Enabled", #selector(toggleEnabled), to: menu).state = isEnabled ? .on : .off
		menu.addItem(.separator())
		for action in Action.allCases {
			add("\(action.title): \(action.shortcut.label)  (change…)", #selector(changeShortcut), to: menu)
				.representedObject = action
		}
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

	@objc private func changeShortcut(_ entry: NSMenuItem) {
		guard recorder == nil, let action = entry.representedObject as? Action else { return }
		hotKeys?.unregisterAll()
		recorder = ShortcutRecorder(for: action) { [weak self] shortcut in
			guard let self else { return }
			recorder = nil
			if let shortcut {
				let isTaken = Action.allCases.contains { $0 != action && $0.shortcut == shortcut }
				if !isTaken, hotKeys?.register(shortcut, for: action) == true {
					action.shortcut = shortcut
				} else {
					NSSound.beep()
				}
			}
			applyEnabled()
		}
	}

	@objc private func quit() { NSApp.terminate(nil) }
}
