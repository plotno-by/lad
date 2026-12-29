import type { Stitch, Thread } from "@/scripts/stage";

/** Returns the crosses of a filled rectangle. */
export function fillBox(
  x: number,
  y: number,
  width: number,
  height: number,
  thread: Thread,
): Stitch[] {
  return Array.from({ length: width * height }, (_, index) => ({
    x: x + (index % width),
    y: y + Math.floor(index / width),
    thread,
  }));
}

/** Returns the crosses of a pattern whose letter X marks a cross. */
export function fillPattern(
  rows: readonly string[],
  x: number,
  y: number,
  thread: Thread,
): Stitch[] {
  return rows.flatMap((row, line) =>
    [...row].flatMap((cell, column) =>
      cell === "X" ? [{ x: x + column, y: y + line, thread }] : [],
    ),
  );
}

/** Returns a number from 0 to 1 that is always the same for a cell. */
export function noise(x: number, y: number): number {
  const value = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return value - Math.floor(value);
}

/** Returns a number between two limits. */
export function clamp(value: number, low: number, high: number): number {
  return Math.min(Math.max(value, low), high);
}

/** Outline of a laptop, 36 columns wide. */
export const LAPTOP: Stitch[] = [
  ...fillBox(5, 2, 26, 1, "outline"),
  ...fillBox(4, 3, 1, 18, "outline"),
  ...fillBox(31, 3, 1, 18, "outline"),
  ...fillBox(4, 21, 28, 1, "outline"),
  ...fillBox(1, 23, 34, 1, "outline"),
];
