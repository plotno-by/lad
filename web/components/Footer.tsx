import { LEGAL_DOCUMENTS, legalPaths } from "@/content/legal";
import { TEXTS } from "@/content/texts";
import { DOWNLOAD_URL, GITHUB_URL } from "@/lib/links";
import { LOCALES, type Locale } from "@/lib/locales";
import { LINK } from "@/lib/styles";

/** First year in the footer. */
const START_YEAR = 2025;

/** Puts the current year in the place of the year of the build. */
const YEAR_SCRIPT =
  "document.currentScript.previousElementSibling.textContent=new Date().getFullYear()";

/** Footer with the links to the app, to the legal pages and to the source code. */
export function Footer({ locale }: { locale: Locale }) {
  const { title, download } = TEXTS[locale];
  return (
    <footer className="flex flex-col gap-6 text-base text-muted lg:flex-row lg:items-baseline lg:gap-4 lg:text-sm">
      <p className="lg:mr-auto">
        <a href={LOCALES[locale]} className={LINK}>
          {title}
        </a>
      </p>
      <nav className="flex flex-col items-start gap-3 sm:flex-row sm:flex-wrap sm:items-baseline sm:gap-x-5 lg:gap-x-4">
        <a href={DOWNLOAD_URL} className={`hidden sm:inline ${LINK}`}>
          {download}
        </a>
        {Object.entries(LEGAL_DOCUMENTS).map(([slug, documents]) => (
          <a key={slug} href={legalPaths(slug)[locale]} className={LINK}>
            {documents[locale].title}
          </a>
        ))}
        <a href={GITHUB_URL} className={LINK}>
          GitHub
        </a>
      </nav>
      <p>
        {START_YEAR}–<span>{new Date().getFullYear()}</span>
        <script dangerouslySetInnerHTML={{ __html: YEAR_SCRIPT }} />
      </p>
    </footer>
  );
}
