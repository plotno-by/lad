import {
  LOCALE_NAMES,
  LOCALES,
  type Locale,
  type LocalePaths,
} from "@/lib/locales";
import { LANGUAGE_LINK, TOUCH_AREA } from "@/lib/styles";

/** Properties of the switcher. */
interface LanguageSwitcherProps {
  current: Locale;
  label: string;
  paths?: LocalePaths;
}

/** Links to the page in each language. */
export function LanguageSwitcher({
  current,
  label,
  paths = LOCALES,
}: LanguageSwitcherProps) {
  return (
    <nav aria-label={label} className="flex justify-end gap-3">
      {LOCALE_NAMES.map((locale) => (
        <a
          key={locale}
          href={paths[locale]}
          hrefLang={locale}
          aria-current={locale === current ? "page" : undefined}
          className={`${TOUCH_AREA} ${LANGUAGE_LINK}`}
        >
          {locale}
        </a>
      ))}
    </nav>
  );
}
