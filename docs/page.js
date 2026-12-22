const arabic = document.documentElement.lang === "ar";
const words = arabic ? {
	brand: "سَمَر", one: "المخيمات", two: "التجارب", three: "عن العلا",
	title: "ليلة تحت نجوم العلا", line: "مخيمات صغيرة بين الجبال، بعيدة عن الزحام.",
	where: "الوجهة", place: "العلا", from: "الوصول", fromDay: "12 فبراير", to: "المغادرة", toDay: "15 فبراير",
	guests: "الضيوف", count: "شخصان", search: "ابحث",
	copied: "تم النسخ", pasteIt: "تم النسخ. الصقها في أي مكان.",
	refused: "لم يسمح المتصفح بالنسخ. التطبيق نفسه ليس فيه هذا القيد.",
} : {
	brand: "Samar", one: "Camps", two: "Things to do", three: "About AlUla",
	title: "Sleep under AlUla's stars", line: "Small camps between the cliffs, far from the crowds.",
	where: "Where", place: "AlUla", from: "Arrive", fromDay: "12 February", to: "Leave", toDay: "15 February",
	guests: "Guests", count: "2 people", search: "Search",
	copied: "Copied", pasteIt: "Copied. Paste it somewhere.",
	refused: "This browser did not allow the copy. The app does not have this limit.",
};
const canvas = document.getElementById("shot"), note = document.getElementById("note");
const pen = canvas.getContext("2d");
const INK = "#ff00ff";
const strokes = [];
let live = null;

/* The sample screenshot: a camp's booking page whose search button is out of line. It is mirrored
   in Arabic. It is drawn once on a sheet of its own, so a pen stroke does not draw it again. */
const sheet = document.createElement("canvas");
sheet.width = canvas.width; sheet.height = canvas.height;
function drawSample() {
	const art = sheet.getContext("2d"), wide = sheet.width, high = sheet.height;
	const fade = (x1, y1, x2, y2, ...stops) => {
		const paint = art.createLinearGradient(x1, y1, x2, y2);
		stops.forEach(([at, colour]) => paint.addColorStop(at, colour));
		return paint;
	};
	/* A smooth outline through the points, closed along the bottom. */
	const land = (points, fill) => {
		art.beginPath(); art.moveTo(points[0][0], high); art.lineTo(...points[0]);
		for (let i = 1; i < points.length - 1; i++) {
			const [x, y] = points[i], [nx, ny] = points[i + 1];
			art.quadraticCurveTo(x, y, (x + nx) / 2, (y + ny) / 2);
		}
		art.lineTo(...points.at(-1)); art.lineTo(points.at(-1)[0], high); art.closePath();
		art.fillStyle = fill; art.fill();
	};

	art.save();
	if (arabic) { art.translate(wide, 0); art.scale(-1, 1); }
	art.fillStyle = fade(0, 0, 0, 720, [0, "#0b2233"], [.42, "#1f5166"], [.72, "#7d9a92"], [.88, "#efbd84"], [1, "#fbdca6"]);
	art.fillRect(0, 0, wide, high);
	for (let i = 0; i < 130; i++) {
		const x = (i * 733.7) % wide, y = (i * i * 17.3 + i * 41) % 430;
		art.globalAlpha = (1 - y / 470) * (.35 + (i % 5) * .15);
		art.fillStyle = "#fff"; art.beginPath(); art.arc(x, y, 1.3 + (i % 4) * .6, 0, 7); art.fill();
	}
	art.globalAlpha = 1;
	/* The moon: a disc with a second disc taken out of it. */
	art.fillStyle = "#fdf0d2"; art.beginPath(); art.arc(1330, 215, 50, .455, 4.672); art.arc(1353, 200, 43, 4.091, 1.036, true); art.fill();

	land([[0, 640], [160, 600], [250, 540], [430, 535], [520, 600], [760, 625], [940, 580], [1030, 520], [1230, 512], [1310, 590], [1500, 610], [2120, 560]],
		fade(0, 510, 0, 760, [0, "#cf9470"], [1, "#e9b98a"]));
	/* The cliff, lit from the horizon, with the layers of its stone. */
	const cliff = [[1290, 790], [1420, 740], [1476, 610], [1488, 470], [1530, 372], [1600, 352], [1672, 372], [1712, 330], [1800, 296], [1905, 306], [1950, 372], [1968, 480], [2010, 560], [2120, 590]];
	land(cliff, fade(1440, 0, 2060, 0, [0, "#d98a5a"], [.35, "#b0623f"], [.75, "#7d4032"], [1, "#5f3029"]));
	art.save(); art.clip();
	for (let i = 0; i < 15; i++) {
		const y = 345 + i * 31;
		art.strokeStyle = i % 3 ? "rgb(70 28 20 / .16)" : "rgb(255 214 164 / .2)"; art.lineWidth = 5 + (i % 4) * 4;
		art.beginPath(); art.moveTo(1280, y + 18); art.bezierCurveTo(1500, y - 16, 1720, y + 30, 2120, y - 6); art.stroke();
	}
	art.restore();
	/* The dunes, from far to near. */
	land([[0, 720], [260, 690], [620, 735], [980, 762], [1300, 716], [1620, 742], [1900, 706], [2120, 730]], fade(0, 690, 0, 900, [0, "#eab377"], [1, "#c67f50"]));
	land([[0, 800], [340, 838], [760, 812], [1120, 858], [1460, 872], [1800, 800], [2120, 836]], fade(0, 800, 0, 1000, [0, "#c97f4f"], [1, "#8d4c36"]));
	land([[0, 930], [420, 880], [900, 940], [1400, 968], [1800, 915], [2120, 940]], fade(0, 880, 0, 1040, [0, "#7e4232"], [1, "#4d2824"]));
	/* Two tents with a light inside. */
	for (const [x, y, size] of [[1650, 846, 1], [1862, 822, .76]]) {
		const glow = art.createRadialGradient(x, y - 30, 0, x, y - 30, 190 * size);
		glow.addColorStop(0, "rgb(255 222 150 / .6)"); glow.addColorStop(1, "rgb(255 222 150 / 0)");
		art.fillStyle = glow; art.fillRect(x - 200, y - 230, 400, 400);
		art.beginPath(); art.moveTo(x - 92 * size, y); art.quadraticCurveTo(x - 30 * size, y - 58 * size, x, y - 128 * size);
		art.quadraticCurveTo(x + 30 * size, y - 58 * size, x + 92 * size, y); art.closePath();
		art.fillStyle = fade(x - 92 * size, 0, x + 92 * size, 0, [0, "#fff3d9"], [.5, "#f6dcae"], [1, "#c99a72"]); art.fill();
		art.beginPath(); art.moveTo(x - 24 * size, y); art.quadraticCurveTo(x - 8 * size, y - 40 * size, x, y - 82 * size); art.quadraticCurveTo(x + 8 * size, y - 40 * size, x + 24 * size, y);
		art.fillStyle = "#e88f35"; art.fill();
	}
	art.restore();

	const side = (x, w = 0) => arabic ? wide - x - w : x;
	const box = (x, y, w, h, r, fill) => {
		art.beginPath(); art.roundRect(side(x, w), y, w, h, r); art.fillStyle = fill; art.fill();
	};
	const text = (key, x, y, size, weight, fill, align = "start", face = "system-ui, -apple-system") => {
		art.direction = arabic ? "rtl" : "ltr"; art.textAlign = align; art.fillStyle = fill;
		art.font = `${weight} ${size}px ${face}, sans-serif`;
		art.fillText(words[key], side(x), y);
	};
	text("brand", 110, 126, 50, 800, "#fff", "start", "Rubik");
	[["one", 1390], ["two", 1590], ["three", 1840]].forEach(([key, x]) => text(key, x, 122, 31, 500, "#fff"));
	text("title", 110, 350, arabic ? 124 : 104, 800, "#fff", "start", "Rubik");
	text("line", 110, 434, 38, 450, "rgb(255 255 255 / .88)");

	art.shadowColor = "rgb(45 18 12 / .38)"; art.shadowBlur = 60; art.shadowOffsetY = 24;
	box(110, 560, 1340, 168, 28, "#fff");
	art.shadowColor = "transparent"; art.shadowBlur = art.shadowOffsetY = 0;
	[["where", "place", 156], ["from", "fromDay", 416], ["to", "toDay", 700], ["guests", "count", 984]].forEach(([name, value, x], i) => {
		if (i) box(x - 40, 596, 2, 96, 0, "#e4ddd3");
		text(name, x, 628, 27, 450, "#7b716a");
		text(value, x, 680, 36, 650, "#1f2a30");
	});
	/* The mistake: this belongs at 588. */
	box(1196, 648, 226, 112, 20, "#123f52");
	text("search", 1309, 716, 38, 650, "#fff", "center");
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
function show() { pen.drawImage(sheet, 0, 0); strokes.forEach(ink); }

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
	const x = 1309 + (140 + i * .4) * Math.cos(turn);
	return [arabic ? canvas.width - x : x, 704 + (94 + i * .35) * Math.sin(turn)];
}));
drawSample();
show();
/* The headline in the sample waits for its typeface. */
document.fonts.load("800 40px Rubik", words.title).then(() => { drawSample(); show(); }).catch(() => {});
addEventListener("resize", show);
