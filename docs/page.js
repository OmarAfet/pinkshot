const arabic = document.documentElement.lang === "ar";
const words = arabic ? {
	shop: "مشتل ريحان", one: "النباتات", two: "العناية", three: "التوصيل",
	title: "نبتة جديدة كل شهر", line: "نختارها حسب الإضاءة في بيتك.", email: "البريد الإلكتروني",
	hint: "you@example.com", start: "ابدأ", cancel: "تستطيع الإلغاء في أي وقت.",
	copied: "تم النسخ", pasteIt: "تم النسخ. الصقها في أي مكان.",
	refused: "لم يسمح المتصفح بالنسخ. التطبيق نفسه ليس فيه هذا القيد.",
} : {
	shop: "Fernway", one: "Plants", two: "Care", three: "Delivery",
	title: "Get a plant a month", line: "We choose it for your light and your window.", email: "Email",
	hint: "you@example.com", start: "Start", cancel: "Cancel at any time.",
	copied: "Copied", pasteIt: "Copied. Paste it somewhere.",
	refused: "This browser did not allow the copy. The app does not have this limit.",
};
const canvas = document.getElementById("shot"), note = document.getElementById("note");
const pen = canvas.getContext("2d");
const INK = "#ff00ff";
const strokes = [];
let live = null;

/* The sample screenshot: a sign-up page with one mistake to point at. It is mirrored in Arabic. */
function sample() {
	const side = (x, w = 0) => arabic ? canvas.width - x - w : x;
	const box = (x, y, w, h, r, fill, line) => {
		pen.beginPath(); pen.roundRect(side(x, w), y, w, h, r);
		if (fill) { pen.fillStyle = fill; pen.fill(); }
		if (line) { pen.strokeStyle = line; pen.lineWidth = 3; pen.stroke(); }
	};
	const text = (key, x, y, size, weight, fill, align = "start") => {
		pen.direction = arabic ? "rtl" : "ltr"; pen.textAlign = align; pen.fillStyle = fill;
		pen.font = `${weight} ${size}px system-ui, -apple-system, sans-serif`;
		pen.fillText(words[key], side(x), y);
	};
	box(0, 0, 2120, 1040, 0, "#fff");
	text("shop", 110, 118, 42, 750, "#14532d");
	["one", "two", "three"].forEach((key, i) => text(key, 1500 + i * 180, 116, 32, 500, "#4b5563"));
	text("title", 110, 340, 92, 750, "#111827");
	text("line", 110, 416, 38, 400, "#4b5563");
	text("email", 110, 534, 30, 600, "#111827");
	box(110, 558, 760, 96, 14, "#fff", "#cbd5e1");
	text("hint", 142, 618, 34, 400, "#94a3b8");
	box(196, 700, 330, 100, 14, "#166534");
	text("start", 361, 763, 36, 650, "#fff", "center");
	text("cancel", 110, 906, 30, 400, "#6b7280");
	box(1180, 230, 830, 700, 28, "#dcfce7");
	const pot = side(1595);
	pen.fillStyle = "#b45309"; pen.beginPath(); pen.moveTo(pot - 130, 700); pen.lineTo(pot + 130, 700); pen.lineTo(pot + 90, 890); pen.lineTo(pot - 90, 890); pen.fill();
	[[-150, -190, -.7], [-70, -290, -.3], [30, -330, .1], [110, -260, .5], [165, -150, .9]].forEach(([dx, dy, turn], i) => {
		pen.strokeStyle = "#15803d"; pen.lineWidth = 9; pen.beginPath(); pen.moveTo(pot, 700); pen.quadraticCurveTo(pot + dx * .2, 700 + dy * .7, pot + dx, 700 + dy); pen.stroke();
		pen.fillStyle = i % 2 ? "#16a34a" : "#15803d"; pen.beginPath(); pen.ellipse(pot + dx, 700 + dy, 52, 104, turn, 0, 7); pen.fill();
	});
}

/* The app's own rule: midpoint curves for a drag, a larger dot for a click. */
function ink(points) {
	const scale = canvas.width / (canvas.clientWidth || 1060), [first] = points;
	const dot = points.every(p => Math.hypot(p[0] - first[0], p[1] - first[1]) < 3 * scale);
	pen.strokeStyle = pen.fillStyle = INK; pen.lineCap = pen.lineJoin = "round"; pen.lineWidth = 5 * scale;
	pen.beginPath();
	if (dot) { pen.arc(first[0], first[1], 8 * scale, 0, 7); pen.fill(); return; }
	pen.moveTo(...first);
	for (let i = 1; i < points.length - 1; i++) {
		const [x, y] = points[i], [nx, ny] = points[i + 1];
		pen.quadraticCurveTo(x, y, (x + nx) / 2, (y + ny) / 2);
	}
	pen.lineTo(...points.at(-1)); pen.stroke();
}
function show() { sample(); strokes.forEach(ink); }

const place = event => {
	const box = canvas.getBoundingClientRect();
	return [(event.clientX - box.left) * canvas.width / box.width, (event.clientY - box.top) * canvas.height / box.height];
};
canvas.addEventListener("pointerdown", event => {
	if (event.button) return;
	canvas.setPointerCapture(event.pointerId);
	live = [place(event)]; strokes.push(live); show();
});
canvas.addEventListener("pointermove", event => { if (live) { live.push(place(event)); show(); } });
for (const end of ["pointerup", "pointercancel"]) canvas.addEventListener(end, () => { live = null; });

const undo = () => { strokes.pop(); show(); };
async function copy() {
	try {
		const picture = new Promise((done, fail) => canvas.toBlob(blob => blob ? done(blob) : fail(), "image/png"));
		await navigator.clipboard.write([new ClipboardItem({ "image/png": picture })]);
		note.textContent = words.pasteIt;
	} catch {
		note.textContent = words.refused;
	}
}
for (const button of document.querySelectorAll("[data-copy]")) {
	const name = button.textContent, code = document.getElementById(button.dataset.copy);
	button.onclick = async () => {
		try {
			await navigator.clipboard.writeText(code.textContent);
			button.textContent = words.copied;
			setTimeout(() => { button.textContent = name; }, 1600);
		} catch { getSelection().selectAllChildren(code); }
	};
}
document.getElementById("undo")?.addEventListener("click", undo);
document.getElementById("copy")?.addEventListener("click", copy);
addEventListener("keydown", event => {
	if (event.metaKey && !event.shiftKey && event.code === "KeyZ") { event.preventDefault(); undo(); }
	if (event.metaKey && event.shiftKey && event.code === "Digit2") { event.preventDefault(); copy(); }
});

/* One loop around the button that is out of line. */
strokes.push(Array.from({ length: 48 }, (_, i) => {
	const turn = -.9 + i * .145;
	const x = 361 + (225 + i * .5) * Math.cos(turn);
	return [arabic ? canvas.width - x : x, 750 + (88 + i * .35) * Math.sin(turn)];
}));
show();
addEventListener("resize", show);
