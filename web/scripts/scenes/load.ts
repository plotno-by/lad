import { fillBox, noise } from "@/scripts/scenes/shapes";
import type { Scene, Stitch, Thread } from "@/scripts/stage";

/** Number of processes, width of a column and height of the picture. */
const PROCESSES = 9;
const WIDTH = 3;
const HEIGHT = 24;

/** Processes: one takes more and more, and when it is closed, all become calm. */
export function createLoad(): Scene {
  const heights = Array.from({ length: PROCESSES }, () => 1);
  let greedy = 5;
  let time = 0;
  let closed = Number.POSITIVE_INFINITY;
  const close = () => {
    closed = Math.min(closed, time);
  };
  return {
    duration: 4.8,
    still: 2.5,
    step(seconds, pointer) {
      time += seconds;
      if (!pointer && time > 2.8) {
        close();
      }
      const since = time - closed;
      const hovered = pointer ? Math.floor((pointer.x + 0.5) / 4) : -1;
      if (pointer && since > 2) {
        greedy = (greedy + 4) % PROCESSES;
        time = 0;
        closed = Number.POSITIVE_INFINITY;
      }
      const isBusy = since < 0 || Number.isNaN(since) || closed > time;
      const stitches: Stitch[] = [
        ...fillBox(0, HEIGHT + 1, PROCESSES * 4 - 1, 1, "outline"),
      ];
      heights.forEach((height, index) => {
        const calm = 3 + noise(index, 4) * 4;
        const beat = noise(index, Math.floor(time * 4)) * (isBusy ? 5 : 1.5);
        const goal =
          index === greedy
            ? isBusy
              ? Math.min(6 + time * 9, HEIGHT)
              : 0
            : calm + beat;
        heights[index] += (goal - height) * 0.12;
        const level = Math.round(heights[index]);
        const isMarked =
          index === greedy && (time > 1.9 || !isBusy || hovered === index);
        const thread: Thread = isMarked
          ? "light"
          : index % 2 === 0
            ? "middle"
            : "dark";
        for (let row = 0; row < HEIGHT; row++) {
          for (let column = 0; column < WIDTH; column++) {
            const isShown = row < level;
            stitches.push({
              x: index * 4 + column,
              y: HEIGHT - (isShown ? row : level),
              thread,
              size: isShown ? 1 : 0,
            });
          }
        }
      });
      return stitches;
    },
    getCursor: ({ x }) =>
      Math.floor((x + 0.5) / 4) === greedy ? "pointer" : "",
    press({ x }) {
      if (Math.floor((x + 0.5) / 4) === greedy) {
        close();
      }
    },
  };
}
