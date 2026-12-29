/**
 * @see https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/picture
 */
import type { Locale } from "@/lib/locales";

/** Properties of the picture. */
interface AppWindowProps {
  locale: Locale;
  label: string;
  /** Returns the address of a file with the hash of its contents. */
  asset: (path: string) => string;
}

/**
 * Picture of the window of the app with made-up data.
 *
 * - shows only the open section on a narrow screen, where the whole window would be too small to read
 */
export function AppWindow({ locale, label, asset }: AppWindowProps) {
  return (
    <picture>
      <source
        media="(width < 40rem)"
        srcSet={asset(`/window-small-${locale}.webp`)}
        width={544}
        height={770}
      />
      <img
        src={asset(`/window-${locale}.webp`)}
        alt={label}
        width={1080}
        height={976}
        className="h-auto w-full rounded-panel shadow-2xl shadow-lime-950/20"
      />
    </picture>
  );
}
