import type { Locale } from "@/lib/locales";

/** Addresses of the site of the studio in each language. */
const STUDIO_URLS: Record<Locale, string> = {
  en: "https://plotno.by",
  be: "https://plotno.by/be",
  ru: "https://plotno.by/ru",
};

/** Caption with a link to the site of the studio in the same language. */
export function StudioLink({ locale }: { locale: Locale }) {
  return (
    <a
      href={STUDIO_URLS[locale]}
      className="group -mx-3 -mt-2 -mb-3.5 px-3 py-4 text-xs leading-none whitespace-nowrap text-muted outline-none hover:text-foreground focus-visible:rounded-control focus-visible:ring-3 focus-visible:ring-foreground/30"
    >
      by{" "}
      <span className="border-b border-foreground/25 group-hover:border-foreground">
        plotno
      </span>
    </a>
  );
}
