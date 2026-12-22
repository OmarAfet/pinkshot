import AppKit

/// Everything you are likely to change. Edit, then run `./build.sh`.
enum Look {
	/// Pure pink: red 255, green 0, blue 255.
	static let ink = NSColor(srgbRed: 1, green: 0, blue: 1, alpha: 1)
	/// Line width, in points on the screen.
	static let penWidth: CGFloat = 5
	/// Diameter of the dot that a click without a drag makes.
	static let dotWidth: CGFloat = 16
	/// The most of the screen the drawing window may take.
	static let screenShare: CGFloat = 0.85
	/// A small screenshot is enlarged to fill the window, up to this many times.
	static let mostZoom: CGFloat = 3
	/// The frame around the image. Drag it to move the window.
	static let frame: CGFloat = 10
	static let hintHeight: CGFloat = 24
}
