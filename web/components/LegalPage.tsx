/**
 * @see https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Global_Objects/Intl/DateTimeFormat
 */
import { PageFrame } from "@/components/PageFrame";
import { type LegalDocument, legalPaths } from "@/content/legal";
import { TEXTS } from "@/content/texts";
import type { Locale } from "@/lib/locales";

/** Locales in which the dates are written. */
const DATE_LOCALES: Record<Locale, string> = {
  en: "en-GB",
  be: "be-BY",
  ru: "ru-RU",
};

/** Properties of the page. */
interface LegalPageProps {
  locale: Locale;
  slug: string;
  document: LegalDocument;
}

/** Legal document with its title and the day from which it is in force. */
export function LegalPage({ locale, slug, document }: LegalPageProps) {
  const date = new Date(document.date)
    .toLocaleDateString(DATE_LOCALES[locale], {
      dateStyle: "long",
      timeZone: "UTC",
    })
    .replace(/ г\.$/, " года");
  return (
    <PageFrame locale={locale} paths={legalPaths(slug)}>
      <main className="document w-full max-w-text flex-1 py-16 [&_a]:border-b [&_a]:border-foreground/25 [&_a:hover]:border-brand-text">
        <h1>{document.title}</h1>
        <p className="text-muted">{TEXTS[locale].effective(date)}</p>
        {document.body}
      </main>
    </PageFrame>
  );
}
