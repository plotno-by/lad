import { LEGAL_DOCUMENTS, legalPaths } from "@/content/legal";
import { TEXTS } from "@/content/texts";
import { DOWNLOAD_URL, GITHUB_URL } from "@/lib/links";
import { LOCALES, type Locale } from "@/lib/locales";
import { LINK } from "@/lib/styles";

/** Year when the product appeared. */
const START_YEAR = 2026;

/** Returns the years from the appearance of the product to the year of the build. */
function getYears(): string {
  const year = new Date().getFullYear();
  return year > START_YEAR ? `${START_YEAR}–${year}` : `${START_YEAR}`;
}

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
      <p>{getYears()}</p>
    </footer>
  );
}
