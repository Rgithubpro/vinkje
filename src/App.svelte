<script lang="ts">
  import { onMount } from 'svelte';
  import config from '../config/app.config';
  import logo from '../branding/logo.svg';
  import Lists from './Lists.svelte';
  import Auth from './Auth.svelte';
  import ProfileScreen from './Profile.svelte';
  import { languages, pickLanguage, translate } from './lib/i18n';
  import { supabase } from './lib/supabase';
  import { applyTheme, type Theme } from './lib/theme';
  import type { Profile } from './lib/types';

  // Remembered on this device, also after logging out.
  const stored = localStorage.getItem('language');
  let guestLang = $state(stored && stored in languages ? stored : pickLanguage(navigator.languages, config.defaultLanguage));
  let guestTheme = $state((localStorage.getItem('theme') ?? 'system') as Theme);
  const themes = ['system', 'light', 'dark'] as const;
  const icons = { system: '◐', light: '☀', dark: '☾' };
  let userId = $state<string | null>(null);
  let profile = $state<Profile | null>(null);
  let recovering = $state(false);
  let ready = $state(false);
  let failed = $state(false);
  let settings = $state(false);

  let lang = $derived(profile?.language ?? guestLang);
  let theme = $derived(profile?.theme ?? guestTheme);
  const t = (key: string) => translate(lang, key);

  $effect(() => { document.documentElement.lang = lang; });
  $effect(() => applyTheme(theme));
  $effect(() => {
    localStorage.setItem('language', lang);
    localStorage.setItem('theme', theme);
    if (profile) { guestLang = profile.language; guestTheme = profile.theme; }
  });

  // The e-mails read these from the account.
  $effect(() => {
    if (!profile) return;
    const data = { language: profile.language, theme: profile.theme };
    supabase.auth.getSession().then(({ data: { session } }) => {
      const meta = session?.user.user_metadata;
      if (meta && (meta.language !== data.language || meta.theme !== data.theme)) supabase.auth.updateUser({ data });
    });
  });

  async function load(id: string) {
    const { data, error } = await supabase.from('profiles').select('id, username, language, theme, color').eq('id', id).single();
    if (id !== userId) return;
    // Keep the last profile so the app still opens with a bad connection.
    if (data) localStorage.setItem('profile', JSON.stringify(data));
    const saved = JSON.parse(localStorage.getItem('profile') ?? 'null') as Profile | null;
    profile = (data as Profile | null) ?? (saved?.id === id ? saved : null);
    failed = !!error && !profile;
  }

  onMount(() => {
    const { data } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === 'PASSWORD_RECOVERY') recovering = true;
      ready = true;
      const id = session?.user.id ?? null;
      // Token refreshes keep the same user, so the screen stays as it is.
      if (id === userId) return;
      userId = id;
      profile = null;
      failed = false;
      settings = false;
      // Calling Supabase inside this callback can freeze it, so load just after.
      if (id) setTimeout(() => load(id));
    });
    return () => data.subscription.unsubscribe();
  });

  async function choose(changes: { language?: string; theme?: Theme }) {
    if (!profile) {
      guestLang = changes.language ?? guestLang;
      guestTheme = changes.theme ?? guestTheme;
      return;
    }
    const { error } = await supabase.from('profiles').update(changes).eq('id', profile.id);
    if (!error) profile = { ...profile, ...changes };
  }
</script>

<main class={{ home: profile && !settings && !recovering }}>
  {#if ready && !userId}
    <div class="prefs">
      <select value={lang} onchange={(e) => choose({ language: e.currentTarget.value })} aria-label={t('language')}>
        {#each Object.entries(languages) as [code, messages] (code)}<option value={code}>{messages._name}</option>{/each}
      </select>
      <button onclick={() => choose({ theme: themes[(themes.indexOf(theme) + 1) % 3] })}
        aria-label="{t('theme')}: {t(theme)}" title={t(theme)}>{icons[theme]}</button>
    </div>
  {/if}
  {#if profile && !recovering}
    <header>
      <img src={logo} alt="" width="40" height="40">
      <strong>{config.name}</strong>
      <button class="avatar" style="background:{profile.color ?? config.colors.brand}" aria-label={t('settings')}
        aria-pressed={settings} onclick={() => (settings = !settings)}>{settings ? '✕' : profile.username[0].toUpperCase()}</button>
    </header>
  {:else}
    <img src={logo} alt="" width="72" height="72">
    <h1>{config.name}</h1>
  {/if}

  {#if !ready || (userId && !profile && !failed)}
    <p>{t('loading')}</p>
  {:else if failed}
    <p>{t('failed')}</p>
    <button onclick={() => location.reload()}>{t('retry')}</button>
  {:else if profile && (settings || recovering)}
    {#key profile.id}<ProfileScreen bind:profile bind:recovering {t} />{/key}
  {:else if profile}
    {#key profile.id}<Lists userId={profile.id} {t} />{/key}
  {:else}
    <Auth {lang} {theme} {t} />
  {/if}

  {#if profile && settings}
    <nav>
      {#each Object.entries(languages) as [code, messages] (code)}
        <button class={{ active: code === lang }} onclick={() => choose({ language: code })}>{messages._name}</button>
      {/each}
    </nav>
    <nav>
      {#each ['system', 'light', 'dark'] as const as option (option)}
        <button class={{ active: option === theme }} onclick={() => choose({ theme: option })}>{t(option)}</button>
      {/each}
    </nav>
  {/if}
</main>
