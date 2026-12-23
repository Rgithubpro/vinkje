<script lang="ts">
  import * as store from './lib/store';
  import { supabase } from './lib/supabase';
  import type { Profile } from './lib/types';

  let { profile = $bindable(), recovering = $bindable(), t }:
    { profile: Profile; recovering: boolean; t: (key: string) => string } = $props();

  const colors = ['#14503C', '#2563EB', '#7C3AED', '#DB2777', '#DC2626', '#D97706'];
  let username = $state(profile.username);
  let password = $state('');
  let message = $state('');

  async function save(changes: Partial<Profile>) {
    const { error } = await supabase.from('profiles').update(changes).eq('id', profile.id);
    if (!error) profile = { ...profile, ...changes };
    message = t(error ? (error.code === '23505' ? 'taken' : 'failed') : 'saved');
  }

  async function logout() {
    // Remove the lists from this device, unless some changes are not sent yet.
    await store.wipe();
    await supabase.auth.signOut();
  }

  async function changePassword(event: SubmitEvent) {
    event.preventDefault();
    const { error } = await supabase.auth.updateUser({ password });
    message = t(error ? 'failed' : 'saved');
    if (!error) { password = ''; recovering = false; }
  }
</script>

{#if !recovering}
  <span class="avatar" style="background:{profile.color ?? colors[0]}">{profile.username[0].toUpperCase()}</span>
  <form onsubmit={(e) => { e.preventDefault(); save({ username: username.toLowerCase() }); }}>
    <label>{t('username')}<input bind:value={username} required pattern="[A-Za-z0-9_.]{'{3,20}'}"><small>{t('usernameHint')}</small></label>
    <button>{t('save')}</button>
  </form>
  <nav>
    {#each colors as color (color)}
      <button class="swatch" style="background:{color}" aria-label="{t('color')} {color}"
        aria-pressed={color === profile.color} onclick={() => save({ color })}></button>
    {/each}
  </nav>
{/if}
<form onsubmit={changePassword}>
  <label>{t('newPassword')}<input type="password" bind:value={password} required minlength="8" autocomplete="new-password"><small>{t('passwordHint')}</small></label>
  <button>{t('save')}</button>
</form>
<p role="status">{message}</p>
{#if !recovering}<button onclick={logout}>{t('logout')}</button>{/if}

<style>
  .avatar { width: 64px; height: 64px; border-radius: 50%; display: grid; place-items: center; color: #fff; font-size: 28px; }
  .swatch { width: 34px; height: 34px; padding: 0; }
  .swatch[aria-pressed='true'] { border-color: var(--ink); }
</style>
