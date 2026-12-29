/**
 * @see https://tailwindcss.com/docs/responsive-design
 * @see https://developer.mozilla.org/en-US/docs/Web/API/Canvas_API
 */
import { AppWindow } from "@/components/AppWindow";
import { Footer } from "@/components/Footer";
import { Illustration } from "@/components/Illustration";
import { SiteHeader } from "@/components/SiteHeader";
import { TEXTS } from "@/content/texts";
import { DOWNLOAD_URL } from "@/lib/links";
import type { Locale } from "@/lib/locales";
import { bindTexts } from "@/lib/typography";

/** Properties of the page. */
interface LandingProps {
  locale: Locale;
  /** Returns the address of a file with the hash of its contents. */
  asset: (path: string) => string;
}

/** Page about the product whose pictures show what the functions do. */
export function Landing({ locale, asset }: LandingProps) {
  const {
    headline,
    lead,
    download,
    requirements,
    picture,
    pause,
    play,
    topics,
  } = bindTexts(TEXTS[locale]);
  return (
    <div className="flex min-h-svh flex-col overflow-x-clip">
      <main className="flex-1">
        <div className="relative pt-6">
          <div className="relative z-10 mx-auto w-full max-w-page px-gutter">
            <SiteHeader locale={locale} />
          </div>
          <section className="relative z-10 mx-auto w-full max-w-page px-gutter pt-16 lg:pt-24 lg:pb-48">
            <h1 className="max-w-xl lg:max-w-lg text-4xl leading-tight text-balance sm:text-5xl sm:leading-tight">
              {headline}
            </h1>
            <p className="mt-4 max-w-xl text-xl text-pretty lg:max-w-lg">
              {lead}
            </p>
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
          <canvas
            data-dive
            className="scene dive inset-x-0 top-0 h-72 w-full max-lg:mt-8 sm:h-96 lg:absolute lg:h-full"
            aria-hidden
          />
          <div className="pointer-events-none relative z-20 mx-auto flex max-w-page justify-end px-gutter lg:absolute lg:inset-x-0 lg:bottom-8">
            <button
              type="button"
              data-dive-switch
              data-play={play}
              aria-label={pause}
              title={pause}
              hidden
              className="group ui-button ui-button-icon ui-page-size pointer-events-auto border-brand-line bg-background"
            >
              <svg
                viewBox="0 0 16 16"
                className="size-4 fill-current"
                aria-hidden
              >
                <path
                  d="M4 3h3v10H4zM9 3h3v10H9z"
                  className="group-data-paused:hidden"
                />
                <path
                  d="M5 3l8 5-8 5z"
                  className="hidden group-data-paused:block"
                />
              </svg>
            </button>
          </div>
        </div>
        <div className="relative max-lg:mt-20">
          <div className="ornament" />
          <div className="relative mx-auto max-w-page px-gutter">
            <AppWindow locale={locale} label={picture} asset={asset} />
          </div>
        </div>
        <div className="mx-auto w-full max-w-page px-gutter pt-8 pb-16 md:pt-12">
          {topics.map(({ illustration, title, text, items }) => (
            <section
              key={illustration}
              className="grid items-center gap-x-16 gap-y-8 border-brand-line py-16 not-first:border-t last:pb-0 md:grid-cols-5"
            >
              <div className="md:col-span-2">
                <canvas
                  data-scene={illustration}
                  className="scene aspect-18/13 w-full touch-pan-y"
                  aria-hidden
                />
                <noscript>
                  <Illustration name={illustration} className="w-32" />
                </noscript>
              </div>
              <div className="md:col-span-3">
                <h2 className="text-3xl text-balance">{title}</h2>
                {text && <p className="mt-2 text-xl text-pretty">{text}</p>}
                <dl className="mt-6 grid gap-x-12 gap-y-6 sm:grid-cols-2">
                  {items.map((item) => (
                    <div key={item.title}>
                      <dt className="font-semibold">{item.title}</dt>
                      <dd className="mt-1 text-base text-pretty text-muted">
                        {item.text}
                      </dd>
                    </div>
                  ))}
                </dl>
              </div>
            </section>
          ))}
        </div>
      </main>
      <div className="mx-auto w-full max-w-page px-gutter pb-6">
        <Footer locale={locale} />
      </div>
      <script src={asset("/scenes.js")} defer />
    </div>
  );
}
