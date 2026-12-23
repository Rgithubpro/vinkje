import { expect, test } from 'vitest';
import { languages } from '../src/lib/i18n';

test('every language has the same texts as English', () => {
  const expected = Object.keys(languages.en).sort();
  for (const [code, messages] of Object.entries(languages)) {
    expect(Object.keys(messages).sort(), code).toEqual(expected);
  }
});
