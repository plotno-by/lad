import type { Locale } from "@/lib/locales";

/** Row of the list of files: the name, the explanation, the size and its share of the largest one. */
interface FileRow {
  name: string;
  detail: string;
  size: string;
  share: "w-full" | "w-3/4" | "w-1/3" | "w-1/6" | "w-1/12";
}

/** Texts and made-up data in the picture of the window. */
export interface WindowTexts {
  schedule: string;
  clean: string;
  mac: string;
  checked: string;
  verdict: string;
  cleanable: string;
  cleanableSize: string;
  free: string;
  freeSize: string;
  facts: { name: string; value: string }[];
  diskHeading: string;
  cleanableVerdict: string;
  files: FileRow[];
  apps: string;
  appsVerdict: string;
  appsSize: string;
  slowHeading: string;
  memory: string;
  memoryVerdict: string;
}

/** Texts of the window in each language. */
export const WINDOW_TEXTS: Record<Locale, WindowTexts> = {
  en: {
    schedule: "Auto-clean: when idle",
    clean: "Clean now",
    mac: "My Mac",
    checked: "Checked at 14:32",
    verdict: "There is enough disk space.",
    cleanable: "What can be cleaned",
    cleanableSize: "24.6 GB",
    free: "Free disk space",
    freeSize: "182.4 GB of 494.4 GB",
    facts: [
      { name: "Model", value: "MacBook Air" },
      { name: "Memory", value: "16 GB" },
      { name: "Time since restart", value: "3 days 4 h" },
    ],
    diskHeading: "What fills the disk",
    cleanableVerdict:
      "You can free up to 24.6 GB. Apps create temporary files again.",
    files: [
      {
        name: "Builds of your projects",
        detail: "For developers: the next build creates them again",
        size: "12.8 GB",
        share: "w-full",
      },
      {
        name: "App caches",
        detail: "Temporary files, apps create them again",
        size: "9.1 GB",
        share: "w-3/4",
      },
      {
        name: "Package caches",
        detail: "For developers: downloaded again when needed",
        size: "2.2 GB",
        share: "w-1/6",
      },
      {
        name: "App logs",
        detail: "Needed only to find the cause of an error",
        size: "0.5 GB",
        share: "w-1/12",
      },
    ],
    apps: "Apps you can remove",
    appsVerdict:
      "You have not opened 3 apps for over 30 days. If you do not need them, 4.7 GB will be freed.",
    appsSize: "4.7 GB",
    slowHeading: "What slows the Mac down",
    memory: "Memory",
    memoryVerdict: "There is enough memory, no need to close apps.",
  },
  be: {
    schedule: "Аўтаачыстка: падчас прастою",
    clean: "Ачысціць зараз",
    mac: "Мой Mac",
    checked: "Праверана ў 14:32",
    verdict: "Месца на дыску дастаткова.",
    cleanable: "Што можна ачысціць",
    cleanableSize: "24,6 ГБ",
    free: "Вольна на дыску",
    freeSize: "182,4 ГБ з 494,4 ГБ",
    facts: [
      { name: "Мадэль", value: "MacBook Air" },
      { name: "Аператыўная памяць", value: "16 ГБ" },
      { name: "Працуе без перазагрузкі", value: "3 дні 4 гадз" },
    ],
    diskHeading: "Што займае дыск",
    cleanableVerdict:
      "Можна вызваліць да 24,6 ГБ. Часовыя файлы праграмы створаць зноў.",
    files: [
      {
        name: "Зборкі вашых праектаў",
        detail: "Для распрацоўшчыкаў: з’явяцца пры наступнай зборцы",
        size: "12,8 ГБ",
        share: "w-full",
      },
      {
        name: "Кэш праграм",
        detail: "Часовыя файлы, праграмы створаць іх зноў",
        size: "9,1 ГБ",
        share: "w-3/4",
      },
      {
        name: "Кэш пакетаў",
        detail: "Для распрацоўшчыкаў: спампуюцца зноў",
        size: "2,2 ГБ",
        share: "w-1/6",
      },
      {
        name: "Журналы праграм (логі)",
        detail: "Патрэбныя, толькі калі шукаюць прычыну памылкі",
        size: "0,5 ГБ",
        share: "w-1/12",
      },
    ],
    apps: "Праграмы, якія можна выдаліць",
    appsVerdict:
      "3 праграмы вы не адкрывалі больш за 30 дзён. Калі яны не патрэбныя, вызваліцца 4,7 ГБ.",
    appsSize: "4,7 ГБ",
    slowHeading: "Што тармозіць",
    memory: "Аператыўная памяць",
    memoryVerdict: "Памяці хапае, закрываць праграмы не трэба.",
  },
  ru: {
    schedule: "Автоочистка: при простое",
    clean: "Очистить сейчас",
    mac: "Мой Mac",
    checked: "Проверено в 14:32",
    verdict: "Места на диске достаточно.",
    cleanable: "Что можно почистить",
    cleanableSize: "24,6 ГБ",
    free: "Свободно на диске",
    freeSize: "182,4 ГБ из 494,4 ГБ",
    facts: [
      { name: "Модель", value: "MacBook Air" },
      { name: "Оперативная память", value: "16 ГБ" },
      { name: "Работает без перезагрузки", value: "3 дня 4 ч." },
    ],
    diskHeading: "Что забивает диск",
    cleanableVerdict:
      "Можно освободить до 24,6 ГБ. Временные файлы программы создадут снова.",
    files: [
      {
        name: "Сборки ваших проектов",
        detail: "Для разработчиков: появятся при следующей сборке",
        size: "12,8 ГБ",
        share: "w-full",
      },
      {
        name: "Кэш программ",
        detail: "Временные файлы, программы создадут их снова",
        size: "9,1 ГБ",
        share: "w-3/4",
      },
      {
        name: "Кэш пакетов",
        detail: "Для разработчиков: скачаются снова",
        size: "2,2 ГБ",
        share: "w-1/6",
      },
      {
        name: "Журналы программ (логи)",
        detail: "Нужны, только если ищут причину ошибки",
        size: "0,5 ГБ",
        share: "w-1/12",
      },
    ],
    apps: "Программы, которые можно удалить",
    appsVerdict:
      "3 программы вы не открывали больше 30 дней. Если они не нужны, освободится 4,7 ГБ.",
    appsSize: "4,7 ГБ",
    slowHeading: "Что тормозит",
    memory: "Оперативная память",
    memoryVerdict: "Памяти хватает, закрывать программы не нужно.",
  },
};
