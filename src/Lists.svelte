<script lang="ts">
  import { onMount } from 'svelte';
  import { flip } from 'svelte/animate';
  import { fade, fly } from 'svelte/transition';
  import * as store from './lib/store';
  import type { Item, List } from './lib/store';

  let { userId, t }: { userId: string; t: (key: string) => string } = $props();

  let lists = $state.raw<List[]>([]);
  let items = $state.raw<Item[]>([]);
  let openId = $state<string | null>(null);
  let editing = $state<string | null>(null);
  let query = $state('');
  let draft = $state('');
  let online = $state(true);
  let trash = $state(false);
  let undo = $state<(() => void) | null>(null);
  let timer: ReturnType<typeof setTimeout>;

  const live = $derived(lists.filter((l) => !l.deleted_at).sort((a, b) => b.created_at.localeCompare(a.created_at)));
  const current = $derived(live.find((l) => l.id === openId));
  const inList = (id: string) => items.filter((i) => i.list_id === id && !i.deleted_at);
  const match = (i: Item) => i.name.toLowerCase().includes(query.trim().toLowerCase());
  const order = (a: Item, b: Item) => Number(!!a.done_at) - Number(!!b.done_at) || b.position - a.position;
  const shown = $derived(
    current ? inList(current.id).filter(match).sort(order)
      : query.trim() ? items.filter((i) => !i.deleted_at && match(i) && live.some((l) => l.id === i.list_id)).sort(order)
      : [],
  );

  const cards = $derived(live.map((list) => {
    const all = inList(list.id);
    return { ...list, total: all.length, done: all.filter((i) => i.done_at).length };
  }));

  async function refresh() { [lists, items] = await store.read(); }
  async function send() { online = await store.sync(); await refresh(); }
  async function save(work: Promise<void>) { await work; await refresh(); send(); }
  const set = (i: Item, data: Partial<Item>) => save(store.change('items', i.id, data));
  const setList = (id: string, data: Partial<List>) => save(store.change('lists', id, data));

  function offerUndo(back: () => void) {
    clearTimeout(timer);
    undo = back;
    timer = setTimeout(() => (undo = null), 6000);
  }

  function create(event: SubmitEvent) {
    event.preventDefault();
    const name = draft.trim();
    if (!name) return;
    draft = '';
    const base = { id: crypto.randomUUID(), name, deleted_at: null };
    if (current) save(store.add('items', { ...base, list_id: current.id, quantity: 1, position: Date.now(), done_at: null }));
    else save(store.add('lists', { ...base, created_at: new Date().toISOString() }));
  }

  function rename(event: SubmitEvent, i: Item) {
    event.preventDefault();
    const name = String(new FormData(event.target as HTMLFormElement).get('name')).trim();
    editing = null;
    if (name) set(i, { name });
  }

  function remove(i: Item) {
    set(i, { deleted_at: new Date().toISOString() });
    offerUndo(() => set(i, { deleted_at: null }));
  }

  function trashList(id: string) {
    openId = null;
    setList(id, { deleted_at: new Date().toISOString() });
    offerUndo(() => setList(id, { deleted_at: null }));
  }

  onMount(() => {
    store.open(userId).then(refresh).then(send);
    const every = setInterval(send, 20000);
    addEventListener('online', send);
    addEventListener('focus', send);
    return () => { clearInterval(every); removeEventListener('online', send); removeEventListener('focus', send); };
  });
</script>

<section>
  {#if !online}<p class="note" role="status">{t('offlineNote')}</p>{/if}

  {#if current}
    <button class="link" onclick={() => { openId = null; query = ''; }}>‹ {t('lists')}</button>
    <h2 in:fly={{ x: 30, duration: 250 }}>{current.name}</h2>
  {/if}
  <input type="search" bind:value={query} placeholder={t('search')} aria-label={t('search')}>

  {#if !current && !query.trim()}
    {#each cards as list (list.id)}
      <button class="card" animate:flip={{ duration: 300 }} in:fade onclick={() => (openId = list.id)}>
        <strong>{list.name}</strong>
        <small>{list.done}/{list.total} {t('checked')}</small>
        <span class="bar"><i style="width:{list.total ? (list.done / list.total) * 100 : 0}%"></i></span>
      </button>
    {:else}
      <p>{t('empty')}</p>
    {/each}
  {:else}
    {#each shown as item (item.id)}
      <div class={['row', item.done_at && 'done']} animate:flip={{ duration: 350 }} in:fade>
        {#if editing === item.id}
          <form class="inline" onsubmit={(e) => rename(e, item)}>
            <input name="name" value={item.name} maxlength="200" aria-label={t('edit')}>
            <button>{t('save')}</button>
          </form>
        {:else}
          <button class="tick" aria-pressed={!!item.done_at}
            onclick={() => set(item, { done_at: item.done_at ? null : new Date().toISOString() })}>
            <span class="box">✓</span>
            <span>{item.name}{#if !current}<small> · {live.find((l) => l.id === item.list_id)?.name}</small>{/if}</span>
          </button>
          <button class="small" aria-label={t('less')} disabled={item.quantity <= 1} onclick={() => set(item, { quantity: item.quantity - 1 })}>−</button>
          <span>{item.quantity}</span>
          <button class="small" aria-label={t('more')} onclick={() => set(item, { quantity: item.quantity + 1 })}>+</button>
          <button class="small" aria-label={t('edit')} onclick={() => (editing = item.id)}>✎</button>
          <button class="small" aria-label={t('remove')} onclick={() => remove(item)}>✕</button>
        {/if}
      </div>
    {:else}
      <p>{t('empty')}</p>
    {/each}
  {/if}

  <form class="inline" onsubmit={create}>
    <input bind:value={draft} maxlength={current ? 200 : 80} placeholder={t(current ? 'newItem' : 'newList')} aria-label={t(current ? 'newItem' : 'newList')}>
    <button class="active">{t('add')}</button>
  </form>

  {#if current}
    <button class="link" onclick={() => trashList(current.id)}>{t('toTrash')}</button>
  {:else}
    <button class="link" aria-expanded={trash} onclick={() => (trash = !trash)}>{t('trash')}</button>
    {#if trash}
      {#each lists.filter((l) => l.deleted_at) as list (list.id)}
        <div class="row"><span class="grow">{list.name}<br><small>{t('list')}</small></span><button onclick={() => setList(list.id, { deleted_at: null })}>{t('restore')}</button></div>
      {/each}
      {#each items.filter((i) => i.deleted_at && live.some((l) => l.id === i.list_id)) as item (item.id)}
        <div class="row"><span class="grow">{item.name}<br><small>{t('item')} · {live.find((l) => l.id === item.list_id)?.name}</small></span><button onclick={() => set(item, { deleted_at: null })}>{t('restore')}</button></div>
      {/each}
    {/if}
  {/if}

  {#if undo}
    <div class="toast" transition:fly={{ y: 30 }}>
      {t('removed')}
      <button onclick={() => { undo?.(); undo = null; }}>{t('undo')}</button>
    </div>
  {/if}
</section>
