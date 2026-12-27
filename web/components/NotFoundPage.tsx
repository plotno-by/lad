import { PageFrame } from "@/components/PageFrame";
import { TEXTS } from "@/content/texts";
import { LOCALES, type Locale } from "@/lib/locales";

/** Message that there is no such page, with a button to the home page. */
export function NotFoundPage({ locale }: { locale: Locale }) {
  const { title, text, home } = TEXTS[locale].notFound;
  return (
    <PageFrame locale={locale}>
      <main className="flex max-w-text flex-1 flex-col items-start justify-center py-16">
        <h1 className="text-2xl leading-tight xs:text-3xl sm:text-4xl">
          {title}
        </h1>
        <p className="mt-4 text-xl">{text}</p>
        <a
          href={LOCALES[locale]}
          className="ui-button ui-button-brand ui-page-size mt-8"
        >
          {home}
        </a>
      </main>
    </PageFrame>
  );
}
