/** Languages of the website with the paths of their home pages. */
export const LOCALES = { en: "/", be: "/be", ru: "/ru" } as const;

/** Language of the website. */
export type Locale = keyof typeof LOCALES;

/** Language of the pages without a language in the address. */
export const DEFAULT_LOCALE: Locale = "en";

/** Paths of one page in each language. */
export type LocalePaths = Record<Locale, string>;

/** All languages in the order of the switcher. */
export const LOCALE_NAMES = Object.keys(LOCALES) as Locale[];

/** Builds the paths of a page in each language from its path in the default language. */
export function localePaths(path: string): LocalePaths {
  return {
    en: path,
    be: `${LOCALES.be}${path}`,
    ru: `${LOCALES.ru}${path}`,
  };
}
