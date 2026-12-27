/**
 * @see https://developer.mozilla.org/en-US/docs/Web/SVG/Reference/Element/path
 */
import { drawPattern, THREAD } from "@/lib/stitches";

/** Properties of the picture. */
interface StitchesProps {
  /** Pattern: a letter is a cross, a dot is an empty cell. */
  rows: readonly string[];
  /** Classes of the colors by the letters of the pattern. */
  colors: Record<string, string>;
  className: string;
}

/** Decorative picture made of cross-stitches. */
export function Stitches({ rows, colors, className }: StitchesProps) {
  return (
    <svg
      viewBox={`-0.5 -0.5 ${rows[0].length} ${rows.length}`}
      className={`fill-none ${className}`}
      strokeWidth={THREAD}
      strokeLinecap="round"
      aria-hidden
    >
      {Object.entries(colors).map(([letter, color]) => (
        <path key={letter} d={drawPattern(rows, letter)} className={color} />
      ))}
    </svg>
  );
}
