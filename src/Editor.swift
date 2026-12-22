import AppKit
import Carbon.HIToolbox

/// A panel that shows over the current Space, a full-screen app included, and takes the
/// keyboard without activating this app, so nothing on the screen moves.
final class FloatingPanel: NSPanel {
	var onKey: ((NSEvent) -> Void)?

	init(size: NSSize) {
		super.init(
			contentRect: NSRect(origin: .zero, size: size),
			styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
		level = .floating
		collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
		hidesOnDeactivate = false
		isReleasedWhenClosed = false
		isMovableByWindowBackground = true
		animationBehavior = .none
		isOpaque = false
		backgroundColor = .clear
		hasShadow = true

		let back = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
		back.material = .hudWindow
		back.state = .active
		back.wantsLayer = true
		back.layer?.cornerRadius = 14
		back.layer?.cornerCurve = .continuous
		back.layer?.masksToBounds = true
		contentView = back
	}

	override var canBecomeKey: Bool { true }

	override func sendEvent(_ event: NSEvent) {
		if event.type == .keyDown, let onKey { onKey(event) } else { super.sendEvent(event) }
	}

	// A combination with ⌘ comes here and not to `sendEvent` in some cases.
	override func performKeyEquivalent(with event: NSEvent) -> Bool {
		guard event.type == .keyDown, let onKey else { return false }
		onKey(event)
		return true
	}
}

struct Stroke {
	var points: [CGPoint]

	/// A click, or a drag too short to be a line.
	var isDot: Bool {
		guard let first = points.first else { return true }
		return points.allSatisfy { hypot($0.x - first.x, $0.y - first.y) < 3 }
	}

	var width: CGFloat { isDot ? Look.dotWidth : Look.penWidth }

	/// The points joined by curves through their midpoints.
	var path: CGPath {
		let path = CGMutablePath()
		guard let first = points.first, let last = points.last else { return path }
		path.move(to: first)
		if isDot {
			path.addLine(to: CGPoint(x: first.x + 0.01, y: first.y))
			return path
		}
		for (point, next) in zip(points.dropFirst(), points.dropFirst(2)) {
			let middle = CGPoint(x: (point.x + next.x) / 2, y: (point.y + next.y) / 2)
			path.addQuadCurve(to: middle, control: point)
		}
		path.addLine(to: last)
		return path
	}
}

/// The screenshot with the ink over it. The GPU composites both: a drag changes one layer.
final class Canvas: NSView {
	private let image: CGImage
	private var strokes: [(stroke: Stroke, layer: CAShapeLayer)] = []

	init(image: CGImage, frame: NSRect) {
		self.image = image
		super.init(frame: frame)
		wantsLayer = true
		layer?.contents = image
		layer?.contentsGravity = .resize
		layer?.masksToBounds = true
		layer?.cornerRadius = 5
		addTrackingArea(
			NSTrackingArea(rect: .zero, options: [.activeAlways, .cursorUpdate, .inVisibleRect], owner: self))
	}

	required init?(coder: NSCoder) { nil }

	override var mouseDownCanMoveWindow: Bool { false }
	override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
	override func cursorUpdate(with event: NSEvent) { Self.pen.set() }
	override func resetCursorRects() { addCursorRect(bounds, cursor: Self.pen) }

	private static let pen: NSCursor = {
		let side = Look.penWidth + 7
		let dot = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
			let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2))
			Look.ink.setFill()
			circle.fill()
			NSColor.white.setStroke()
			circle.lineWidth = 1.5
			circle.stroke()
			return true
		}
		return NSCursor(image: dot, hotSpot: NSPoint(x: side / 2, y: side / 2))
	}()

	override func mouseDown(with event: NSEvent) {
		let layer = CAShapeLayer()
		layer.fillColor = nil
		layer.strokeColor = Look.ink.cgColor
		layer.lineCap = .round
		layer.lineJoin = .round
		layer.contentsScale = window?.backingScaleFactor ?? 2
		strokes.append((Stroke(points: [convert(event.locationInWindow, from: nil)]), layer))
		self.layer?.addSublayer(layer)
		showLast()
	}

	override func mouseDragged(with event: NSEvent) {
		guard !strokes.isEmpty else { return }
		strokes[strokes.count - 1].stroke.points.append(convert(event.locationInWindow, from: nil))
		showLast()
	}

	func undo() { strokes.popLast()?.layer.removeFromSuperlayer() }

	private func showLast() {
		guard let (stroke, layer) = strokes.last else { return }
		CATransaction.begin()
		CATransaction.setDisableActions(true)
		layer.lineWidth = stroke.width
		layer.path = stroke.path
		CATransaction.commit()
	}

	/// The image at its full pixel size with the ink on it. sRGB, so that the pink in the file
	/// is exactly 255, 0, 255 and not its value in the display's own colour space.
	func rendered() -> CGImage? {
		guard let space = CGColorSpace(name: CGColorSpace.sRGB),
			let context = CGContext(
				data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
				space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
		else { return nil }
		context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
		context.scaleBy(
			x: CGFloat(image.width) / bounds.width, y: CGFloat(image.height) / bounds.height)
		context.setStrokeColor(Look.ink.cgColor)
		context.setLineCap(.round)
		context.setLineJoin(.round)
		for (stroke, _) in strokes {
			context.setLineWidth(stroke.width)
			context.addPath(stroke.path)
			context.strokePath()
		}
		return context.makeImage()
	}
}

/// The drawing window of one screenshot.
@MainActor
final class Editor {
	let panel: FloatingPanel
	let canvas: Canvas
	private let pixelsPerPoint: CGFloat
	private let pasteboard: NSPasteboard
	private let closed: (_ copied: Bool) -> Void

	init(
		image: CGImage, on screen: NSScreen, shortcut: String, pasteboard: NSPasteboard,
		closed: @escaping (_ copied: Bool) -> Void
	) {
		self.pasteboard = pasteboard
		self.closed = closed
		pixelsPerPoint = screen.backingScaleFactor

		let area = screen.visibleFrame
		let edges = NSSize(width: Look.frame * 2, height: Look.frame + Look.hintHeight)
		let natural = NSSize(
			width: CGFloat(image.width) / pixelsPerPoint, height: CGFloat(image.height) / pixelsPerPoint)
		let zoom = min(
			(area.width * Look.screenShare - edges.width) / natural.width,
			(area.height * Look.screenShare - edges.height) / natural.height,
			Look.mostZoom)
		let shown = NSSize(
			width: max(1, (natural.width * zoom).rounded()), height: max(1, (natural.height * zoom).rounded()))
		let size = NSSize(width: max(shown.width + edges.width, 300), height: shown.height + edges.height)

		panel = FloatingPanel(size: size)
		canvas = Canvas(
			image: image,
			frame: NSRect(
				x: ((size.width - shown.width) / 2).rounded(), y: Look.hintHeight,
				width: shown.width, height: shown.height))
		let hint = NSTextField(labelWithString: "\(shortcut) copy    ⌘Z undo    esc discard")
		hint.font = .systemFont(ofSize: 11)
		hint.textColor = .secondaryLabelColor
		hint.alignment = .center
		hint.frame = NSRect(x: 0, y: 5, width: size.width, height: 15)
		panel.contentView?.addSubview(canvas)
		panel.contentView?.addSubview(hint)
		panel.setFrameOrigin(
			NSPoint(
				x: (area.midX - size.width / 2).rounded(), y: (area.midY - size.height / 2).rounded()))
		panel.onKey = { [weak self] event in self?.key(event) }
		panel.makeKeyAndOrderFront(nil)
	}

	// By physical key, so the keys work under an Arabic layout.
	private func key(_ event: NSEvent) {
		let command = event.modifierFlags.contains(.command)
		switch Int(event.keyCode) {
		case kVK_Escape: close(copied: false)
		case kVK_Return, kVK_ANSI_KeypadEnter: copy()
		case kVK_ANSI_C where command: copy()
		case kVK_ANSI_Z where command: canvas.undo()
		default: break
		}
	}

	/// Puts the picture on the clipboard and closes, with or without a drawing.
	func copy() {
		panel.orderOut(nil)
		var copied = false
		if let image = canvas.rendered() {
			let picture = NSBitmapImageRep(cgImage: image)
			picture.size = NSSize(
				width: CGFloat(image.width) / pixelsPerPoint, height: CGFloat(image.height) / pixelsPerPoint)
			if let png = picture.representation(using: .png, properties: [:]) {
				pasteboard.clearContents()
				copied = pasteboard.setData(png, forType: .png)
			}
		}
		if !copied { NSSound.beep() }
		close(copied: copied)
	}

	private func close(copied: Bool) {
		panel.close()
		closed(copied)
	}
}
