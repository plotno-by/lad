/**
 * Crosses of the way into the Mac: the screen, the windows, the files, the disk and the chip.
 *
 * The way repeats after LENGTH cells, so the last moment is the same as the first one.
 */
import { MARK } from "@/lib/mark";

/** Threads in the order of the colors of the picture. */
export const DIVE_THREADS = [
  "outline",
  "dark",
  "middle",
  "light",
  "dust",
] as const;

/** Number of cells after which the way repeats. */
export const LENGTH = 260;

/** Cross in space. The camera flies to smaller z. */
interface Cross {
  x: number;
  y: number;
  z: number;
  thread: (typeof DIVE_THREADS)[number];
  /** How far the cross steps aside to let the camera through. */
  opening?: number;
}

type Thread = Cross["thread"];

/** Returns a number from 0 to 1 that is always the same for a cell. */
function noise(x: number, y: number): number {
  const value = Math.sin(x * 127.1 + y * 311.7) * 43758.5453;
  return value - Math.floor(value);
}

/** Returns the numbers from the first to the last one. */
function range(first: number, last: number, step = 1): number[] {
  return Array.from(
    { length: Math.floor((last - first) / step) + 1 },
    (_, index) => first + index * step,
  );
}

/** Returns the border of a rectangle around a center. */
function frame(
  center: { x: number; y: number; z: number },
  width: number,
  height: number,
  thread: Thread,
): Cross[] {
  const [right, top] = [width / 2, height / 2];
  const row = range(-right, right);
  const column = range(-top + 1, top - 1);
  return [
    ...row.flatMap((x) => [top, -top].map((y) => ({ x, y }))),
    ...column.flatMap((y) => [right, -right].map((x) => ({ x, y }))),
  ].map(({ x, y }) => ({
    x: center.x + x,
    y: center.y + y,
    z: center.z,
    thread,
  }));
}

/** Returns the thread of a cell in the ornament of the product, or nothing. */
function findThread(x: number, y: number): Thread | undefined {
  for (const shift of [0, 6]) {
    const [dx, dy] = [x - shift, y - shift].map(
      (value) => value - Math.round(value / 12) * 12,
    );
    if (Math.abs(dx) + Math.abs(dy) <= 5) {
      if (MARK[dy + 5][dx + 5] !== "X") {
        return undefined;
      }
      if (dx === 0 && dy === 0) {
        return "light";
      }
      return shift ? "middle" : "dark";
    }
  }
  return undefined;
}

/** Laptop with the ornament on its screen, which opens in front of the camera. */
function drawMac(z: number): Cross[] {
  const crosses: Cross[] = [
    ...frame({ x: 0, y: 2, z }, 46, 30, "outline"),
    ...frame({ x: 0, y: 2, z: z - 1 }, 48, 32, "outline"),
  ];
  for (const y of range(-11, 15)) {
    for (const x of range(-21, 21)) {
      const thread = findThread(x, y - 2);
      if (thread && Math.hypot(x, y) > 1) {
        crosses.push({ x, y, z, thread, opening: 1 });
      }
    }
  }
  for (const depth of range(0, 26)) {
    for (const x of range(-24, 24)) {
      const isEdge = depth === 0 || depth === 26 || Math.abs(x) === 24;
      const isKey =
        depth > 2 && depth < 14 && depth % 3 !== 2 && (x + 24) % 4 !== 0;
      const isPad =
        depth > 15 &&
        depth < 25 &&
        Math.abs(x) <= 8 &&
        (depth === 16 || depth === 24 || Math.abs(x) === 8);
      if (isEdge || isKey || isPad) {
        crosses.push({
          x,
          y: -15,
          z: z + depth,
          thread: isKey ? "dust" : "outline",
        });
      }
    }
  }
  return crosses;
}

/** Windows of programs. */
function drawWindows(z: number): Cross[] {
  return [
    { x: -21, y: 9, z, width: 26, height: 18 },
    { x: 20, y: 11, z: z - 12, width: 24, height: 16 },
    { x: 17, y: -12, z: z - 24, width: 28, height: 18 },
    { x: -19, y: -12, z: z - 34, width: 24, height: 16 },
  ].flatMap(({ width, height, ...center }, index) => {
    const [left, top] = [center.x - width / 2, center.y + height / 2];
    return [
      ...frame(center, width, height, index % 2 ? "dark" : "middle"),
      ...range(1, width - 1).map((x) => ({
        x: left + x,
        y: top - 3,
        z: center.z,
        thread: "outline" as const,
      })),
      ...[2, 4, 6].map((x) => ({
        x: left + x,
        y: top - 1.5,
        z: center.z,
        thread: "light" as const,
      })),
      ...range(5, height - 2, 2).flatMap((row) =>
        range(3, 6 + Math.floor(noise(row, index) * (width - 9))).map((x) => ({
          x: left + x,
          y: top - row,
          z: center.z,
          thread: "dust" as const,
        })),
      ),
    ];
  });
}

/** Files as boxes of different sizes. */
function drawFiles(z: number): Cross[] {
  return range(0, 10).flatMap((index) => {
    const angle = index * 2.4;
    const distance = 19 + noise(index, 3) * 9;
    const side = 6 + Math.floor(noise(index, 5) * 7);
    const [left, bottom, near] = [
      Math.cos(angle) * distance - side / 2,
      Math.sin(angle) * distance * 0.8 - side / 2,
      z - index * 5,
    ];
    const thread = (["middle", "dark", "middle", "dust"] as const)[index % 4];
    const crosses: Cross[] = [];
    for (const x of range(0, side)) {
      for (const y of range(0, side)) {
        for (const depth of range(0, side)) {
          const isFront = depth === 0;
          const edges = [x, y, depth].filter(
            (value) => value === 0 || value === side,
          ).length;
          if (isFront || edges >= 2) {
            crosses.push({
              x: left + x,
              y: bottom + y,
              z: near - depth,
              thread: edges >= 2 ? "outline" : thread,
            });
          }
        }
      }
    }
    return crosses;
  });
}

/** Disk as a cloth that opens in front of the camera. */
function drawDisk(z: number): Cross[] {
  return range(-34, 34).flatMap((y) =>
    range(-52, 52).flatMap((x) => {
      const thread = findThread(x, y);
      const isWorn = Math.hypot(x, y * 1.4) > 40 + noise(x, y) * 14;
      return thread && !isWorn && Math.hypot(x, y) > 1
        ? [
            {
              x,
              y,
              z: z + Math.sin(x / 9) * 2,
              thread: thread === "dark" ? "dust" : thread,
              opening: 1,
            },
          ]
        : [];
    }),
  );
}

/** Chip with its wires. */
function drawChip(z: number): Cross[] {
  const center = { x: 0, y: 0, z };
  const crosses: Cross[] = [
    ...frame(center, 26, 26, "outline"),
    ...frame({ ...center, z: z - 1 }, 24, 24, "outline"),
    ...frame({ ...center, z: z - 1 }, 18, 18, "middle"),
  ];
  for (const place of range(-10, 10, 4)) {
    const bend = 17 + Math.abs(place) / 2;
    const slope = place < 0 ? -1 : 1;
    for (const step of range(14, 46)) {
      const side = place + slope * Math.min(Math.max(step - bend, 0), 9);
      const thread = (step + place) % 9 === 0 ? "light" : "middle";
      crosses.push(
        { x: step, y: side, z, thread },
        { x: -step, y: side, z, thread },
        { x: side, y: step, z, thread },
        { x: side, y: -step, z, thread },
      );
    }
  }
  return crosses;
}

/** Loose crosses around the whole way. */
function drawDust(): Cross[] {
  return range(0, 899).map((index) => {
    const angle = noise(index, 11) * Math.PI * 2;
    const distance = 24 + noise(index, 12) * 34;
    return {
      x: Math.cos(angle) * distance,
      y: Math.sin(angle) * distance * 0.8,
      z: -noise(index, 13) * LENGTH,
      thread: index % 6 === 0 ? "middle" : "dust",
    };
  });
}

/** Returns all crosses of the way. */
export function drawDive(): Cross[] {
  return [
    ...drawMac(0),
    ...drawWindows(-46),
    ...drawFiles(-94),
    ...drawDisk(-160),
    ...drawChip(-194),
    ...drawDust(),
  ];
}
