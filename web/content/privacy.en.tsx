import type { LegalDocument } from "@/content/legal";
import { ISSUES_URL } from "@/lib/links";

/** Privacy policy in English. */
export const privacyEn: LegalDocument = {
  title: "Privacy Policy",
  description: "What data Lad reads and which services it contacts.",
  date: "2026-12-30",
  body: (
    <>
      <p>Lad has no account, no ads and no analytics. It sends us nothing.</p>
      <h2>What the app reads</h2>
      <p>Lad reads this on your Mac to show it in the window:</p>
      <ul>
        <li>names, sizes and dates of files and folders</li>
        <li>
          installed and running apps, processes and what starts with the Mac
        </li>
        <li>
          open tabs of Chrome and Safari, when each was last open, and
          extensions
        </li>
        <li>model, chip, memory, disk and battery of the Mac</li>
        <li>
          name and signal of the Wi-Fi network, DNS, VPN and the external IP
          address
        </li>
      </ul>
      <p>
        macOS asks for permission for a part of this data. You can refuse, and
        Lad will not show that part. macOS gives the name of the Wi-Fi network
        only with access to location, but Lad does not read the location itself.
      </p>
      <h2>What the app stores</h2>
      <p>
        The settings of Lad are only on your Mac: the language, the cleaning
        rule, the exclusions, the date and the result of the last cleaning, your
        consent to the agreement, and what you removed from the startup, so that
        you can restore it. An exclusion holds the path of a file.
      </p>
      <h2>Which services the app contacts</h2>
      <ul>
        <li>
          <strong>Cloudflare</strong> returns your external IP address
        </li>
        <li>
          <strong>Google, Apple, Wikipedia, Yandex</strong> answer a request so
          that Lad can check the internet connection when the external IP
          address is unknown
        </li>
        <li>
          <strong>GitHub</strong> tells Lad about a new version, and Lad
          downloads it from there
        </li>
      </ul>
      <p>
        These services see your IP address. Lad does not send them the lists of
        your files, apps and tabs.
      </p>
      <h2>Website</h2>
      <p>
        The website sets no cookies. To know how many people visit the site and
        download the apps, we count page visits and clicks on the download
        buttons. Umami does this on our server. It stores the address of the
        page, the site that you came from, your browser, system, device type,
        screen size, language, country, region and city. The location comes from
        your IP address, and the IP address itself is not stored. Umami
        recognizes repeated visits by a code that it computes from the IP
        address and the data about the browser. The code changes once a month.
      </p>
      <p>
        The website works through{" "}
        <a href="https://www.cloudflare.com/privacypolicy/">Cloudflare</a>,
        which sees your IP address and the address of the page.
      </p>
      <p>
        The app is downloaded from GitHub, which handles your data under its{" "}
        <a href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">
          privacy statement
        </a>
        .
      </p>
      <h2>Contact</h2>
      <p>
        Write to us through <a href={ISSUES_URL}>GitHub issues</a>. Everyone can
        see the messages there, so do not include personal data.
      </p>
      <h2>Changes</h2>
      <p>
        If the way Lad handles data changes, we will update this page and the
        date at the top.
      </p>
    </>
  ),
};
