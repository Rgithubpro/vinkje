// Everything is saved on the device first, then sent to the server when possible.
import Dexie, { type Table } from 'dexie';
import { supabase } from './supabase';

export type List = { id: string; name: string; created_at: string; deleted_at: string | null };
export type Item = { id: string; list_id: string; name: string; quantity: number; position: number; done_at: string | null; deleted_at: string | null };
type Name = 'lists' | 'items';
type Change = { seq?: number; table: Name; id: string; insert: boolean; data: Record<string, unknown> };

const db = new Dexie('vinkje') as Dexie & { lists: Table<List, string>; items: Table<Item, string>; queue: Table<Change, number> };
db.version(1).stores({ lists: 'id', items: 'id', queue: '++seq' });

export async function open(userId: string) {
  if (localStorage.getItem('dataOwner') !== userId) {
    await Promise.all([db.lists.clear(), db.items.clear(), db.queue.clear()]);
    localStorage.setItem('dataOwner', userId);
  }
}

export const read = () => Promise.all([db.lists.toArray(), db.items.toArray()]);

export async function add(table: Name, row: Record<string, unknown> & { id: string }) {
  // The server fills created_at, and only accepts the columns it allows.
  const { created_at, deleted_at, ...data } = row;
  await db.table(table).put(row);
  await db.queue.add({ table, id: row.id, insert: true, data });
}

export async function change(table: Name, id: string, data: Record<string, unknown>) {
  await db.table(table).update(id, data);
  await db.queue.add({ table, id, insert: false, data });
}

async function all(table: Name) {
  const rows: unknown[] = [];
  for (let from = 0; ; from += 1000) {
    const { data, error } = await supabase.from(table).select('*').order('id').range(from, from + 999);
    if (error) throw error;
    rows.push(...data);
    if (data.length < 1000) return rows;
  }
}

async function run(): Promise<boolean> {
  for (const c of await db.queue.orderBy('seq').toArray()) {
    const { error, status } = c.insert
      ? await supabase.from(c.table).insert(c.data)
      : await supabase.from(c.table).update(c.data).eq('id', c.id);
    // No connection, expired login or server trouble: keep it and try again later.
    if (error && (status === 0 || status === 401 || status === 429 || status >= 500)) return false;
    await db.queue.delete(c.seq!);
  }
  const [lists, items] = await Promise.all([all('lists'), all('items')]);
  await db.transaction('rw', db.lists, db.items, db.queue, async () => {
    // A change made while downloading wins: skip and fetch again next time.
    if (await db.queue.count()) return;
    await db.lists.clear();
    await db.items.clear();
    await db.lists.bulkPut(lists as List[]);
    await db.items.bulkPut(items as Item[]);
  });
  // Send anything that was added while this was running.
  return (await db.queue.count()) ? run() : true;
}

let running: Promise<boolean> | null = null;
export function sync() {
  running ??= run().catch(() => false).finally(() => (running = null));
  return running;
}

export async function wipe() {
  await sync();
  if (await db.queue.count()) return;
  await Promise.all([db.lists.clear(), db.items.clear()]);
  localStorage.removeItem('profile');
}
