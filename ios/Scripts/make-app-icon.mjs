// Draws Sprout's app icon and start screen logo as PNG files, using only what Node.js includes.
// Run from the main folder: node ios/Scripts/make-app-icon.mjs
import { deflateSync } from "node:zlib";
import { mkdirSync, writeFileSync } from "node:fs";

const SIZE = 1024;
const SAMPLES = 3;
const assets = "ios/Sprout/Assets.xcassets";

const crcTable = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});
function crc32(buf) {
  let c = 0xffffffff;
  for (const b of buf) c = crcTable[(c ^ b) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
  const out = Buffer.alloc(12 + data.length);
  out.writeUInt32BE(data.length, 0);
  out.write(type, 4, "ascii");
  data.copy(out, 8);
  out.writeUInt32BE(crc32(out.subarray(4, 8 + data.length)), 8 + data.length);
  return out;
}
function png(rgb) {
  const header = Buffer.alloc(13);
  header.writeUInt32BE(SIZE, 0);
  header.writeUInt32BE(SIZE, 4);
  header[8] = 8; // bit depth
  header[9] = 2; // RGB, no transparency (app icons must be opaque)
  const raw = Buffer.alloc((SIZE * 3 + 1) * SIZE);
  for (let y = 0; y < SIZE; y++) {
    rgb.copy(raw, y * (SIZE * 3 + 1) + 1, y * SIZE * 3, (y + 1) * SIZE * 3);
  }
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", header),
    chunk("IDAT", deflateSync(raw, { level: 9 })),
    chunk("IEND", Buffer.alloc(0)),
  ]);
}

// A leaf is an ellipse tilted away from the stem; the sprout is two mirrored leaves and a stem.
function inLeaf(x, y, side) {
  const angle = (side * 40 * Math.PI) / 180;
  const dx = x - (512 + side * 135);
  const dy = y - 470;
  const along = dx * Math.sin(angle) - dy * Math.cos(angle);
  const across = dx * Math.cos(angle) + dy * Math.sin(angle);
  return (along / 190) ** 2 + (across / 85) ** 2 <= 1;
}
function inStem(x, y) {
  if (y < 560 || y > 800 || Math.abs(x - 512) > 22) return false;
  return y <= 778 || Math.hypot(x - 512, y - 778) <= 22;
}
const inSprout = (x, y) => inStem(x, y) || inLeaf(x, y, -1) || inLeaf(x, y, 1);

function draw(background, sprout) {
  const rgb = Buffer.alloc(SIZE * SIZE * 3);
  for (let y = 0; y < SIZE; y++) {
    for (let x = 0; x < SIZE; x++) {
      let hits = 0;
      for (let sy = 0; sy < SAMPLES; sy++)
        for (let sx = 0; sx < SAMPLES; sx++)
          if (inSprout(x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES)) hits++;
      const t = hits / (SAMPLES * SAMPLES);
      for (let i = 0; i < 3; i++) {
        rgb[(y * SIZE + x) * 3 + i] = Math.round(background[i] * (1 - t) + sprout[i] * t);
      }
    }
  }
  return png(rgb);
}

const mint = [150, 235, 190];
const images = {
  "AppIcon.appiconset": {
    "icon-light.png": draw([30, 90, 200], mint), // knowledge blue
    "icon-dark.png": draw([10, 20, 50], mint), // deep navy
    "icon-tinted.png": draw([0, 0, 0], [255, 255, 255]), // iOS applies its own tint
  },
  "Logo.imageset": { "logo.png": draw([30, 90, 200], mint) },
};
for (const [folder, files] of Object.entries(images)) {
  mkdirSync(`${assets}/${folder}`, { recursive: true });
  for (const [name, data] of Object.entries(files)) writeFileSync(`${assets}/${folder}/${name}`, data);
}

const json = (value) => JSON.stringify(value, null, 2) + "\n";
const info = { author: "xcode", version: 1 };
const icon = (filename, appearance) => ({
  ...(appearance && { appearances: [{ appearance: "luminosity", value: appearance }] }),
  filename,
  idiom: "universal",
  platform: "ios",
  size: "1024x1024",
});
writeFileSync(`${assets}/Contents.json`, json({ info }));
writeFileSync(
  `${assets}/AppIcon.appiconset/Contents.json`,
  json({
    images: [icon("icon-light.png"), icon("icon-dark.png", "dark"), icon("icon-tinted.png", "tinted")],
    info,
  }),
);
writeFileSync(
  `${assets}/Logo.imageset/Contents.json`,
  json({ images: [{ filename: "logo.png", idiom: "universal" }], info }),
);
