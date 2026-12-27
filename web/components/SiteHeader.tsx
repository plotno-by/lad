import { LanguageSwitcher } from "@/components/LanguageSwitcher";
import { Stitches } from "@/components/Stitches";
import { StudioLink } from "@/components/StudioLink";
import { TEXTS } from "@/content/texts";
import { LOCALES, type Locale, type LocalePaths } from "@/lib/locales";
import { MARK } from "@/lib/mark";

/** Properties of the header. */
interface SiteHeaderProps {
  locale: Locale;
  /** Paths of the current page in each language. */
  paths?: LocalePaths;
}

/** Header with the mark, the name, the stage of the product, the studio and the languages. */
export function SiteHeader({ locale, paths }: SiteHeaderProps) {
  const { stage, languages } = TEXTS[locale];
  return (
    <header className="flex items-center justify-between gap-4 text-base">
      <div className="flex items-center gap-2">
        <a
          href={LOCALES[locale]}
          className="inline-flex h-10 items-center gap-2.5 text-xl font-semibold tracking-tight outline-none focus-visible:rounded-control focus-visible:ring-3 focus-visible:ring-foreground/30 pointer-coarse:h-touch"
        >
          <Stitches
            rows={MARK}
            colors={{ X: "stroke-brand-text" }}
            className="size-8"
          />
          Lad
        </a>
        <span className="rounded-full border border-brand-text px-2 py-0.5 text-xs font-semibold text-brand-text">
          {stage}
        </span>
        <span className="max-xs:hidden">
          <StudioLink locale={locale} />
        </span>
      </div>
      <LanguageSwitcher current={locale} label={languages} paths={paths} />
    </header>
  );
}
