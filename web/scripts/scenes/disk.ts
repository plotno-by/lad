import { fillBox } from "@/scripts/scenes/shapes";
import type { Scene, Stitch, Thread } from "@/scripts/stage";

/** Group of files in the disk. */
interface Block {
  x: number;
  y: number;
  width: number;
  height: number;
  thread: Thread;
  /** Seconds since the block was marked for removal. */
  marked?: number;
}

/** Left column and lowest row inside the disk. */
const LEFT = 5;
const BOTTOM = 23;

/** Walls and floor of the disk. */
const DISK: Stitch[] = [
  ...fillBox(LEFT - 2, 3, 1, 21, "outline"),
  ...fillBox(LEFT + 27, 3, 1, 21, "outline"),
  ...fillBox(LEFT - 1, 24, 28, 1, "outline"),
];

/** Returns a full disk that hangs above its place. */
function fillDisk(): Block[] {
  const blocks: Block[] = [
    { x: 0, y: 17, width: 14, height: 6, thread: "middle" },
    { x: 15, y: 17, width: 11, height: 6, thread: "dark" },
    { x: 0, y: 12, width: 8, height: 4, thread: "dark" },
    { x: 9, y: 12, width: 17, height: 4, thread: "middle" },
    { x: 0, y: 5, width: 16, height: 6, thread: "middle" },
    { x: 17, y: 6, width: 9, height: 5, thread: "dark" },
  ];
  return blocks.map((block, index) => ({
    ...block,
    y: block.y - 24 - index * 3,
  }));
}

/** Files on the disk: a marked block leaves, the others take its place. */
export function createDisk(): Scene {
  let blocks = fillDisk();
  let speeds = blocks.map(() => 0);
  let time = 0;
  let empty = 0;
  const mark = (index: number) => {
    blocks[index].marked ??= 0;
  };
  const findBlock = (x: number, y: number) =>
    blocks.findIndex(
      (block) =>
        block.marked === undefined &&
        x >= block.x + LEFT - 0.5 &&
        x < block.x + LEFT + block.width &&
        y >= block.y + 0.5 &&
        y < block.y + block.height + 0.5,
    );
  return {
    getCursor: ({ x, y }) => (findBlock(x, y) >= 0 ? "pointer" : ""),
    duration: 4.9,
    still: 2.1,
    step(seconds, pointer) {
      const before = time;
      time += seconds;
      for (const [moment, index] of [
        [1.6, 0],
        [2.9, 3],
      ]) {
        if (!pointer && before < moment && time >= moment) {
          mark(index);
        }
      }
      const isGone = ({ marked }: Block) =>
        marked !== undefined && marked > 0.6;
      blocks.forEach((block, index) => {
        if (block.marked !== undefined) {
          block.marked += seconds;
          return;
        }
        const floor = blocks.reduce((level, other) => {
          const isUnder =
            other !== block &&
            !isGone(other) &&
            other.y > block.y &&
            other.x < block.x + block.width &&
            block.x < other.x + other.width;
          return isUnder ? Math.min(level, other.y - 1) : level;
        }, BOTTOM);
        speeds[index] += 0.03;
        block.y += speeds[index];
        if (block.y + block.height > floor) {
          block.y = floor - block.height;
          speeds[index] = 0;
        }
      });
      empty = blocks.every(isGone) ? empty + seconds : 0;
      if (empty > 0.7) {
        blocks = fillDisk();
        speeds = blocks.map(() => 0);
      }
      return [
        ...DISK,
        ...blocks.flatMap((block) => {
          const away = Math.max((block.marked ?? 0) - 0.6, 0);
          const isUnder =
            pointer &&
            pointer.x >= block.x + LEFT - 0.5 &&
            pointer.x < block.x + LEFT + block.width &&
            pointer.y >= block.y + 0.5 &&
            pointer.y < block.y + block.height + 0.5;
          const thread =
            block.marked !== undefined || isUnder ? "light" : block.thread;
          return fillBox(
            block.x + LEFT,
            block.y + 1 - away * 26,
            block.width,
            block.height,
            thread,
          ).map((stitch) => ({ ...stitch, size: Math.max(1 - away * 2, 0) }));
        }),
      ];
    },
    press({ x, y }) {
      const index = findBlock(x, y);
      if (index >= 0) {
        mark(index);
      }
    },
  };
}
