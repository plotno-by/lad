import { clamp, noise } from "@/scripts/scenes/shapes";
import type { Scene, Stitch } from "@/scripts/stage";

/** Row of the floor and number of the pieces of junk. */
const FLOOR = 24;
const JUNK = 90;

/** Piece of junk. */
interface Piece extends Stitch {
  speedX: number;
  speedY: number;
}

/** Drops the junk from above, thicker in the middle. */
function dropJunk(): Piece[] {
  return Array.from({ length: JUNK }, (_, index) => {
    const x = Math.round(14 + noise(index, 1) * 19);
    return {
      x,
      y: -2 - noise(index, 2) * 14,
      thread: (["dust", "dust", "dust", "outline"] as const)[index % 4],
      speedX: 0,
      speedY: 0,
      size: 1,
    };
  });
}

/** Returns the crosses of the broom: the stick, the band and the bristles. */
function drawBroom(x: number, lean: number): Stitch[] {
  const stitches: Stitch[] = [];
  for (let row = 0; row < 14; row++) {
    const shift = (14 - row) * lean;
    stitches.push({ x: x + shift, y: row, thread: "outline" });
    stitches.push({ x: x + shift + 1, y: row, thread: "outline" });
  }
  for (let column = -1; column <= 2; column++) {
    stitches.push({ x: x + column, y: 14, thread: "outline" });
    stitches.push({ x: x + column, y: 15, thread: "outline" });
  }
  for (let row = 0; row < 9; row++) {
    const half = 2 + Math.floor(row * 0.6);
    for (let column = -half; column <= half + 1; column++) {
      if ((column + row) % 2 === 0) {
        const shift = -lean * row * 0.7;
        stitches.push({ x: x + column + shift, y: 16 + row, thread: "middle" });
      }
    }
  }
  return stitches;
}

/**
 * Cleaning: the broom sweeps the junk out of the picture.
 *
 * - follows the pointer
 * - drops new junk when everything is swept out and the pointer is still here
 */
export function createSweep(): Scene {
  let junk = dropJunk();
  let time = 0;
  let empty = 0;
  let broom = 8;
  return {
    duration: 4.8,
    still: 2.2,
    getCursor: () => "grab",
    step(seconds, pointer) {
      time += seconds;
      const path = time < 1.3 ? 8 : 8 + 24 * clamp((time - 1.3) / 2.2, 0, 1);
      const goal = pointer
        ? clamp(pointer.x, 8, 28)
        : time > 3.9
          ? 17
          : path + Math.sin(time * 9) * (time > 1.3 && time < 3.5 ? 1.5 : 0);
      const speed = clamp((goal - broom) * 0.16, -1.1, 1.1);
      broom += speed;
      const levels = new Map<number, number>();
      let count = 0;
      for (const piece of junk) {
        if (piece.size === 0) {
          continue;
        }
        const gap = piece.x - broom;
        if (Math.abs(gap) < 7 && piece.y > 15 && gap * speed > 0) {
          piece.speedX += speed * 0.3;
          piece.speedY -= Math.abs(speed) * noise(piece.y, time) * 0.32;
        }
        piece.speedX *= 0.94;
        piece.speedY += 0.035;
        piece.x += piece.speedX;
        piece.y += piece.speedY;
        const column = Math.round(piece.x);
        const level = levels.get(column) ?? 0;
        if (piece.y > FLOOR - level) {
          piece.y = FLOOR - level;
          piece.speedY = 0;
          levels.set(column, level + 1);
        }
        if (piece.x < 0 || piece.x > 35) {
          piece.size = 0;
        } else {
          count++;
        }
      }
      empty = count === 0 ? empty + seconds : 0;
      if (pointer && empty > 0.8) {
        junk = dropJunk();
      }
      return [
        ...drawBroom(broom, clamp(speed * 0.5, -0.4, 0.4) + 0.25),
        ...junk,
      ];
    },
  };
}
