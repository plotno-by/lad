import type { ReactNode } from "react";
import { Footer } from "@/components/Footer";
import { SiteHeader } from "@/components/SiteHeader";
import type { Locale, LocalePaths } from "@/lib/locales";

/** Properties of the frame. */
interface PageFrameProps {
  locale: Locale;
  paths?: LocalePaths;
  children: ReactNode;
}

/** Frame of a page with text: the header, the content and the footer. */
export function PageFrame({ locale, paths, children }: PageFrameProps) {
  return (
    <div className="mx-auto flex min-h-svh w-full max-w-page flex-col p-gutter">
      <SiteHeader locale={locale} paths={paths} />
      {children}
      <Footer locale={locale} />
    </div>
  );
}
