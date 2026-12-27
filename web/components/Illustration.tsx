import { Stitches } from "@/components/Stitches";
import { ILLUSTRATIONS, type IllustrationName } from "@/lib/illustrations";

/** Classes of the colors by the letters of the patterns. */
const COLORS = {
  o: "stroke-brand-outline",
  X: "stroke-brand-picture",
  s: "stroke-stone-400",
};

/** Properties of the picture. */
interface IllustrationProps {
  name: IllustrationName;
  className: string;
}

/** Picture of a section. */
export function Illustration({ name, className }: IllustrationProps) {
  return (
    <Stitches
      rows={ILLUSTRATIONS[name]}
      colors={COLORS}
      className={className}
    />
  );
}
