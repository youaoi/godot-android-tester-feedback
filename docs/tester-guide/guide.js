// Fills the page from SETTINGS and draws the two example screens.
const $ = selector => document.querySelector(selector);
const problem = text => {
	const box = document.createElement("div");
	box.className = "problem";
	box.textContent = text;
	document.body.append(box);
};

// The screenshot with the circle, `width` pixels wide.
function shot(box, image, width) {
	const height = width * image.naturalHeight / image.naturalWidth;
	const { x, y, width: w, height: h } = SETTINGS.circle;
	const points = [];
	for (let turn = 0; turn <= 1.08; turn += 0.02) {
		const angle = (turn * 360 - 130) * Math.PI / 180;
		const size = 1.04 - turn * 0.08;  // A little uneven, like a finger
		points.push([(x + w / 2 * size * Math.cos(angle)) / 100 * width, (y + h / 2 * size * Math.sin(angle)) / 100 * height]);
	}
	const pen = Math.max(width, height) * 0.011;
	const line = (color, thick) => `<polyline points="${points.join(" ")}" fill="none" stroke="${color}" stroke-width="${thick}" stroke-linecap="round" stroke-linejoin="round"/>`;
	box.innerHTML = `<img src="${image.src}" width="${width}" height="${height}"><svg width="${width}" height="${height}">${line("#fff", pen * 1.7)}${line(SETTINGS.pen, pen)}</svg>`;
	// If the box is lower than the picture, show the part with the circle.
	const top = Math.min(0, Math.max(box.clientHeight - height, box.clientHeight / 2 - y / 100 * height));
	for (const part of box.children) part.style.top = top + "px";
}

// The same arrangement as the add-on's annotator.gd: buttons on the right of a wide screen, below on a tall one.
function drawingScreen(image) {
	const wide = image.naturalWidth > image.naturalHeight;
	const box = $(".draw"), [W, H] = wide ? [956, 424] : [308, 620];
	$("#circle").classList.toggle("side", !wide);
	box.style.width = W + 12 + "px";
	box.style.height = H + 12 + "px";
	const gap = 10, edge = 16, cell = wide ? [180, 56] : [(W - edge * 2 - gap) / 2, 52];
	const put = (name, left, top, width, height, font) => {
		const part = box.querySelector(name);
		Object.assign(part.style, { left: left + "px", top: top + "px", width: width + "px", height: height + "px" });
		for (; font > 11; font--) {  // Long labels get a smaller font.
			part.style.fontSize = font + "px";
			if (part.scrollWidth <= part.clientWidth) break;
		}
		return part;
	};
	const title = wide ? 42 : 38;
	const space = wide ? [W - edge * 2 - cell[0] - gap * 2, H - edge * 2 - title] : [W - edge * 2, H - edge * 2 - title - (cell[1] + gap) * 2];
	const scale = Math.min(space[0] / image.naturalWidth, space[1] / image.naturalHeight);
	const size = [image.naturalWidth * scale, image.naturalHeight * scale];
	put(".title", edge, edge - 4, space[0], title, wide ? 25 : 20);
	shot(put(".shot", edge + (space[0] - size[0]) / 2, edge + title, ...size), image, size[0]);
	const right = W - edge - cell[0], bottom = H - edge - cell[1], font = wide ? 23 : 19;
	put(".undo", wide ? right : edge, wide ? edge : bottom - cell[1] - gap, ...cell, font);
	put(".clear", right, wide ? edge + cell[1] + gap : bottom - cell[1] - gap, ...cell, font);
	put(".cancel", wide ? right : edge, wide ? bottom - cell[1] - gap : bottom, ...cell, font);
	put(".next", right, bottom, ...cell, font + 2);
	put(".ring", right - 11, bottom - 11, cell[0] + 22, cell[1] + 22);
}

document.documentElement.style.setProperty("--accent", SETTINGS.accent);
for (const part of document.querySelectorAll("[data-text]"))
	part.textContent = part.dataset.text.split(".").reduce((value, key) => value[key], SETTINGS);

const image = new Image();
image.onerror = () => problem("Screenshot not found: " + SETTINGS.screenshot);
image.onload = () => {
	drawingScreen(image);
	const box = $(".card .shot");
	shot(box, image, box.clientWidth);
	const bottom = $(".foot").getBoundingClientRect().bottom - document.body.getBoundingClientRect().top;
	if (bottom > 2340 - 40) problem("The text is " + Math.ceil(bottom - 2300) + " px too long. Shorten it.");
};
image.src = SETTINGS.screenshot;
