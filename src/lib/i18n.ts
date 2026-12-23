type Messages = Record<string, string>;

const files = import.meta.glob<Messages>('../../locales/*.json', { eager: true, import: 'default' });

export const languages: Record<string, Messages> = Object.fromEntries(
  Object.entries(files).map(([path, messages]) => [path.split('/').pop()!.replace('.json', ''), messages]),
);

export function translate(lang: string, key: string): string {
  return languages[lang]?.[key] ?? languages.en?.[key] ?? key;
}

export function pickLanguage(preferred: readonly string[], fallback: string): string {
  return preferred.map((p) => p.slice(0, 2)).find((p) => p in languages) ?? fallback;
}
