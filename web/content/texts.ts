import type { IllustrationName } from "@/lib/illustrations";
import type { Locale } from "@/lib/locales";

/** Short text with its title. */
interface Item {
  title: string;
  text: string;
}

/** Group of the abilities with a picture. */
interface Topic {
  illustration: IllustrationName;
  title: string;
  items: Item[];
}

/** Texts of the website in one language. */
export interface Texts {
  /** Title of the home page and of the link in the footer. */
  title: string;
  description: string;
  /** Stage of the product beside its name. */
  stage: string;
  languages: string;
  headline: string;
  lead: string;
  download: string;
  requirements: string;
  /** Description of the picture of the app. */
  picture: string;
  cleaning: { title: string; text: string; items: Item[] };
  topics: Topic[];
  notFound: { title: string; text: string; home: string };
  /** Returns the line about the day from which a legal document is in force. */
  effective: (date: string) => string;
}

/** Texts of the website in each language. */
export const TEXTS: Record<Locale, Texts> = {
  en: {
    title: "Lad — Mac cleanup and checkup",
    description:
      "A free Mac app that shows what fills the disk and slows the Mac down, checks the network and deletes temporary files.",
    stage: "beta",
    languages: "Languages",
    headline: "See what fills your disk and slows your Mac down",
    lead: "Lad shows what you can delete, close or turn off, checks the network and the VPN, and cleans up temporary files. It is free.",
    download: "Download for Mac",
    requirements: "Apple Silicon, macOS 14 or later",
    picture:
      "Window of Lad: free disk space, files that can be cleaned and memory in use",
    cleaning: {
      title: "Cleans when you say so, or automatically",
      text: "Lad deletes app caches, old builds of projects, package caches, temporary Xcode files and logs.",
      items: [
        {
          title: "Clean now",
          text: "Lad shows what will be deleted and how much space it frees, then asks you.",
        },
        {
          title: "Auto-clean",
          text: "Never, when the Mac is idle for over 10 minutes, or once a day. It is off until you turn it on.",
        },
        {
          title: "Exclusions",
          text: "The cleaning skips everything you exclude.",
        },
        {
          title: "Deleted forever",
          text: "Files do not go to the Trash, and Lad cannot restore them.",
        },
      ],
    },
    topics: [
      {
        illustration: "disk",
        title: "What fills the disk",
        items: [
          {
            title: "Disk space",
            text: "How much is free, and what takes up the rest: downloads, large files, Docker images, iPhone backups.",
          },
          {
            title: "Forgotten apps",
            text: "Which apps you have not opened for a long time and how much space they take.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "What slows the Mac down",
        items: [
          {
            title: "Startup and processes",
            text: "What starts with the Mac and what loads it right now.",
          },
          {
            title: "Tabs and extensions",
            text: "Which browser tabs you have forgotten and which extensions are installed.",
          },
        ],
      },
      {
        illustration: "network",
        title: "How your internet is doing",
        items: [
          {
            title: "Address and VPN",
            text: "Your external IP address, DNS, and whether sites can see where you are.",
          },
          {
            title: "Wi-Fi and speed",
            text: "How good the signal is, how fast sites respond, and whether it is enough for movies and video calls.",
          },
        ],
      },
      {
        illustration: "shield",
        title: "Is your Mac safe",
        items: [
          {
            title: "Known malware",
            text: "Lad looks for the processes of malicious programs that it knows.",
          },
          {
            title: "Not an antivirus",
            text: "Lad may miss new malware.",
          },
        ],
      },
      {
        illustration: "code",
        title: "What happens to your data",
        items: [
          {
            title: "It stays on the Mac",
            text: "Lad does not send the lists of your files, apps and tabs anywhere.",
          },
          {
            title: "Nothing extra",
            text: "No account, no ads, no analytics.",
          },
          {
            title: "Open source",
            text: "The code is on GitHub under the PolyForm Strict 1.0.0 license with additional permissions.",
          },
          {
            title: "Three languages",
            text: "English, Belarusian and Russian.",
          },
        ],
      },
    ],
    notFound: {
      title: "Page not found",
      text: "There is no such address in Lad. Check it or start from the home page.",
      home: "Go to the home page",
    },
    effective: (date) => `Effective from ${date}.`,
  },
  be: {
    title: "Lad — ачыстка і праверка Mac",
    description:
      "Бясплатная праграма для Mac: паказвае, што займае дыск і тармозіць Mac, правярае сетку і выдаляе часовыя файлы.",
    stage: "бэта",
    languages: "Мовы",
    headline: "Даведайцеся, чым заняты дыск і чаму тармозіць Mac",
    lead: "Lad пакажа, што можна выдаліць, закрыць і адключыць, праверыць сетку і VPN і ачысціць часовыя файлы. Бясплатна.",
    download: "Спампаваць для Mac",
    requirements: "Apple Silicon, macOS 14 і навейшая",
    picture:
      "Акно Lad: вольнае месца на дыску, файлы, якія можна ачысціць, і занятая памяць",
    cleaning: {
      title: "Ачыстка па кнопцы або аўтаматычна",
      text: "Lad выдаляе кэш праграм, старыя зборкі праектаў, кэш пакетаў, часовыя файлы Xcode і журналы.",
      items: [
        {
          title: "Ачысціць зараз",
          text: "Lad пакажа, што выдаліцца і колькі месца вызваліцца, і спытае вас.",
        },
        {
          title: "Аўтаачыстка",
          text: "Ніколі, падчас прастою больш за 10 хвілін або раз на суткі. Выключана, пакуль вы яе не ўключыце.",
        },
        {
          title: "Выключэнні",
          text: "Усё, што вы дадалі ў выключэнні, ачыстка прапускае.",
        },
        {
          title: "Выдаляе назаўсёды",
          text: "Файлы не трапляюць у Сметніцу, аднавіць іх Lad не можа.",
        },
      ],
    },
    topics: [
      {
        illustration: "disk",
        title: "Што займае дыск",
        items: [
          {
            title: "Месца на дыску",
            text: "Колькі вольна і што займае астатняе: загрузкі, вялікія файлы, вобразы Docker, копіі iPhone.",
          },
          {
            title: "Забытыя праграмы",
            text: "Якія праграмы вы даўно не адкрывалі і колькі месца яны займаюць.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "Што тармозіць Mac",
        items: [
          {
            title: "Аўтазапуск і працэсы",
            text: "Што запускаецца разам з Mac і што нагружае яго зараз.",
          },
          {
            title: "Укладкі і пашырэнні",
            text: "Якія ўкладкі браўзера вы забылі і якія пашырэнні ўсталяваныя.",
          },
        ],
      },
      {
        illustration: "network",
        title: "Што з інтэрнэтам",
        items: [
          {
            title: "Адрас і VPN",
            text: "Знешні IP-адрас, DNS і ці бачаць сайты, адкуль вы.",
          },
          {
            title: "Wi-Fi і хуткасць",
            text: "Які сігнал, як хутка адказваюць сайты і ці хопіць інтэрнэту для фільмаў і відэазванкоў.",
          },
        ],
      },
      {
        illustration: "shield",
        title: "Што з бяспекай",
        items: [
          {
            title: "Вядомыя пагрозы",
            text: "Lad шукае працэсы шкодных праграм, якія ведае.",
          },
          {
            title: "Не антывірус",
            text: "Новыя шкодныя праграмы Lad можа не заўважыць.",
          },
        ],
      },
      {
        illustration: "code",
        title: "Што з вашымі данымі",
        items: [
          {
            title: "Застаюцца на Mac",
            text: "Спісы файлаў, праграм і ўкладак Lad нікуды не адпраўляе.",
          },
          {
            title: "Нічога лішняга",
            text: "Без акаўнта, рэкламы і аналітыкі.",
          },
          {
            title: "Адкрыты код",
            text: "Код ляжыць на GitHub паводле ліцэнзіі PolyForm Strict 1.0.0 з дадатковымі дазволамі.",
          },
          {
            title: "Тры мовы",
            text: "Беларуская, англійская і руская.",
          },
        ],
      },
    ],
    notFound: {
      title: "Старонка не знойдзена",
      text: "Такога адраса ў Lad няма. Праверце яго або пачніце з галоўнай.",
      home: "На галоўную",
    },
    effective: (date) => `Дзейнічае з ${date}.`,
  },
  ru: {
    title: "Lad — очистка и проверка Mac",
    description:
      "Бесплатная программа для Mac: показывает, что забивает диск и тормозит Mac, проверяет сеть и удаляет временные файлы.",
    stage: "бета",
    languages: "Языки",
    headline: "Узнайте, чем забит диск и почему тормозит Mac",
    lead: "Lad покажет, что можно удалить, закрыть и отключить, проверит сеть и VPN и очистит временные файлы. Бесплатно.",
    download: "Скачать для Mac",
    requirements: "Apple Silicon, macOS 14 и новее",
    picture:
      "Окно Lad: свободное место на диске, файлы, которые можно почистить, и занятая память",
    cleaning: {
      title: "Очистка по кнопке или автоматически",
      text: "Lad удаляет кэш программ, старые сборки проектов, кэш пакетов, временные файлы Xcode и журналы.",
      items: [
        {
          title: "Очистить сейчас",
          text: "Lad покажет, что удалится и сколько места освободится, и спросит вас.",
        },
        {
          title: "Автоочистка",
          text: "Никогда, при простое больше 10 минут или раз в сутки. Выключена, пока вы её не включите.",
        },
        {
          title: "Исключения",
          text: "Всё, что вы добавили в исключения, очистка пропускает.",
        },
        {
          title: "Удаляет навсегда",
          text: "Файлы не попадают в Корзину, восстановить их Lad не может.",
        },
      ],
    },
    topics: [
      {
        illustration: "disk",
        title: "Что забивает диск",
        items: [
          {
            title: "Место на диске",
            text: "Сколько свободно и что занимает остальное: загрузки, большие файлы, образы Docker, копии iPhone.",
          },
          {
            title: "Забытые программы",
            text: "Какие программы вы давно не открывали и сколько места они занимают.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "Что тормозит Mac",
        items: [
          {
            title: "Автозапуск и процессы",
            text: "Что запускается вместе с Mac и что нагружает его сейчас.",
          },
          {
            title: "Вкладки и расширения",
            text: "Какие вкладки браузера вы забыли и какие расширения установлены.",
          },
        ],
      },
      {
        illustration: "network",
        title: "Что с интернетом",
        items: [
          {
            title: "Адрес и VPN",
            text: "Внешний IP-адрес, DNS и видят ли сайты, откуда вы.",
          },
          {
            title: "Wi-Fi и скорость",
            text: "Какой сигнал, как быстро отвечают сайты и хватит ли интернета для фильмов и видеозвонков.",
          },
        ],
      },
      {
        illustration: "shield",
        title: "Что с безопасностью",
        items: [
          {
            title: "Известные угрозы",
            text: "Lad ищет процессы вредоносных программ, которые знает.",
          },
          {
            title: "Не антивирус",
            text: "Новые вредоносные программы Lad может не заметить.",
          },
        ],
      },
      {
        illustration: "code",
        title: "Что с вашими данными",
        items: [
          {
            title: "Остаются на Mac",
            text: "Списки файлов, программ и вкладок Lad никуда не отправляет.",
          },
          {
            title: "Ничего лишнего",
            text: "Без аккаунта, рекламы и аналитики.",
          },
          {
            title: "Открытый код",
            text: "Код лежит на GitHub по лицензии PolyForm Strict 1.0.0 с дополнительными разрешениями.",
          },
          {
            title: "Три языка",
            text: "Русский, белорусский и английский.",
          },
        ],
      },
    ],
    notFound: {
      title: "Страница не найдена",
      text: "Такого адреса в Lad нет. Проверьте его или начните с главной.",
      home: "На главную",
    },
    effective: (date) => `Действует с ${date}.`,
  },
};
