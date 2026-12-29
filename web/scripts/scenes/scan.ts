import { MARK } from "@/lib/mark";
import { clamp } from "@/scripts/scenes/shapes";
import { COLUMNS, ROWS, type Scene, type Thread } from "@/scripts/stage";

const BUG = [
  "X...X...X",
  ".X.XXX.X.",
  "..XXXXX..",
  "XXXXXXXXX",
  "..XXXXX..",
  ".XXXXXXX.",
  "X.XXXXX.X",
  "X..XXX..X",
];

/** Cell of the upper left corner of the bug. */
const PLACE = { x: 20, y: 9 };

/** Distance between the marks of one row. */
const DISTANCE = 12;

/** Cell of the cloth. */
interface Cell {
  x: number;
  y: number;
  isBug: boolean;
}

/** Returns the cells of a cloth with the bug among the marks. */
function listCells(): Cell[] {
  const cells: Cell[] = [];
  for (let y = 0; y < ROWS; y++) {
    for (let x = 0; x < COLUMNS; x++) {
      const isBug = BUG[y - PLACE.y]?.[x - PLACE.x] === "X";
      const isMark = [0, DISTANCE / 2].some((shift) => {
        const row = (y + 5 + shift) % DISTANCE;
        const column = (x + 5 + shift) % DISTANCE;
        const isInside = Math.abs(row - 5) + Math.abs(column - 5) <= 5;
        return isInside && MARK[row][column] === "X";
      });
      if (isBug || isMark) {
        cells.push({ x, y, isBug });
      }
    }
  }
  return cells;
}

/** Check for known malware: the line goes over the cloth and finds what hides in it. */
export function createScan(): Scene {
  const cells = listCells();
  let time = 0;
  let line = -1;
  let found = 0;
  return {
    duration: 4.6,
    still: 4.4,
    getCursor: () => "ew-resize",
    step(seconds, pointer) {
      time += seconds;
      line = pointer
        ? line + (pointer.x - line) * 0.25
        : clamp((time - 0.6) * 12, -1, COLUMNS + 2);
      found += ((line > PLACE.x + BUG[0].length ? 1 : 0) - found) * 0.1;
      const shake = found > 0.1 && !pointer ? Math.sin(time * 40) * 0.25 : 0;
      return cells.map(({ x, y, isBug }) => {
        const gap = line - x;
        let thread: Thread = "dust";
        if (Math.abs(gap) < 1) {
          thread = "light";
        } else if (gap > 0) {
          thread = isBug ? "danger" : "middle";
        }
        const isLifted = isBug && gap > 0;
        return {
          x: x + (isLifted && time < 4 ? shake : 0),
          y,
          thread,
          size: gap > 0 && !isBug ? 0.75 : 1,
        };
      });
    },
  };
}
