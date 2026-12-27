import { Fragment } from "react";
import agreement from "../../Resources/agreement.json";
import type { LegalDocument } from "@/content/legal";
import { ISSUES_URL } from "@/lib/links";
import type { Locale } from "@/lib/locales";

/** Address for messages as the agreement writes it. */
const ISSUES_ADDRESS = ISSUES_URL.replace("https://", "");

/** Titles and descriptions of the agreement, the same as in the app. */
const TITLES: Record<Locale, { title: string; description: string }> = {
  en: {
    title: "User Agreement",
    description: "What Lad deletes, what it reads and what we are liable for.",
  },
  be: {
    title: "Карыстальніцкае пагадненне",
    description: "Што Lad выдаляе, што чытае і за што мы адказваем.",
  },
  ru: {
    title: "Пользовательское соглашение",
    description: "Что Lad удаляет, что читает и за что мы отвечаем.",
  },
};

/** Shows a paragraph and turns the address for messages into a link. */
function Paragraph({ text }: { text: string }) {
  return (
    <p>
      {text.split(ISSUES_ADDRESS).map((part, index) => (
        <Fragment key={part}>
          {index > 0 && <a href={ISSUES_URL}>{ISSUES_ADDRESS}</a>}
          {part}
        </Fragment>
      ))}
    </p>
  );
}

/** Builds the page from the agreement that the app shows. */
function buildTerms(locale: Locale): LegalDocument {
  return {
    ...TITLES[locale],
    date: agreement.date,
    body: agreement.sections.map(({ title, text }) => (
      <Fragment key={title.en}>
        <h2>{title[locale]}</h2>
        {text[locale].split("\n").map((paragraph) => (
          <Paragraph key={paragraph} text={paragraph} />
        ))}
      </Fragment>
    )),
  };
}

/** User agreement in each language. */
export const TERMS: Record<Locale, LegalDocument> = {
  en: buildTerms("en"),
  be: buildTerms("be"),
  ru: buildTerms("ru"),
};
