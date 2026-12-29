import { MARK } from "@/lib/mark";
import { fillPattern, LAPTOP, noise } from "@/scripts/scenes/shapes";
import type { Scene } from "@/scripts/stage";

/** Inside of the screen. */
const INSIDE = { left: 5.5, right: 29.5, top: 3.5, bottom: 19.5 };

/** Second at which the files calm down. */
const CALM = 3.3;

/** Files that run to the edges of the Mac and never leave it. */
export function createData(): Scene {
  const places = fillPattern(MARK, 12, 6, "middle");
  const files = places.map((_, index) => {
    const angle = noise(index, 7) * Math.PI * 2;
    const speed = 0.18 + noise(index, 8) * 0.3;
    return {
      x: 17,
      y: 11,
      speedX: Math.cos(angle) * speed,
      speedY: Math.sin(angle) * speed,
    };
  });
  let time = 0;
  return {
    duration: 4.9,
    still: 5,
    step(seconds, pointer) {
      time += seconds;
      if (pointer) {
        time = 0;
      }
      return [
        ...LAPTOP,
        ...files.map((file, index) => {
          const thread = (["middle", "middle", "dark", "light"] as const)[
            index % 4
          ];
          if (pointer) {
            const [dx, dy] = [pointer.x - file.x, pointer.y - file.y];
            const distance = Math.hypot(dx, dy) + 1;
            file.speedX +=
              (dx / distance) * 0.05 + noise(time, index) * 0.02 - 0.01;
            file.speedY +=
              (dy / distance) * 0.05 + noise(index, time) * 0.02 - 0.01;
            file.speedX *= 0.97;
            file.speedY *= 0.97;
          }
          if (time > CALM) {
            return { ...places[index], thread };
          }
          file.x += file.speedX;
          file.y += file.speedY;
          if (file.x < INSIDE.left || file.x > INSIDE.right) {
            file.x = Math.min(Math.max(file.x, INSIDE.left), INSIDE.right);
            file.speedX *= -1;
          }
          if (file.y < INSIDE.top || file.y > INSIDE.bottom) {
            file.y = Math.min(Math.max(file.y, INSIDE.top), INSIDE.bottom);
            file.speedY *= -1;
          }
          return { x: file.x, y: file.y, thread };
        }),
      ];
    },
  };
}
