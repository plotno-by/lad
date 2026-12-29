/**
 * Endless flight into the Mac on the first screen.
 *
 * - one draw call: every cross is a point, the video card moves them
 * - the depth of a cross is a remainder, so the end of the way is its beginning
 *
 * @see https://github.com/mrdoob/three.js/blob/dev/examples/webgl_points_waves.html
 * @see https://github.com/ambershen/infinite-tunnel
 * @see https://developer.mozilla.org/en-US/docs/Web/API/WebGL_API/WebGL_best_practices
 */
import { DIVE_THREADS, drawDive, LENGTH } from "@/lib/dive";

/** Seconds of one way. */
const PERIOD = 26;

/** Second at which the Mac is in front of the camera: the flight starts here. */
const START = 22;

/** Limit of the pixels for one point of the screen: more is not visible in motion. */
const MAX_RATIO = 2;

const VERTEX = /* glsl */ `#version 300 es
  in vec3 position;
  in vec3 color;
  in float opening;
  uniform float time;
  uniform vec2 screen;
  uniform vec2 middle;
  uniform vec3 paper;
  out vec3 tint;

  const float TURN = 6.2831853;

  void main() {
    float way = time + 0.012 * sin(TURN * time * 5.0);
    float ahead = mod(-position.z - way * ${LENGTH}.0 + 34.0, ${LENGTH}.0) - 34.0;
    float depth = ahead + 34.0;
    vec2 place = position.xy;

    float near = 1.0 - smoothstep(6.0, 62.0, depth);
    float reach = length(place) + 0.001;
    place += opening * place / reach * near * near * (30.0 - min(reach, 30.0) * 0.55);

    place += 2.2 * vec2(sin(TURN * time), sin(TURN * 2.0 * time) * 0.5);
    float roll = 0.09 * sin(TURN * time + 1.0) * smoothstep(0.0, 120.0, depth);
    place = mat2(cos(roll), -sin(roll), sin(roll), cos(roll)) * place;

    float zoom = 1.3 * min(screen.y, screen.x * 0.75) / depth;
    gl_Position = vec4(place * zoom * 2.0 / screen + middle, depth / ${LENGTH}.0 * 2.0 - 1.0, 1.0);

    float shown = smoothstep(3.0, 16.0, depth) * (1.0 - smoothstep(175.0, 225.0, depth));
    gl_PointSize = max(zoom * shown, 0.0);
    float far = smoothstep(55.0, 215.0, depth) * 0.9;
    float close = (1.0 - smoothstep(12.0, 58.0, depth)) * 0.75;
    tint = mix(color, paper, max(max(far, close), 0.18));
    if (shown < 0.02) gl_Position = vec4(2.0, 2.0, 2.0, 1.0);
  }
`;

const FRAGMENT = /* glsl */ `#version 300 es
  precision mediump float;
  in vec3 tint;
  out vec4 result;

  void main() {
    vec2 cell = abs(gl_PointCoord - 0.5);
    float along = clamp((cell.x + cell.y) * 0.5, 0.0, 0.32);
    float gap = length(cell - along) - 0.145;
    float cover = clamp(0.5 - gap / fwidth(gap), 0.0, 1.0);
    if (cover < 0.05) discard;
    result = vec4(tint, cover);
  }
`;

/** Returns a color of a CSS variable as numbers from 0 to 1. */
function readColor(styles: CSSStyleDeclaration, name: string): number[] {
  const context = document.createElement("canvas").getContext("2d")!;
  context.fillStyle = styles.getPropertyValue(name);
  context.fillRect(0, 0, 1, 1);
  return [...context.getImageData(0, 0, 1, 1).data.slice(0, 3)].map(
    (value) => value / 255,
  );
}

/** Builds the program of the video card. */
function createProgram(gl: WebGL2RenderingContext): WebGLProgram {
  const program = gl.createProgram();
  for (const [type, source] of [
    [gl.VERTEX_SHADER, VERTEX],
    [gl.FRAGMENT_SHADER, FRAGMENT],
  ] as const) {
    const shader = gl.createShader(type)!;
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    gl.attachShader(program, shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    throw new Error(gl.getProgramInfoLog(program) ?? "The program is broken");
  }
  return program;
}

/**
 * Starts the flight on a canvas.
 *
 * - the button stops and starts it
 * - stops while the canvas is out of view, and the browser stops it in a hidden tab
 * - shows one picture to people who asked for less motion
 */
export function startDive(
  canvas: HTMLCanvasElement,
  button: HTMLButtonElement,
  isStill: boolean,
) {
  const gl = canvas.getContext("webgl2", {
    alpha: false,
    antialias: true,
    powerPreference: "low-power",
  });
  if (!gl) {
    canvas.hidden = true;
    return;
  }
  const styles = getComputedStyle(canvas);
  const program = createProgram(gl);
  gl.useProgram(program);

  const colors = Object.fromEntries(
    DIVE_THREADS.map((thread) => [
      thread,
      readColor(styles, `--thread-${thread}`),
    ]),
  );
  const crosses = drawDive();
  const values = crosses.flatMap(({ x, y, z, thread, opening = 0 }) => [
    x,
    y,
    z,
    ...colors[thread],
    opening,
  ]);
  gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer());
  gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(values), gl.STATIC_DRAW);
  for (const [name, size, start] of [
    ["position", 3, 0],
    ["color", 3, 3],
    ["opening", 1, 6],
  ] as const) {
    const place = gl.getAttribLocation(program, name);
    gl.enableVertexAttribArray(place);
    gl.vertexAttribPointer(place, size, gl.FLOAT, false, 28, start * 4);
  }

  const paper = readColor(styles, "--background") as [number, number, number];
  gl.clearColor(...paper, 1);
  gl.enable(gl.DEPTH_TEST);
  gl.enable(gl.SAMPLE_ALPHA_TO_COVERAGE);
  const find = (name: string) => gl.getUniformLocation(program, name);
  gl.uniform3f(find("paper"), ...paper);
  const [time, screen, middle] = ["time", "screen", "middle"].map(find);

  let passed = START;
  const draw = () => {
    gl.uniform1f(time, (passed / PERIOD) % 1);
    gl.clear(gl.COLOR_BUFFER_BIT | gl.DEPTH_BUFFER_BIT);
    gl.drawArrays(gl.POINTS, 0, crosses.length);
  };
  new ResizeObserver(() => {
    const ratio = Math.min(devicePixelRatio, MAX_RATIO);
    canvas.width = Math.round(canvas.clientWidth * ratio);
    canvas.height = Math.round(canvas.clientHeight * ratio);
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.uniform2f(screen, canvas.width, canvas.height);
    gl.uniform2f(
      middle,
      Number(styles.getPropertyValue("--middle-x")),
      Number(styles.getPropertyValue("--middle-y")),
    );
    draw();
  }).observe(canvas);
  if (isStill) {
    return;
  }

  let frame = 0;
  let last = 0;
  let isPaused = false;
  let isVisible = false;
  const tick = (now: number) => {
    passed += Math.min(Math.max(now - last, 0), 100) / 1000;
    last = now;
    draw();
    frame = requestAnimationFrame(tick);
  };
  const update = () => {
    cancelAnimationFrame(frame);
    if (isVisible && !isPaused) {
      last = performance.now();
      frame = requestAnimationFrame(tick);
    }
  };
  new IntersectionObserver(([{ isIntersecting }]) => {
    isVisible = isIntersecting;
    update();
  }).observe(canvas);

  const names = [button.ariaLabel, button.dataset.play!];
  button.hidden = false;
  button.addEventListener("click", () => {
    isPaused = !isPaused;
    button.toggleAttribute("data-paused", isPaused);
    button.ariaLabel = button.title = names[Number(isPaused)]!;
    update();
  });
}
