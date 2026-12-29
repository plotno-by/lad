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
  text?: string;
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
  /** Names of the button that stops and starts the flight on the first screen. */
  pause: string;
  play: string;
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
    headline: "Free up your disk and see what slows your Mac down",
    lead: "Lad shows which files take up space and what loads your Mac. You decide what to delete and what to close. Free, no account needed.",
    download: "Download for Mac",
    requirements: "Apple Silicon, macOS 14 or later",
    picture:
      "Window of Lad: free disk space, the load of RAM, CPU and GPU, and details about the Mac",
    pause: "Pause the animation",
    play: "Play the animation",
    topics: [
      {
        illustration: "broom",
        title: "Cleans when you say so, or automatically",
        text: "Lad deletes caches, temporary files and leftovers of removed apps. It cleans project builds, Docker images, duplicates and the Trash only if you mark them.",
        items: [
          {
            title: "Clean now",
            text: "Lad shows what can be deleted and how much space it takes. You choose.",
          },
          {
            title: "Auto-clean",
            text: "Off by default. Runs once a day or after 10 minutes of idle time.",
          },
          {
            title: "Trash or forever",
            text: "Leftovers, duplicates and Xcode device files go to the Trash. The rest is deleted forever.",
          },
          {
            title: "Stays in place",
            text: "Files of open apps, projects in which something is running, and everything you exclude.",
          },
        ],
      },
      {
        illustration: "disk",
        title: "What fills the disk",
        items: [
          {
            title: "Large files and downloads",
            text: "The largest files and everything that has piled up in the Downloads folder.",
          },
          {
            title: "Apps and leftovers",
            text: "Apps go to the Trash together with their data, and you can put them back. Folders of apps that are no longer on the Mac are listed separately.",
          },
          {
            title: "Duplicates and backups",
            text: "Identical files, iPhone backups, attachments from Messages and Mail.",
          },
          {
            title: "Developer files",
            text: "Old project builds, package caches, Docker images and Xcode files.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "What slows the Mac down",
        items: [
          {
            title: "Processes",
            text: "See what is using RAM and CPU right now. You can quit what you do not need.",
          },
          {
            title: "Tabs",
            text: "Chrome and Safari tabs in one list. See which ones you have not opened for a long time and close them right there.",
          },
          {
            title: "Startup",
            text: "What starts with the Mac. You can turn it off, the app itself stays.",
          },
          {
            title: "Extensions",
            text: "Extensions of Chrome, Edge, Brave and Safari in one list.",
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
            text: "Lad looks for traces of known programs that steal passwords, spy on you or show ads.",
          },
          { title: "Not an antivirus", text: "Lad may miss new malware." },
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
            title: "Code on GitHub",
            text: "Anyone can read it. The license is PolyForm Strict 1.0.0 with additional permissions.",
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
    headline: "Вызваліце дыск і даведайцеся, што тармозіць Mac",
    lead: "Lad паказвае, якія файлы займаюць месца і што нагружае Mac. Вы вырашаеце, што выдаліць і што закрыць. Бясплатна і без акаўнта.",
    download: "Спампаваць для Mac",
    requirements: "Apple Silicon, macOS 14 і навейшая",
    picture:
      "Акно Lad: вольнае месца на дыску, нагрузка на RAM, CPU і GPU і звесткі пра Mac",
    pause: "Спыніць анімацыю",
    play: "Уключыць анімацыю",
    topics: [
      {
        illustration: "broom",
        title: "Ачыстка па кнопцы або аўтаматычна",
        text: "Lad выдаляе кэшы, часовыя файлы і рэшткі праграм. Зборкі праектаў, вобразы Docker, дублікаты і Сметніцу ачысціць, толькі калі вы іх адзначыце.",
        items: [
          {
            title: "Ачысціць зараз",
            text: "Lad пакажа, што можна выдаліць і колькі месца гэта займае. Выбіраеце вы.",
          },
          {
            title: "Аўтаачыстка",
            text: "Першапачаткова выключана. Працуе раз на суткі або пасля 10 хвілін прастою.",
          },
          {
            title: "У Сметніцу або назаўсёды",
            text: "Рэшткі праграм, дублікаты і файлы прылад Xcode трапяць у Сметніцу. Астатняе выдаляецца назаўсёды.",
          },
          {
            title: "Застануцца на месцы",
            text: "Файлы адкрытых праграм, праекты, у якіх нешта запушчана, і ўсё, што вы дадалі ў выключэнні.",
          },
        ],
      },
      {
        illustration: "disk",
        title: "Што займае дыск",
        items: [
          {
            title: "Вялікія файлы і спампоўкі",
            text: "Самыя вялікія файлы і ўсё, што назбіралася ў папцы «Спампоўкі».",
          },
          {
            title: "Праграмы і рэшткі",
            text: "Праграмы трапляюць у Сметніцу разам з данымі, і іх можна вярнуць. Асобна відаць папкі тых, якіх на Mac ужо няма.",
          },
          {
            title: "Дублікаты і копіі",
            text: "Аднолькавыя файлы, рэзервовыя копіі iPhone, укладанні з Паведамленняў і Пошты.",
          },
          {
            title: "Файлы распрацоўкі",
            text: "Старыя зборкі праектаў, кэшы пакетаў, вобразы Docker і файлы Xcode.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "Што тармозіць Mac",
        items: [
          {
            title: "Працэсы",
            text: "Відаць, што зараз займае RAM і CPU. Лішняе можна завяршыць.",
          },
          {
            title: "Укладкі",
            text: "Укладкі Chrome і Safari ў адным спісе. Відаць, якія вы даўно не адкрывалі, і іх можна адразу закрыць.",
          },
          {
            title: "Аўтазапуск",
            text: "Што запускаецца разам з Mac. Можна выключыць, сама праграма застанецца.",
          },
          {
            title: "Пашырэнні",
            text: "Пашырэнні Chrome, Edge, Brave і Safari ў адным спісе.",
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
          { title: "Wi-Fi", text: "Сігнал, дыяпазон і хуткасць злучэння." },
        ],
      },
      {
        illustration: "shield",
        title: "Што з бяспекай",
        items: [
          {
            title: "Вядомыя пагрозы",
            text: "Lad шукае сляды вядомых праграм, якія крадуць паролі, сочаць за вамі або паказваюць рэкламу.",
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
            title: "Код на GitHub",
            text: "Любы можа яго паглядзець. Ліцэнзія PolyForm Strict 1.0.0 з дадатковымі дазволамі.",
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
    headline: "Освободите диск и узнайте, что тормозит Mac",
    lead: "Lad показывает, какие файлы занимают место и что нагружает Mac. Вы решаете, что удалить и что закрыть. Бесплатно и без аккаунта.",
    download: "Скачать для Mac",
    requirements: "Apple Silicon, macOS 14 и новее",
    picture:
      "Окно Lad: свободное место на диске, нагрузка на RAM, CPU и GPU и сведения о Mac",
    pause: "Остановить анимацию",
    play: "Включить анимацию",
    topics: [
      {
        illustration: "broom",
        title: "Очистка по кнопке или автоматически",
        text: "Lad удаляет кеши, временные файлы и остатки программ. Сборки проектов, образы Docker, дубликаты и Корзину очистит, только если вы их отметите.",
        items: [
          {
            title: "Очистить сейчас",
            text: "Lad покажет, что можно удалить и сколько места это занимает. Выбираете вы.",
          },
          {
            title: "Автоочистка",
            text: "По умолчанию выключена. Работает раз в сутки или после 10 минут простоя.",
          },
          {
            title: "В Корзину или навсегда",
            text: "Остатки программ, дубликаты и файлы устройств Xcode попадут в Корзину. Остальное удаляется навсегда.",
          },
          {
            title: "Останутся на месте",
            text: "Файлы открытых программ, проекты, в которых что-то запущено, и всё, что вы добавили в исключения.",
          },
        ],
      },
      {
        illustration: "disk",
        title: "Что занимает диск",
        items: [
          {
            title: "Большие файлы и загрузки",
            text: "Самые крупные файлы и всё, что накопилось в папке «Загрузки».",
          },
          {
            title: "Программы и остатки",
            text: "Программы уходят в Корзину вместе с данными, и их можно вернуть. Отдельно видны папки тех, которых на Mac уже нет.",
          },
          {
            title: "Дубликаты и копии",
            text: "Одинаковые файлы, резервные копии iPhone, вложения из Сообщений и Почты.",
          },
          {
            title: "Файлы разработки",
            text: "Старые сборки проектов, кеши пакетов, образы Docker и файлы Xcode.",
          },
        ],
      },
      {
        illustration: "gauge",
        title: "Что тормозит Mac",
        items: [
          {
            title: "Процессы",
            text: "Видно, что сейчас занимает RAM и CPU. Лишнее можно завершить.",
          },
          {
            title: "Вкладки",
            text: "Вкладки Chrome и Safari в одном списке. Видно, какие вы давно не открывали, и их можно сразу закрыть.",
          },
          {
            title: "Автозапуск",
            text: "Что запускается вместе с Mac. Можно выключить, сама программа останется.",
          },
          {
            title: "Расширения",
            text: "Расширения Chrome, Edge, Brave и Safari в одном списке.",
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
          { title: "Wi-Fi", text: "Сигнал, диапазон и скорость соединения." },
        ],
      },
      {
        illustration: "shield",
        title: "Что с безопасностью",
        items: [
          {
            title: "Известные угрозы",
            text: "Lad ищет следы известных программ, которые крадут пароли, следят за вами или показывают рекламу.",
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
            title: "Код на GitHub",
            text: "Любой может его посмотреть. Лицензия PolyForm Strict 1.0.0 с дополнительными разрешениями.",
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
