<script lang="ts">
  import config from '../config/app.config';
  import { supabase } from './lib/supabase';

  let { lang, theme, t }: { lang: string; theme: string; t: (key: string) => string } = $props();

  let mode = $state<'login' | 'signup' | 'forgot'>('login');
  let username = $state('');
  let email = $state('');
  let password = $state('');
  let message = $state('');
  let busy = $state(false);
  let sent = $state<'signup' | 'forgot' | null>(null);
  let wait = $state(0);

  $effect(() => {
    if (!wait) return;
    const timer = setTimeout(() => wait--, 1000);
    return () => clearTimeout(timer);
  });

  async function resend() {
    wait = 60;
    message = '';
    const { error } = sent === 'signup'
      ? await supabase.auth.resend({ type: 'signup', email, options: { emailRedirectTo: location.origin } })
      : await supabase.auth.resetPasswordForEmail(email, { redirectTo: location.origin });
    if (error) message = t('failed');
  }

  function go(next: typeof mode) { mode = next; message = ''; sent = null; }

  async function submit(event: SubmitEvent) {
    event.preventDefault();
    busy = true;
    message = '';
    const redirect = location.origin;
    if (mode === 'login') {
      const { error } = await supabase.auth.signInWithPassword({ email, password });
      if (error) message = t(error.code === 'email_not_confirmed' ? 'confirmFirst' : 'loginFailed');
    } else if (mode === 'signup') {
      const { error } = await supabase.auth.signUp({
        email, password,
        options: { emailRedirectTo: redirect, data: { username: username.toLowerCase(), language: lang, theme } },
      });
      if (error) message = t('signupFailed');
      else { sent = 'signup'; wait = 60; }
    } else {
      const { error } = await supabase.auth.resetPasswordForEmail(email, { redirectTo: redirect });
      if (error) message = t('failed');
      else { sent = 'forgot'; wait = 60; }
    }
    busy = false;
  }
</script>

{#if sent}
  <section class="sent">
    <h2>{t(sent === 'signup' ? 'checkMail' : 'resetSent')}</h2>
    <p><strong>{email}</strong></p>
    <button disabled={wait > 0} onclick={resend}>{t('resend')}{wait ? ` (${wait})` : ''}</button>
    <p role="status">{message}</p>
    <button class="link" onclick={() => go('login')}>‹ {t('back')}</button>
  </section>
{:else}
<form onsubmit={submit}>
  {#if mode === 'signup'}
    <label>{t('username')}<input bind:value={username} required pattern="[A-Za-z0-9_.]{'{3,20}'}" autocomplete="username"><small>{t('usernameHint')}</small></label>
  {/if}
  <label>{t('email')}<input type="email" bind:value={email} required autocomplete="email">{#if mode === 'signup'}<small>{t('emailHint')}</small>{/if}</label>
  {#if mode !== 'forgot'}
    <label>{t('password')}<input type="password" bind:value={password} required minlength="8"
      autocomplete={mode === 'signup' ? 'new-password' : 'current-password'}>{#if mode === 'signup'}<small>{t('passwordHint')}</small>{/if}</label>
  {/if}
  <button class="active" disabled={busy}>{t(mode)}</button>
  <p role="status">{message}</p>
  {#if mode === 'login'}
    {#if config.features.openSignUp}<button type="button" onclick={() => go('signup')}>{t('signup')}</button>{/if}
    <button type="button" onclick={() => go('forgot')}>{t('forgot')}</button>
  {:else}
    <button type="button" onclick={() => go('login')}>{t('back')}</button>
  {/if}
</form>
{/if}

<style>
  .sent { text-align: center; align-items: center; }
  .sent .link { align-self: center; }
</style>
