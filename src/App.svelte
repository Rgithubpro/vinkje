<script lang="ts">
  import { onMount } from 'svelte';
  import config from '../config/app.config';
  import logo from '../branding/logo.svg';
  import { languages, pickLanguage, translate } from './lib/i18n';

  let lang = $state(pickLanguage(navigator.languages, config.defaultLanguage));
  let status = $state('checking');

  $effect(() => { document.documentElement.lang = lang; });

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

  const { brand, accent, background, text } = config.colors;
</script>

<main style="--brand:{brand};--accent:{accent};--bg:{background};--text:{text}">
  <img src={logo} alt="" width="96" height="96">
  <h1>{config.name}</h1>
  <p>{translate(lang, 'ready')}</p>
  <p>{translate(lang, 'database')}: <strong>{translate(lang, status)}</strong></p>
  <nav>
    {#each Object.entries(languages) as [code, messages] (code)}
      <button class={{ active: code === lang }} onclick={() => (lang = code)}>{messages._name}</button>
    {/each}
  </nav>
</main>

<style>
  :global(body) { margin: 0; }
  main { min-height: 100vh; display: grid; place-content: center; justify-items: center; gap: 8px;
    background: var(--bg); color: var(--text); font-family: system-ui, sans-serif; }
  h1, p { margin: 0; }
  nav { display: flex; gap: 8px; margin-top: 16px; }
  button { font: inherit; padding: 8px 16px; border-radius: 99px; border: 2px solid var(--brand);
    background: none; color: inherit; cursor: pointer; transition: background .25s, color .25s; }
  button.active { background: var(--brand); color: var(--accent); }
</style>
