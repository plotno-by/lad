/**
 * @see https://tailwindcss.com/docs/responsive-design
 * @see https://lucide.dev/icons
 */
import type { ReactNode } from "react";
import { WINDOW_TEXTS } from "@/content/window";
import type { Locale } from "@/lib/locales";

/** Styles of a panel inside the window. */
const PANEL = "rounded-panel border border-neutral-800 bg-surface";

/** Shapes of the signs beside the titles of the sections. */
const SIGNS = {
  good: (
    <>
      <circle cx="12" cy="12" r="10" className="fill-lime-400" />
      <path d="m8 12 3 3 5-6" className="stroke-neutral-900" />
    </>
  ),
  disk: (
    <path
      d="M22 12H2m3.5-6.9L2 12v6a2 2 0 0 0 2 2h16a2 2 0 0 0 2-2v-6l-3.5-6.9A2 2 0 0 0 16.8 4H7.2a2 2 0 0 0-1.7 1.1ZM6 16h.01M10 16h.01"
      className="stroke-foreground"
    />
  ),
};

/** Sign beside the title of a section. */
function Sign({ name }: { name: keyof typeof SIGNS }) {
  return (
    <svg
      viewBox="0 0 24 24"
      className="size-4 shrink-0 fill-none stroke-2"
      strokeLinecap="round"
      strokeLinejoin="round"
    >
      {SIGNS[name]}
    </svg>
  );
}

/** Properties of the head of a section. */
interface SectionHeadProps {
  sign: keyof typeof SIGNS;
  title: string;
  verdict: string;
  size?: string;
}

/** Head of a section: the sign, the title, the verdict and the size. */
function SectionHead({ sign, title, verdict, size }: SectionHeadProps) {
  return (
    <div className="flex items-center gap-3 px-4 py-3 sm:px-5">
      <Sign name={sign} />
      <div className="flex-1">
        <p className="text-xs font-medium text-muted">{title}</p>
        <p className="mt-0.5">{verdict}</p>
      </div>
      {size && <p className="font-semibold whitespace-nowrap">{size}</p>}
    </div>
  );
}

/** Heading of a group of sections. */
function GroupHeading({ children }: { children: ReactNode }) {
  return <p className="mt-6 mb-3 text-lg font-semibold">{children}</p>;
}

/** Properties of the picture. */
interface AppWindowProps {
  locale: Locale;
  label: string;
}

/**
 * Picture of the window of the app with made-up data.
 *
 * - shows the header with the rule of the cleaning and its button
 * - shows the state of the disk, the files that can be cleaned and the memory
 * - is one image for screen readers
 */
export function AppWindow({ locale, label }: AppWindowProps) {
  const texts = WINDOW_TEXTS[locale];
  return (
    <div
      role="img"
      aria-label={label}
      className="app-window overflow-hidden rounded-panel border border-neutral-800 bg-background text-sm text-foreground tabular-nums shadow-2xl shadow-lime-950/20 select-none"
    >
      <div className="flex h-13 items-center gap-2 px-4 sm:pr-6">
        <span className="size-3 rounded-full bg-red-400" />
        <span className="size-3 rounded-full bg-amber-400" />
        <span className="size-3 rounded-full bg-green-500" />
        <span className="window-name mr-auto ml-2">Lad</span>
        <span className="ui-button ui-button-secondary hidden font-medium sm:inline-flex">
          {texts.schedule}
          <svg
            viewBox="0 0 24 24"
            className="size-3 fill-none stroke-muted stroke-3"
            strokeLinecap="round"
            strokeLinejoin="round"
          >
            <path d="m6 9 6 6 6-6" />
          </svg>
        </span>
        <span className="ui-button ui-button-primary">{texts.clean}</span>
      </div>
      <div className="px-4 pt-2 pb-6 sm:px-6">
        <div className={`${PANEL} p-4 sm:p-5`}>
          <div className="flex items-center gap-3 text-xs text-muted">
            <Sign name="good" />
            <span className="mr-auto font-medium">{texts.mac}</span>
            {texts.checked}
          </div>
          <p className="mt-1 text-xl font-semibold sm:text-2xl">
            {texts.verdict}
          </p>
          <div className="mt-4 flex h-3 gap-0.5 overflow-hidden rounded-full">
            <span className="flex-1 bg-neutral-400" />
            <span className="w-1/12 bg-lime-400" />
            <span className="w-3/8 bg-neutral-700" />
          </div>
          <div className="mt-2 flex flex-wrap justify-between gap-x-4 gap-y-1 text-xs text-muted">
            <p className="flex items-center gap-2">
              <span className="size-2 rounded-full bg-lime-400" />
              {texts.cleanable}
              <b className="font-semibold text-foreground">
                {texts.cleanableSize}
              </b>
            </p>
            <p className="flex items-center gap-2">
              <span className="size-2 rounded-full bg-neutral-700" />
              {texts.free}
              <b className="font-semibold text-foreground">{texts.freeSize}</b>
            </p>
          </div>
          <div className="mt-5 hidden grid-cols-3 gap-4 border-t border-neutral-800 pt-5 sm:grid">
            {texts.facts.map(({ name, value }) => (
              <div key={name}>
                <p className="text-xs text-muted">{name}</p>
                <p className="font-medium">{value}</p>
              </div>
            ))}
          </div>
        </div>
        <GroupHeading>{texts.diskHeading}</GroupHeading>
        <div className={`${PANEL} divide-y divide-neutral-800`}>
          <div>
            <SectionHead
              sign="disk"
              title={texts.cleanable}
              verdict={texts.cleanableVerdict}
              size={texts.cleanableSize}
            />
            <div className="flex flex-col gap-3 px-4 pt-1 pb-4 sm:pr-5 sm:pl-12">
              {texts.files.map(({ name, detail, size, share }) => (
                <div key={name} className="flex items-start gap-4">
                  <div className="flex-1">
                    <p>{name}</p>
                    <p className="hidden text-xs text-muted sm:block">
                      {detail}
                    </p>
                  </div>
                  <span className="mt-2 h-1 w-16 shrink-0 overflow-hidden rounded-full bg-neutral-800">
                    <span
                      className={`block h-full rounded-full bg-lime-400 ${share}`}
                    />
                  </span>
                  <p className="w-16 text-right">{size}</p>
                </div>
              ))}
            </div>
          </div>
          <SectionHead
            sign="disk"
            title={texts.apps}
            verdict={texts.appsVerdict}
            size={texts.appsSize}
          />
        </div>
        <GroupHeading>{texts.slowHeading}</GroupHeading>
        <div className={PANEL}>
          <SectionHead
            sign="good"
            title={texts.memory}
            verdict={texts.memoryVerdict}
          />
        </div>
      </div>
    </div>
  );
}
