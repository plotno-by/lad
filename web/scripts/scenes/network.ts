import { clamp, fillBox, fillPattern } from "@/scripts/scenes/shapes";
import type { Scene, Stitch } from "@/scripts/stage";

const GLOBE = [
  "...XXXXX...",
  ".XX..X..XX.",
  ".X..X.X..X.",
  "X...X.X...X",
  "X..X...X..X",
  "XXXXXXXXXXX",
  "X..X...X..X",
  "X...X.X...X",
  ".X..X.X..X.",
  ".XX..X..XX.",
  "...XXXXX...",
];

const MAC = [
  ".XXXXXXX.",
  ".X.....X.",
  ".X.....X.",
  ".X.....X.",
  ".X.....X.",
  ".XXXXXXX.",
  "XXXXXXXXX",
];

/** Columns between the Mac and the globe. */
const START = 10;
const LENGTH = 14;

/** Row of the road. */
const ROAD = 13;

/** Number of the packets on the road. */
const PACKETS = 7;

/** Traffic between the Mac and the internet: with a VPN it goes through a tunnel. */
export function createNetwork(): Scene {
  let time = 0;
  let tunnel = 0;
  let isOn = false;
  let isChosen = false;
  return {
    duration: 4.9,
    still: 4,
    step(seconds) {
      time += seconds;
      if (!isChosen) {
        isOn = time > 1.7;
      }
      tunnel = clamp(tunnel + (isOn ? 1 : -1) * seconds * 1.3, 0, 1);
      const built = tunnel * LENGTH;
      const stitches: Stitch[] = [
        ...fillPattern(MAC, 0, ROAD - 3, "outline"),
        ...fillBox(2, ROAD - 2, 5, 4, tunnel > 0.9 ? "light" : "dust"),
        ...fillPattern(GLOBE, 25, ROAD - 5, "outline"),
      ];
      for (const row of [ROAD - 4, ROAD - 3, ROAD + 3, ROAD + 4]) {
        for (let column = 0; column < LENGTH; column++) {
          const isEven = (row + column) % 2 === 0;
          stitches.push({
            x: START + column,
            y: row,
            thread: isEven ? "middle" : "dark",
            size: column < built ? 1 : 0,
          });
        }
      }
      for (let index = 0; index < PACKETS; index++) {
        const place = ((index / PACKETS + time * 0.32) % 1) * LENGTH;
        const isBack = index % 2 === 1;
        const x = START + (isBack ? LENGTH - 1 - place : place);
        const edge = Math.min(place, LENGTH - place);
        for (const stitch of fillBox(
          x,
          ROAD + (isBack ? 1 : -1),
          2,
          1,
          "dust",
        )) {
          stitches.push({
            ...stitch,
            thread: stitch.x - START < built ? "light" : "dust",
            size: clamp(edge, 0, 1),
          });
        }
      }
      return stitches;
    },
    getCursor: () => "pointer",
    press() {
      isOn = !isOn;
      isChosen = true;
    },
  };
}
