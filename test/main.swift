// Drives the real drawing window with made-up events and reads back what it copies.
// It uses a pasteboard of its own, so your clipboard is not touched.
import AppKit
import Carbon.HIToolbox

func check(_ passed: Bool, _ name: String) {
	print(passed ? "ok    \(name)" : "FAIL  \(name)")
	if !passed { exit(1) }
}

func screenshot(_ width: Int, _ height: Int) -> CGImage {
	let context = CGContext(
		data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
		space: CGColorSpace(name: CGColorSpace.displayP3)!,
		bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
	context.setFillColor(CGColor(srgbRed: 0.9, green: 0.9, blue: 0.9, alpha: 1))
	context.fill(CGRect(x: 0, y: 0, width: width, height: height))
	return context.makeImage()!
}

NSApplication.shared.setActivationPolicy(.accessory)
let front = NSWorkspace.shared.frontmostApplication
let board = NSPasteboard(name: .init("pinkshot-test"))
let screen = NSScreen.main!
var result: Bool?

@MainActor func open(_ width: Int, _ height: Int) -> Editor {
	result = nil
	return Editor(image: screenshot(width, height), on: screen, shortcut: "⇧⌘2", pasteboard: board) {
		result = $0
	}
}
@MainActor func mouse(_ editor: Editor, _ type: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) {
	let canvas = editor.canvas
	let place = canvas.convert(NSPoint(x: canvas.bounds.width * x, y: canvas.bounds.height * y), to: nil)
	editor.panel.sendEvent(
		NSEvent.mouseEvent(
			with: type, location: place, modifierFlags: [], timestamp: 0,
			windowNumber: editor.panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!)
}
@MainActor func key(_ editor: Editor, _ code: Int, _ flags: NSEvent.ModifierFlags = []) {
	editor.panel.sendEvent(
		NSEvent.keyEvent(
			with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0,
			windowNumber: editor.panel.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
			isARepeat: false, keyCode: UInt16(code))!)
}
@MainActor func copied() -> NSBitmapImageRep { NSBitmapImageRep(data: board.data(forType: .png)!)! }
/// Raw stored values, with y from the bottom as in the window.
func pixel(_ picture: NSBitmapImageRep, _ x: Double, _ y: Double) -> [Int] {
	var values = [Int](repeating: 0, count: 4)
	picture.getPixel(
		&values, atX: Int(Double(picture.pixelsWide) * x), y: Int(Double(picture.pixelsHigh) * (1 - y)))
	return Array(values.prefix(3))
}
let pink = [255, 0, 255]

var editor = open(1200, 800)
RunLoop.main.run(until: .now + 0.3)
check(editor.panel.isVisible && editor.panel.isKeyWindow, "the window shows and takes the keyboard")
check(NSWorkspace.shared.frontmostApplication == front, "the app you were in stays in front")
editor.copy()
var picture = copied()
check(result == true && picture.pixelsWide == 1200 && picture.pixelsHigh == 800, "no drawing: copied at full size")
check(picture.size == NSSize(width: 1200 / screen.backingScaleFactor, height: 800 / screen.backingScaleFactor), "the copy keeps its size in points")
check(pixel(picture, 0.5, 0.5) != pink, "no drawing: no ink")

editor = open(1200, 800)
mouse(editor, .leftMouseDown, 0.2, 0.3)
for step in 1...20 { mouse(editor, .leftMouseDragged, 0.2 + 0.03 * Double(step), 0.3) }
mouse(editor, .leftMouseUp, 0.8, 0.3)
mouse(editor, .leftMouseDown, 0.5, 0.8)
mouse(editor, .leftMouseUp, 0.5, 0.8)
mouse(editor, .leftMouseDown, 0.1, 0.1)
mouse(editor, .leftMouseUp, 0.1, 0.1)
key(editor, kVK_ANSI_Z, .command)
let started = Date()
editor.copy()
print("      copied in \(Int(Date().timeIntervalSince(started) * 1000)) ms")
picture = copied()
check(pixel(picture, 0.5, 0.3) == pink, "a drag draws a line in exactly 255, 0, 255")
check(pixel(picture, 0.5, 0.8) == pink, "a click draws a dot")
check(pixel(picture, 0.1, 0.1) != pink, "undo removes the last mark")

let count = board.changeCount
editor = open(600, 400)
key(editor, kVK_Escape)
check(result == false && board.changeCount == count, "esc copies nothing")

for (width, height) in [(3420, 2214), (40, 20), (3000, 60), (60, 2000)] {
	editor = open(width, height)
	let window = editor.panel.frame.size, area = screen.visibleFrame.size
	check(
		window.width <= area.width * 0.86 && window.height <= area.height * 0.86,
		"\(width)x\(height) opens at \(Int(window.width))x\(Int(window.height)) of \(Int(area.width))x\(Int(area.height))")
	let begun = Date()
	key(editor, kVK_Return)
	print("      copied in \(Int(Date().timeIntervalSince(begun) * 1000)) ms")
	check(copied().pixelsWide == width, "return copies it at full size")
}
check(Action.draw.standard.label == "⇧⌘2" && Action.quick.standard.label == "⇧⌘1", "the shortcuts read ⇧⌘2 and ⇧⌘1")

// The quick copy, from the file that the selection writes.
let app = App()
app.pasteboard = board
@MainActor func panels() -> Int { NSApp.windows.filter { $0 is FloatingPanel && $0.isVisible }.count }
let png = NSBitmapImageRep(cgImage: screenshot(300, 200)).representation(using: .png, properties: [:])!
let file = FileManager.default.temporaryDirectory.appendingPathComponent("pinkshot-test.png")
try png.write(to: file)
app.selected(file, for: .quick, clipboardBefore: board.changeCount)
check(board.data(forType: .png) == png, "the quick shortcut copies the picture as it is")
check(panels() == 0, "the quick shortcut shows no window")
check(!FileManager.default.fileExists(atPath: file.path), "the temporary file is deleted")
let afterQuick = board.changeCount
app.selected(file, for: .quick, clipboardBefore: afterQuick)
check(board.changeCount == afterQuick, "a cancelled quick selection leaves the clipboard alone")
try png.write(to: file)
app.selected(file, for: .draw, clipboardBefore: afterQuick)
check(panels() == 1 && board.changeCount == afterQuick, "the drawing shortcut opens the window and copies nothing yet")

// The system's own event for each shortcut reaches the right action.
var heard: [Action] = []
let keys = HotKeys { heard.append($0) }
for action in [Action.quick, .draw] {
	var event: EventRef?
	CreateEvent(nil, OSType(kEventClassKeyboard), UInt32(kEventHotKeyPressed), 0, 0, &event)
	var id = EventHotKeyID(signature: 0, id: action.rawValue)
	SetEventParameter(
		event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
		MemoryLayout<EventHotKeyID>.size, &id)
	SendEventToEventTarget(event, GetApplicationEventTarget())
}
check(heard == [.quick, .draw], "each shortcut does its own action")
keys.unregisterAll()
board.releaseGlobally()
