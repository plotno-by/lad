/**
 * @see https://developer.mozilla.org/en-US/docs/Web/SVG/Reference/Element/path
 */

/** Half of the size of a cross, in cells of a pattern. */
const ARM = 0.32;

/** Width of a thread, in cells of a pattern. */
export const THREAD = 0.29;

/** Returns the path of a cross with its center in a cell. */
export function drawCross(x: number, y: number): string {
  return `M${(x - ARM).toFixed(2)} ${(y - ARM).toFixed(2)}l.64 .64m0-.64l-.64 .64`;
}

/** Returns the path of the crosses that a letter marks in a pattern. */
export function drawPattern(rows: readonly string[], mark: string): string {
  return rows
    .flatMap((row, y) =>
      [...row].map((cell, x) => (cell === mark ? drawCross(x, y) : "")),
    )
    .join("");
}
