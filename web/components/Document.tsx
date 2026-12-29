/**
 * @see https://ogp.me
 * @see https://developers.google.com/search/docs/specialty/international/localized-versions
 */
import type { ReactNode } from "react";
import { SITE_URL } from "@/lib/links";
import {
  DEFAULT_LOCALE,
  LOCALE_NAMES,
  type Locale,
  type LocalePaths,
} from "@/lib/locales";

/** Properties of the document. */
export interface DocumentProps {
  locale: Locale;
  title: string;
  description: string;
  /** Paths of the page in each language. A page without them is closed to search engines. */
  paths?: LocalePaths;
  /** Returns the address of a file with the hash of its contents. */
  asset: (path: string) => string;
  children: ReactNode;
}

/**
 * HTML document in one language.
 *
 * - sets the canonical address and the addresses in the other languages
 * - fills the preview card
 * - shows the page
 */
export function Document({
  locale,
  title,
  description,
  paths,
  asset,
  children,
}: DocumentProps) {
  const url = paths && new URL(paths[locale], SITE_URL).href;
  return (
    <html lang={locale} data-product="lad" className="antialiased">
      <head>
        <meta charSet="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>{title}</title>
        <meta name="description" content={description} />
        {paths ? (
          <>
            <link rel="canonical" href={url} />
            {LOCALE_NAMES.map((name) => (
              <link
                key={name}
                rel="alternate"
                hrefLang={name}
                href={new URL(paths[name], SITE_URL).href}
              />
            ))}
            <link
              rel="alternate"
              hrefLang="x-default"
              href={new URL(paths[DEFAULT_LOCALE], SITE_URL).href}
            />
            <meta property="og:type" content="website" />
            <meta property="og:site_name" content="Lad" />
            <meta property="og:url" content={url} />
            <meta property="og:title" content={title} />
            <meta property="og:description" content={description} />
            <meta
              property="og:image"
              content={SITE_URL + asset(`/social-${locale}.png`)}
            />
            <meta property="og:image:width" content="1200" />
            <meta property="og:image:height" content="630" />
            <meta name="twitter:card" content="summary_large_image" />
          </>
        ) : (
          <meta name="robots" content="noindex" />
        )}
        <link rel="icon" href={asset("/favicon.ico")} sizes="32x32" />
        <link rel="icon" href={asset("/icon.svg")} type="image/svg+xml" />
        <link rel="apple-touch-icon" href={asset("/apple-icon.png")} />
        <link
          rel="preload"
          href="/fonts/commissioner.woff2"
          as="font"
          type="font/woff2"
          crossOrigin=""
        />
        <link rel="stylesheet" href={asset("/styles.css")} />
      </head>
      <body>
        {children}
        <script type="module" src={asset("/visits.js")} />
      </body>
    </html>
  );
}
