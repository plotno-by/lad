/**
 * Living pictures of the home page.
 *
 * @see https://developer.mozilla.org/en-US/docs/Web/API/Intersection_Observer_API
 */
import { startDive } from "@/scripts/dive";
import { createData } from "@/scripts/scenes/data";
import { createDisk } from "@/scripts/scenes/disk";
import { createLoad } from "@/scripts/scenes/load";
import { createNetwork } from "@/scripts/scenes/network";
import { createScan } from "@/scripts/scenes/scan";
import { createSweep } from "@/scripts/scenes/sweep";
import { type Scene, Stage } from "@/scripts/stage";

/** Scenes by the names of the illustrations that they replace. */
const SCENES: Record<string, () => Scene> = {
  broom: createSweep,
  disk: createDisk,
  gauge: createLoad,
  network: createNetwork,
  shield: createScan,
  code: createData,
};

const isStill = matchMedia("(prefers-reduced-motion: reduce)").matches;

for (const canvas of document.querySelectorAll<HTMLCanvasElement>(
  "[data-scene]",
)) {
  const stage = new Stage(canvas, SCENES[canvas.dataset.scene!], isStill);
  if (!isStill) {
    let isStarted = false;
    new IntersectionObserver(
      ([{ isIntersecting }]) => {
        if (!isIntersecting) {
          stage.pause();
        } else if (isStarted) {
          stage.resume();
        } else {
          isStarted = true;
          stage.restart();
        }
      },
      { threshold: 0.25 },
    ).observe(canvas);
  }
}

const dive = document.querySelector<HTMLCanvasElement>("[data-dive]");
if (dive) {
  startDive(dive, document.querySelector("[data-dive-switch]")!, isStill);
}
