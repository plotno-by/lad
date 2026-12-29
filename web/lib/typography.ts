/** Short words and numbers that must not end a line. */
const SHORT = /(?<![\p{L}\p{N}.])(\p{L}|на|не|из|по|за|от|до|\d+) (?=\S)/giu;

/** Joins short words with the next word and the parts of words with a hyphen. */
export function bindShortWords(text: string): string {
  return text
    .replace(SHORT, "$1\u00a0")
    .replace(/(?<=\p{L})-(?=\p{L})/gu, "-\u2060");
}

/** Fields with the names of files and pictures instead of texts. */
const NAMES = ["icon", "illustration"];

/** Joins the short words in all texts of an object. */
export function bindTexts<Value>(value: Value): Value {
  if (typeof value === "string") {
    return bindShortWords(value) as Value;
  }
  if (Array.isArray(value)) {
    return value.map(bindTexts) as Value;
  }
  if (value && typeof value === "object") {
    return Object.fromEntries(
      Object.entries(value).map(([key, item]) => [
        key,
        NAMES.includes(key) ? item : bindTexts(item),
      ]),
    ) as Value;
  }
  return value;
}
