<script lang="ts">
  import { onMount } from 'svelte';
  import config from '../config/app.config';
  import logo from '../branding/logo.svg';
  import { languages, pickLanguage, translate } from './lib/i18n';
  import { applyTheme, type Theme } from './lib/theme';

  let lang = $state(pickLanguage(navigator.languages, config.defaultLanguage));
  let status = $state('checking');
  let theme = $state<Theme>('system');

  $effect(() => { document.documentElement.lang = lang; });
  $effect(() => applyTheme(theme));

  onMount(async () => {
    try {
      const res = await fetch(`${import.meta.env.VITE_SUPABASE_URL}/auth/v1/health`, {
        headers: { apikey: import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY },
      });
      status = res.ok ? 'online' : 'offline';
    } catch {
      status = 'offline';
    }
  });
</script>

<main>
  <img src={logo} alt="" width="96" height="96">
  <h1>{config.name}</h1>
  <p>{translate(lang, 'ready')}</p>
  <p>{translate(lang, 'database')}: <strong>{translate(lang, status)}</strong></p>
  <nav>
    {#each Object.entries(languages) as [code, messages] (code)}
      <button class={{ active: code === lang }} onclick={() => (lang = code)}>{messages._name}</button>
    {/each}
  </nav>
  <nav>
    {#each ['system', 'light', 'dark'] as const as option (option)}
      <button class={{ active: option === theme }} onclick={() => (theme = option)}>{translate(lang, option)}</button>
    {/each}
  </nav>
</main>

<style>
  main { min-height: 100vh; display: grid; place-content: center; justify-items: center; gap: 8px; }
  h1, p { margin: 0; }
  nav { display: flex; gap: 8px; margin-top: 16px; }
</style>
