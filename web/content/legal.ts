import type { ReactNode } from "react";
import { privacyBe } from "@/content/privacy.be";
import { privacyEn } from "@/content/privacy.en";
import { privacyRu } from "@/content/privacy.ru";
import { TERMS } from "@/content/terms";
import { type Locale, type LocalePaths, localePaths } from "@/lib/locales";

/** Legal document in one language. */
export interface LegalDocument {
  title: string;
  description: string;
  /** Day from which the document is in force, in the ISO form. */
  date: string;
  body: ReactNode;
}

/** Legal documents in each language by the last part of their address. */
export const LEGAL_DOCUMENTS: Record<string, Record<Locale, LegalDocument>> = {
  privacy: { en: privacyEn, be: privacyBe, ru: privacyRu },
  terms: TERMS,
};

/** Builds the paths of a legal document in each language. */
export function legalPaths(slug: string): LocalePaths {
  return localePaths(`/legal/${slug}`);
}
