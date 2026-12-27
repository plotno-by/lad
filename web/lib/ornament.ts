/**
 * Draws the embroidery of the first screen: scattered crosses that settle into an ornament.
 *
 * @see https://developer.mozilla.org/en-US/docs/Web/SVG/Reference/Element/path
 * @see https://tailwindcss.com/docs/colors
 */
import { MARK } from "@/lib/mark";
import { drawCross, THREAD } from "@/lib/stitches";

/** Number of columns after which the picture repeats. */
const WIDTH = 240;

/** Number of rows of the picture. */
const HEIGHT = 72;

/** Distance between the centers of two neighboring marks of one row. */
const STEP = 12;

/** Distance from the center of a mark to its corner. */
const RADIUS = 5;

/** Row at which the ornament starts away from the hill. */
const EDGE = 47;

/** Column of the top of the hill, its height and its half-width. */
const HILL = { center: 186, height: 33, width: 24 };

/** Number of rows in which the marks fall apart: away from the hill and more on its top. */
const FADE = { base: 7, hill: 11 };

/** Number of rows above the ornament that the scattered crosses reach. */
const FALL = 30;

/** Colors of the threads. */
const COLORS = {
  dark: "lime-950",
  middle: "lime-700",
  light: "lime-400",
  scattered: "stone-400",
};

/** Name of a thread. */
type Thread = keyof typeof COLORS;

/** Colors of the Tailwind palette from the theme file of the package. */
const PALETTE = await Bun.file(
  Bun.resolveSync("tailwindcss/theme.css", import.meta.dir),
).text();

/** Returns the value of a color of the palette. */
function findColor(name: string): string {
  const value = PALETTE.match(new RegExp(`--color-${name}: ([^;]+);`))?.[1];
  if (!value) {
    throw new Error(`There is no color ${name}`);
  }
  return value;
}

/** Returns a number from 0 to 1 that is always the same for a cell. */
function noise(x: number, y: number): number {
  const value = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return value - Math.floor(value);
}

/** Returns the share of the height of the hill in a column. */
function hill(x: number): number {
  return Math.exp(-(((x - HILL.center) / HILL.width) ** 2) / 2);
}

/** Returns the row at which the ornament starts in a column. */
function edge(x: number): number {
  return EDGE - HILL.height * hill(x);
}

/** Finds the center of the mark that covers a cell, or nothing between the marks. */
function findCenter(x: number, y: number) {
  const middle = WIDTH / 2;
  for (const shift of [0, STEP / 2]) {
    const centerX =
      Math.round((x - middle - shift) / STEP) * STEP + middle + shift;
    const centerY = Math.round((y - shift) / STEP) * STEP + shift;
    if (Math.abs(x - centerX) + Math.abs(y - centerY) <= RADIUS) {
      return { x: centerX, y: centerY, isShifted: shift > 0 };
    }
  }
  return undefined;
}

/**
 * Chooses the thread of a cell.
 *
 * - keeps a cross of a mark the more often, the lower the mark lies
 * - leaves out the marks that the lower edge would cut
 * - scatters crosses above the ornament, fewer with the height
 */
function findThread(x: number, y: number): Thread | undefined {
  const center = findCenter(x, y);
  if (center && center.y + RADIUS < HEIGHT) {
    const isStitched =
      MARK[y - center.y + RADIUS][x - center.x + RADIUS] === "X";
    const order =
      0.5 +
      (center.y - edge(center.x)) / (FADE.base + FADE.hill * hill(center.x));
    if (isStitched && noise(x, y) < order) {
      if (x === center.x && y === center.y) {
        return "light";
      }
      return center.isShifted ? "middle" : "dark";
    }
  }
  const height = edge(x) + 2 - y;
  if (height < 0) {
    return undefined;
  }
  const density = 0.2 * (1 - height / (FALL * hill(x) + 3));
  return noise(x + 0.5, y) < density ? "scattered" : undefined;
}

/**
 * Returns the picture of the ornament.
 *
 * - chooses the thread of every cell
 * - joins the crosses of one thread into a path
 */
export function drawOrnament(): string {
  const paths: Record<Thread, string> = {
    scattered: "",
    dark: "",
    middle: "",
    light: "",
  };
  for (let y = 0; y < HEIGHT; y++) {
    for (let x = 0; x < WIDTH; x++) {
      const thread = findThread(x, y);
      if (thread) {
        paths[thread] += drawCross(x, y);
      }
    }
  }
  const body = Object.entries(paths)
    .map(
      ([thread, path]) =>
        `<path d="${path}" stroke="${findColor(COLORS[thread as Thread])}"/>`,
    )
    .join("");
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${WIDTH * 8}" height="${HEIGHT * 8}" viewBox="-0.5 -0.5 ${WIDTH} ${HEIGHT}" fill="none" stroke-width="${THREAD}" stroke-linecap="round">${body}</svg>\n`;
}
