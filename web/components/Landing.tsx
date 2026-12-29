/**
 * @see https://tailwindcss.com/docs/responsive-design
 * @see https://tailwindcss.com/docs/grid-template-columns
 */
import { AppWindow } from "@/components/AppWindow";
import { Footer } from "@/components/Footer";
import { Illustration } from "@/components/Illustration";
import { SiteHeader } from "@/components/SiteHeader";
import { type Texts, TEXTS } from "@/content/texts";
import { DOWNLOAD_URL } from "@/lib/links";
import type { Locale } from "@/lib/locales";

/** Styles of a row: a third for the title, two thirds for the content. */
const ROW = "grid gap-x-12 gap-y-6 md:grid-cols-3";

/** Short texts with their titles in two columns. */
function Items({ items }: { items: Texts["cleaning"]["items"] }) {
  return (
    <dl className="grid content-start gap-x-12 gap-y-6 sm:grid-cols-2">
      {items.map(({ title, text }) => (
        <div key={title}>
          <dt className="font-semibold">{title}</dt>
          <dd className="mt-1 text-base text-pretty text-muted">{text}</dd>
        </div>
      ))}
    </dl>
  );
}

/** Properties of the page. */
interface LandingProps {
  locale: Locale;
  /** Returns the address of a file with the hash of its contents. */
  asset: (path: string) => string;
}

/** Page about the product. */
export function Landing({ locale, asset }: LandingProps) {
  const { headline, lead, download, requirements, picture, cleaning, topics } =
    TEXTS[locale];
  return (
    <div className="flex min-h-svh flex-col overflow-x-clip pt-6">
      <div className="relative z-10 mx-auto w-full max-w-page px-gutter">
        <SiteHeader locale={locale} />
      </div>
      <main className="flex-1">
        <section className="relative z-10 mx-auto w-full max-w-page px-gutter pt-16">
          <h1 className="max-w-xl text-4xl leading-tight text-balance sm:text-5xl sm:leading-tight">
            {headline}
          </h1>
          <p className="mt-4 max-w-xl text-xl text-pretty">{lead}</p>
          <div className="mt-8 flex flex-wrap items-center gap-x-4 gap-y-3">
            <a
              href={DOWNLOAD_URL}
              className="ui-button ui-button-brand ui-page-size max-md:hidden"
            >
              {download}
            </a>
            <p className="text-sm text-muted">{requirements}</p>
          </div>
        </section>
        <div className="relative mt-24">
          <div className="ornament" />
          <div className="relative mx-auto max-w-page px-gutter">
            <AppWindow locale={locale} label={picture} asset={asset} />
          </div>
        </div>
        <div className="mx-auto w-full max-w-page px-gutter py-16 md:pt-24">
          <section className={`${ROW} pb-16`}>
            <Illustration name="broom" className="w-48 md:w-full md:max-w-64" />
            <div className="md:col-span-2">
              <h2 className="text-3xl text-balance">{cleaning.title}</h2>
              <p className="mt-2 mb-8 text-xl text-pretty">{cleaning.text}</p>
              <Items items={cleaning.items} />
            </div>
          </section>
          {topics.map(({ illustration, title, items }) => (
            <section
              key={illustration}
              className={`${ROW} border-t border-brand-line py-10 last:pb-0`}
            >
              <div className="flex items-center gap-5 md:flex-col md:items-start md:gap-4">
                <Illustration
                  name={illustration}
                  className="size-16 shrink-0"
                />
                <h2 className="text-2xl">{title}</h2>
              </div>
              <div className="md:col-span-2">
                <Items items={items} />
              </div>
            </section>
          ))}
        </div>
      </main>
      <div className="mx-auto w-full max-w-page px-gutter pb-6">
        <Footer locale={locale} />
      </div>
    </div>
  );
}
