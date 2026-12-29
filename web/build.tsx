/**
 * Builds the static website into the folder "dist".
 *
 * @see https://bun.sh/docs/runtime/shell
 * @see https://bun.sh/docs/runtime/hashing
 * @see https://react.dev/reference/react-dom/server/renderToStaticMarkup
 * @see https://www.sitemaps.org/protocol.html
 */
import { $ } from "bun";
import type { ReactNode } from "react";
import { renderToStaticMarkup } from "react-dom/server";
import { Document, type DocumentProps } from "@/components/Document";
import { Landing } from "@/components/Landing";
import { LegalPage } from "@/components/LegalPage";
import { NotFoundPage } from "@/components/NotFoundPage";
import { LEGAL_DOCUMENTS, legalPaths } from "@/content/legal";
import { TEXTS } from "@/content/texts";
import { SITE_URL } from "@/lib/links";
import {
  LOCALE_NAMES,
  LOCALES,
  type LocalePaths,
  localePaths,
} from "@/lib/locales";
import { drawOrnament } from "@/lib/ornament";

/** Files whose addresses in the pages get a hash of their contents. */
const ASSETS = [
  "/styles.css",
  "/scenes.js",
  "/visits.js",
  "/favicon.ico",
  "/icon.svg",
  "/apple-icon.png",
  ...LOCALE_NAMES.flatMap((locale) => [
    `/social-${locale}.png`,
    `/window-${locale}.webp`,
    `/window-small-${locale}.webp`,
  ]),
];

process.chdir(import.meta.dir);
await $`rm -rf dist && cp -R public dist`;
await Bun.write("dist/ornament.svg", drawOrnament());
await Bun.build({
  entrypoints: ["scripts/scenes.ts", "scripts/visits.ts"],
  outdir: "dist",
  minify: true,
});
await $`tailwindcss --input styles/globals.css --output dist/styles.css --minify`;

const versions = new Map(
  await Promise.all(
    ASSETS.map(async (path) => {
      const hash = Bun.hash(await Bun.file(`dist${path}`).bytes());
      return [path, `${path}?v=${hash.toString(36)}`] as const;
    }),
  ),
);

/** Returns the address of a file with the hash of its contents. */
function asset(path: string): string {
  const address = versions.get(path);
  if (!address) {
    throw new Error(`There is no file ${path}`);
  }
  return address;
}

/** Saves a page to a file. */
async function save(
  file: string,
  properties: Omit<DocumentProps, "asset" | "children">,
  page: ReactNode,
) {
  const html = renderToStaticMarkup(
    <Document {...properties} asset={asset}>
      {page}
    </Document>,
  );
  await Bun.write(`dist/${file}`, `<!doctype html>${html}\n`);
}

/** Returns the file of a page by its path. */
function pageFile(path: string): string {
  return `${path.slice(1)}/index.html`.replace(/^\//, "");
}

for (const locale of LOCALE_NAMES) {
  const { title, description, notFound } = TEXTS[locale];
  await save(
    pageFile(LOCALES[locale]),
    { locale, title, description, paths: LOCALES },
    <Landing locale={locale} asset={asset} />,
  );
  await save(
    localePaths("/404.html")[locale].slice(1),
    { locale, title: `${notFound.title} — Lad`, description },
    <NotFoundPage locale={locale} />,
  );
  for (const [slug, documents] of Object.entries(LEGAL_DOCUMENTS)) {
    const document = documents[locale];
    const paths = legalPaths(slug);
    await save(
      pageFile(paths[locale]),
      {
        locale,
        title: `${document.title} — Lad`,
        description: document.description,
        paths,
      },
      <LegalPage locale={locale} slug={slug} document={document} />,
    );
  }
}

/** Pages of the website in each language. */
const pages: LocalePaths[] = [
  LOCALES,
  ...Object.keys(LEGAL_DOCUMENTS).map(legalPaths),
];

const addresses = pages
  .flatMap((paths) => LOCALE_NAMES.map((locale) => paths[locale]))
  .map((path) => `<url><loc>${new URL(path, SITE_URL).href}</loc></url>`);
await Bun.write(
  "dist/sitemap.xml",
  `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${addresses.join("")}</urlset>\n`,
);
await Bun.write(
  "dist/robots.txt",
  `User-agent: *\nAllow: /\n\nSitemap: ${SITE_URL}/sitemap.xml\n`,
);
