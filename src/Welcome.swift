import AppKit
import Carbon.HIToolbox

/// The one window of the setup: the permission macOS requires, then "ready".
@MainActor
final class Welcome {
	struct Choice {
		let title: String
		let act: @MainActor () -> Void
	}

	let panel: FloatingPanel
	private let main: Choice
	private let second: Choice?
	private let closed: () -> Void

	init(title: String, text: String, main: Choice, second: Choice? = nil, closed: @escaping () -> Void) {
		self.main = main
		self.second = second
		self.closed = closed
		let size = NSSize(width: 380, height: 268)
		panel = FloatingPanel(size: size)

		let icon = NSImageView(image: NSApp.applicationIconImage)
		icon.frame = NSRect(x: (size.width - 76) / 2, y: 172, width: 76, height: 76)
		let heading = NSTextField(labelWithString: title)
		heading.font = .systemFont(ofSize: 18, weight: .semibold)
		heading.alignment = .center
		heading.frame = NSRect(x: 20, y: 138, width: size.width - 40, height: 26)
		let body = NSTextField(wrappingLabelWithString: text)
		body.font = .systemFont(ofSize: 13)
		body.textColor = .secondaryLabelColor
		body.alignment = .center
		body.frame = NSRect(x: 24, y: 62, width: size.width - 48, height: 72)

		let button = NSButton(title: main.title, target: self, action: #selector(chooseMain))
		button.bezelStyle = .push
		button.controlSize = .large
		button.keyEquivalent = "\r"
		var buttons = [button]
		if let second {
			let other = NSButton(title: second.title, target: self, action: #selector(chooseSecond))
			other.bezelStyle = .push
			other.controlSize = .large
			buttons.insert(other, at: 0)
		}
		let row = NSStackView(views: buttons)
		row.spacing = 10
		row.setFrameSize(row.fittingSize)
		row.setFrameOrigin(NSPoint(x: (size.width - row.frame.width) / 2, y: 24))

		for view in [icon, heading, body, row] { panel.contentView?.addSubview(view) }
		panel.onKey = { [weak self] event in
			switch Int(event.keyCode) {
			case kVK_Return, kVK_ANSI_KeypadEnter: self?.chooseMain()
			case kVK_Escape: self?.close()
			default: break
			}
		}
		panel.center()
		panel.makeKeyAndOrderFront(nil)
	}

	/// Closes first: the window floats, so it would cover System Settings.
	@objc private func chooseMain() {
		close()
		main.act()
	}

	@objc private func chooseSecond() {
		close()
		second?.act()
	}

	func close() {
		panel.close()
		closed()
	}
}
