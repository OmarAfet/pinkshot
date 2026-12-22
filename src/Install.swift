import AppKit

/// Opened from the downloaded disk image, the app puts itself in Applications and starts from
/// there. The user does not drag anything.
@MainActor
enum Install {
	private static let installedFlag = "--installed"

	/// True when a copy in Applications takes over and this one must do nothing more.
	static func moveToApplications() -> Bool {
		if CommandLine.arguments.contains(installedFlag) {
			ejectDiskImage()
			return false
		}
		let here = Bundle.main.bundleURL
		let files = FileManager.default
		let shared = URL(fileURLWithPath: "/Applications", isDirectory: true)
		let own = files.homeDirectoryForCurrentUser.appendingPathComponent("Applications", isDirectory: true)
		let folder = here.deletingLastPathComponent().standardizedFileURL.path
		guard here.pathExtension == "app", folder != shared.path, folder != own.path else { return false }

		// An account that is not an administrator has its own Applications folder.
		let target = files.isWritableFile(atPath: shared.path) ? shared : own
		let app = target.appendingPathComponent("Pinkshot.app", isDirectory: true)
		do {
			if files.fileExists(atPath: app.path) {
				// Never replace another developer's app that has the same name.
				guard Bundle(url: app)?.bundleIdentifier == Bundle.main.bundleIdentifier else { return false }
				quitOtherCopies()
			}
			try files.createDirectory(at: target, withIntermediateDirectories: true)
			let fresh = target.appendingPathComponent(".Pinkshot-\(UUID().uuidString).app", isDirectory: true)
			defer { try? files.removeItem(at: fresh) }
			try files.copyItem(at: here, to: fresh)
			clearDownloadMark(fresh)
			if files.fileExists(atPath: app.path) {
				_ = try files.replaceItemAt(app, withItemAt: fresh)
			} else {
				try files.moveItem(at: fresh, to: app)
			}
		} catch {
			return false
		}
		let settings = NSWorkspace.OpenConfiguration()
		settings.createsNewApplicationInstance = true
		settings.arguments = [installedFlag]
		NSWorkspace.shared.openApplication(at: app, configuration: settings) { _, _ in
			DispatchQueue.main.async { NSApp.terminate(nil) }
		}
		return true
	}

	static func restart() {
		let settings = NSWorkspace.OpenConfiguration()
		settings.createsNewApplicationInstance = true
		NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: settings) { _, _ in
			DispatchQueue.main.async { NSApp.terminate(nil) }
		}
	}

	private static func quitOtherCopies() {
		guard let id = Bundle.main.bundleIdentifier else { return }
		let others = NSRunningApplication.runningApplications(withBundleIdentifier: id)
			.filter { $0 != .current }
		others.forEach { $0.terminate() }
		let limit = Date(timeIntervalSinceNow: 3)
		while others.contains(where: { !$0.isTerminated }), Date() < limit {
			RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.05))
		}
	}

	/// macOS has checked the download and the user has agreed to open it before this code runs.
	/// Without this step it would ask the same question again for the copy.
	private static func clearDownloadMark(_ app: URL) {
		let process = Process()
		process.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
		process.arguments = ["-dr", "com.apple.quarantine", app.path]
		process.standardError = FileHandle.nullDevice
		guard (try? process.run()) != nil else { return }
		process.waitUntilExit()
	}

	private static func ejectDiskImage() {
		// The first copy must quit before its disk image can go.
		DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
			let image = URL(fileURLWithPath: "/Volumes/Pinkshot", isDirectory: true)
			try? NSWorkspace.shared.unmountAndEjectDevice(at: image)
		}
	}
}
