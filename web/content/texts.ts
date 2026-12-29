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
      "Window of Lad: free disk space, the load of the Mac and the list of the sections with their sizes",
    cleaning: {
      title: "Cleans when you say so, or automatically",
      text: "Lad deletes logs, app and package caches and leftovers of removed apps. You can also mark project builds, Docker images, duplicates and the Trash.",
      items: [
        {
          title: "Clean now",
          text: "Lad shows what can be deleted and how much space it takes. You choose.",
        },
        {
          title: "Auto-clean",
          text: "Never, when the Mac is idle for over 10 minutes, or once a day. Before you turn it on, Lad shows what it will delete.",
        },
        {
          title: "Exclusions",
          text: "The cleaning skips everything you exclude.",
        },
        {
          title: "Trash or forever",
          text: "Leftovers, duplicates and Xcode device files go to the Trash. Lad cannot restore the rest.",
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
            title: "Apps and leftovers",
            text: "Remove apps together with their data, and what the removed ones left behind.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "What slows the Mac down",
        items: [
          {
            title: "Startup and processes",
            text: "What starts with the Mac and what loads it right now. You can turn it off or quit it.",
          },
          {
            title: "Tabs and extensions",
            text: "Close the browser tabs that you have forgotten and remove extensions.",
          },
        ],
      },
      {
        illustration: "network",
        title: "How your internet is doing",
        items: [
          {
            title: "Address and VPN",
            text: "Your external IP address, DNS and whether the VPN is on.",
          },
          {
            title: "Wi-Fi",
            text: "The signal, the band and the speed of the connection.",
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
      "Акно Lad: вольнае месца на дыску, нагрузка на Mac і спіс раздзелаў з памерамі",
    cleaning: {
      title: "Ачыстка па кнопцы або аўтаматычна",
      text: "Lad выдаляе журналы, кэшы праграм і пакетаў і рэшткі выдаленых праграм. Можна адзначыць і зборкі праектаў, вобразы Docker, дублікаты і Сметніцу.",
      items: [
        {
          title: "Ачысціць зараз",
          text: "Lad пакажа, што можна выдаліць і колькі месца гэта займае. Выбіраеце вы.",
        },
        {
          title: "Аўтаачыстка",
          text: "Ніколі, падчас прастою больш за 10 хвілін або раз на суткі. Перад уключэннем Lad пакажа, што будзе выдаляць.",
        },
        {
          title: "Выключэнні",
          text: "Усё, што вы дадалі ў выключэнні, ачыстка прапускае.",
        },
        {
          title: "У Сметніцу або назаўсёды",
          text: "Рэшткі праграм, дублікаты і файлы прылад Xcode трапляюць у Сметніцу. Астатняе Lad аднавіць не можа.",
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
            title: "Праграмы і рэшткі",
            text: "Выдаляйце праграмы разам з данымі і тое, што засталося ад ужо выдаленых.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "Што тармозіць Mac",
        items: [
          {
            title: "Аўтазапуск і працэсы",
            text: "Што запускаецца разам з Mac і што нагружае яго зараз. Лішняе можна выключыць або завяршыць.",
          },
          {
            title: "Укладкі і пашырэнні",
            text: "Закрывайце забытыя ўкладкі браўзера і выдаляйце пашырэнні.",
          },
        ],
      },
      {
        illustration: "network",
        title: "Што з інтэрнэтам",
        items: [
          {
            title: "Адрас і VPN",
            text: "Знешні IP-адрас, DNS і ці ўключаны VPN.",
          },
          {
            title: "Wi-Fi",
            text: "Сігнал, дыяпазон і хуткасць злучэння.",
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
      "Окно Lad: свободное место на диске, нагрузка на Mac и список разделов с размерами",
    cleaning: {
      title: "Очистка по кнопке или автоматически",
      text: "Lad удаляет журналы, кеши программ и пакетов и остатки удалённых программ. Можно отметить и сборки проектов, образы Docker, дубликаты и Корзину.",
      items: [
        {
          title: "Очистить сейчас",
          text: "Lad покажет, что можно удалить и сколько места это занимает. Выбираете вы.",
        },
        {
          title: "Автоочистка",
          text: "Никогда, при простое больше 10 минут или раз в сутки. Перед включением Lad покажет, что будет удалять.",
        },
        {
          title: "Исключения",
          text: "Всё, что вы добавили в исключения, очистка пропускает.",
        },
        {
          title: "В Корзину или навсегда",
          text: "Остатки программ, дубликаты и файлы устройств Xcode попадают в Корзину. Остальное Lad восстановить не может.",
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
            title: "Программы и остатки",
            text: "Удаляйте программы вместе с данными и то, что осталось от уже удалённых.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "Что тормозит Mac",
        items: [
          {
            title: "Автозапуск и процессы",
            text: "Что запускается вместе с Mac и что нагружает его сейчас. Лишнее можно выключить или завершить.",
          },
          {
            title: "Вкладки и расширения",
            text: "Закрывайте забытые вкладки браузера и удаляйте расширения.",
          },
        ],
      },
      {
        illustration: "network",
        title: "Что с интернетом",
        items: [
          {
            title: "Адрес и VPN",
            text: "Внешний IP-адрес, DNS и включён ли VPN.",
          },
          {
            title: "Wi-Fi",
            text: "Сигнал, диапазон и скорость соединения.",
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
