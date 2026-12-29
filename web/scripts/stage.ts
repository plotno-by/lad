/**
 * Canvas on which crosses move as springs.
 *
 * @see https://github.com/T0M13/dotrift
 * @see https://github.com/russellsamora/scrollama
 * @see https://developer.mozilla.org/en-US/docs/Web/API/Canvas_API/Tutorial/Optimizing_canvas
 */

/** Threads: the names of the CSS variables with their colors. */
export const THREADS = [
  "dark",
  "middle",
  "light",
  "outline",
  "dust",
  "danger",
] as const;

/** Name of a thread. */
export type Thread = (typeof THREADS)[number];

/** Place where a cross should be, in cells. */
export interface Stitch {
  x: number;
  y: number;
  thread: Thread;
  /** Size from 0 to 1, 1 by default. */
  size?: number;
}

/** Position in cells. */
export interface Point {
  x: number;
  y: number;
}

/** Picture that shows what a function of the app does. */
export interface Scene {
  /** Seconds that the scene plays by itself. */
  duration: number;
  /** Second at which the scene is the clearest without motion. */
  still: number;
  /**
   * Returns the crosses of the next moment.
   *
   * - pointer is the place of the mouse or of the finger, if it is over the scene
   */
  step: (seconds: number, pointer: Point | undefined) => Stitch[];
  /** Returns the cursor that shows what the pointer can do here. */
  getCursor?: (point: Point) => string;
  /** Answers to a press. */
  press?: (point: Point) => void;
}

/** Cross on its way. */
interface Mover extends Stitch {
  speedX: number;
  speedY: number;
  size: number;
}

/** Number of columns and rows of a stage. */
export const COLUMNS = 36;
export const ROWS = 26;

/** Length of one step of the simulation in seconds. */
const STEP = 1 / 60;

/** Force that pulls a cross to its place and the part of its speed that a step keeps. */
const PULL = 0.12;
const KEEP = 0.68;

/** Half of a cross and the width of its thread, in cells, as in lib/stitches.ts. */
const ARM = 0.32;
const THREAD = 0.29;

/** Returns a picture of a cross of each thread. */
export function drawSprites(
  element: Element,
  cell: number,
): Record<Thread, HTMLCanvasElement> {
  const styles = getComputedStyle(element);
  return Object.fromEntries(
    THREADS.map((thread) => {
      const sprite = document.createElement("canvas");
      sprite.width = sprite.height = Math.ceil(cell);
      const context = sprite.getContext("2d")!;
      const [start, end] = [cell * (0.5 - ARM), cell * (0.5 + ARM)];
      context.strokeStyle = styles.getPropertyValue(`--thread-${thread}`);
      context.lineWidth = cell * THREAD;
      context.lineCap = "round";
      context.beginPath();
      context.moveTo(start, start);
      context.lineTo(end, end);
      context.moveTo(end, start);
      context.lineTo(start, end);
      context.stroke();
      return [thread, sprite];
    }),
  ) as Record<Thread, HTMLCanvasElement>;
}

/**
 * Shows a scene on a canvas.
 *
 * - plays it once when it comes into view, then only answers to the pointer
 * - draws one still picture for people who asked for less motion
 */
export class Stage {
  private context: CanvasRenderingContext2D;
  private sprites?: Record<Thread, HTMLCanvasElement>;
  private cell = 0;
  private movers: Mover[] = [];
  private scene: Scene;
  private pointer?: Point;
  private left = 0;
  private frame = 0;
  private last = 0;
  private rest = 0;

  constructor(
    private canvas: HTMLCanvasElement,
    private create: () => Scene,
    private isStill: boolean,
  ) {
    this.context = canvas.getContext("2d")!;
    this.scene = create();
    new ResizeObserver(() => this.resize()).observe(canvas);
    if (isStill) {
      this.settle();
      return;
    }
    canvas.addEventListener("pointermove", (event) => {
      this.pointer = this.locate(event);
      canvas.style.cursor = this.scene.getCursor?.(this.pointer) ?? "";
      this.play(1.5);
    });
    canvas.addEventListener("pointerleave", () => {
      this.pointer = undefined;
      this.play(this.scene.duration);
    });
    canvas.addEventListener("pointerdown", (event) => {
      this.scene.press?.(this.locate(event));
      this.play(this.scene.duration);
    });
  }

  /** Starts the scene from its beginning. */
  restart(create = this.create) {
    this.create = create;
    this.scene = create();
    if (this.isStill) {
      this.settle();
      this.draw();
    } else {
      this.play(this.scene.duration);
    }
  }

  /** Continues the scene from the place where it stopped. */
  resume() {
    if (this.left > 0) {
      this.play(0);
    }
  }

  /** Stops the scene. */
  pause() {
    this.pointer = undefined;
    cancelAnimationFrame(this.frame);
    this.frame = 0;
  }

  /** Moves the scene to its clearest moment at once. */
  private settle() {
    for (let time = 0; time < this.scene.still; time += STEP) {
      this.advance();
    }
  }

  /** Keeps the scene going for at least the given time. */
  private play(seconds: number) {
    this.left = Math.max(this.left, seconds);
    if (!this.frame) {
      this.last = performance.now();
      this.frame = requestAnimationFrame(this.tick);
    }
  }

  private tick = (now: number) => {
    this.rest += Math.min((now - this.last) / 1000, 0.05);
    this.last = now;
    while (this.rest >= STEP) {
      this.advance();
      this.rest -= STEP;
      this.left -= STEP;
    }
    this.draw();
    this.frame =
      this.left > 0 || this.pointer ? requestAnimationFrame(this.tick) : 0;
  };

  /** Moves every cross towards its place. */
  private advance() {
    const stitches = this.scene.step(STEP, this.pointer);
    for (let index = 0; index < stitches.length; index++) {
      const goal = stitches[index];
      const size = goal.size ?? 1;
      const mover = (this.movers[index] ??= {
        ...goal,
        size: 0,
        speedX: 0,
        speedY: 0,
      });
      mover.speedX = (mover.speedX + (goal.x - mover.x) * PULL) * KEEP;
      mover.speedY = (mover.speedY + (goal.y - mover.y) * PULL) * KEEP;
      mover.x += mover.speedX;
      mover.y += mover.speedY;
      mover.size += (size - mover.size) * 0.2;
      mover.thread = goal.thread;
    }
    for (let index = stitches.length; index < this.movers.length; index++) {
      this.movers[index].size *= 0.8;
    }
  }

  private draw() {
    if (!this.sprites) {
      return;
    }
    this.context.clearRect(0, 0, this.canvas.width, this.canvas.height);
    for (const { x, y, thread, size } of this.movers) {
      if (size > 0.05) {
        const side = this.cell * size;
        this.context.drawImage(
          this.sprites[thread],
          (x + 0.5) * this.cell - side / 2,
          (y + 0.5) * this.cell - side / 2,
          side,
          side,
        );
      }
    }
  }

  private resize() {
    const width = this.canvas.clientWidth * devicePixelRatio;
    if (width === 0) {
      return;
    }
    this.cell = width / COLUMNS;
    this.canvas.width = Math.round(width);
    this.canvas.height = Math.round(this.cell * ROWS);
    this.sprites = drawSprites(this.canvas, this.cell);
    this.draw();
  }

  /** Returns the cell under the pointer. */
  private locate(event: PointerEvent): Point {
    const scale = COLUMNS / this.canvas.clientWidth;
    return { x: event.offsetX * scale - 0.5, y: event.offsetY * scale - 0.5 };
  }
}
