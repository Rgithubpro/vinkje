import config from '../../config/app.config';

export type Theme = 'system' | 'light' | 'dark';

export function applyBrand() {
  for (const [name, value] of Object.entries(config.colors)) {
    document.documentElement.style.setProperty(`--brand-${name}`, value);
  }
}

export const isDark = (theme: Theme) =>
  theme === 'dark' || (theme === 'system' && matchMedia('(prefers-color-scheme: dark)').matches);

export function applyTheme(theme: Theme) {
  const update = () => { document.documentElement.dataset.theme = isDark(theme) ? 'dark' : 'light'; };
  const calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (document.startViewTransition && !calm) document.startViewTransition(update);
  else update();
}
