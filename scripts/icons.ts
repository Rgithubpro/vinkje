// Makes the app icons and manifest from branding/logo.svg and config/app.config.ts
import { mkdirSync, writeFileSync } from 'node:fs';
import sharp from 'sharp';
import config from '../config/app.config.ts';

mkdirSync('public/icons', { recursive: true });
const logo = () => sharp('branding/logo.svg', { density: 1200 });
const solid = config.colors.brand;

await logo().resize(192).png().toFile('public/icons/icon-192.png');
await logo().resize(512).png().toFile('public/icons/icon-512.png');
await logo().resize(180).flatten({ background: solid }).png().toFile('public/icons/apple-touch-icon.png');
// Maskable: extra room around the mark, so phones can crop it to any shape.
await logo().resize(384).flatten({ background: solid })
  .extend({ top: 64, bottom: 64, left: 64, right: 64, background: solid }).png().toFile('public/icons/maskable-512.png');

writeFileSync('public/manifest.webmanifest', JSON.stringify({
  name: config.name, short_name: config.name, start_url: '/', display: 'standalone',
  background_color: config.colors.background, theme_color: solid,
  icons: [
    { src: '/icons/icon-192.png', sizes: '192x192', type: 'image/png' },
    { src: '/icons/icon-512.png', sizes: '512x512', type: 'image/png' },
    { src: '/icons/maskable-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
  ],
}, null, 2) + '\n');
