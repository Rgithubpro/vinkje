import { mount } from 'svelte';
import App from './App.svelte';
import { applyBrand } from './lib/theme';
import './theme.css';

applyBrand();

mount(App, { target: document.getElementById('app')! });
