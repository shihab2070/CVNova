import test from 'node:test';
import assert from 'node:assert/strict';

class MemoryStorage {
  constructor() { this.map = new Map(); }
  getItem(key) { return this.map.has(key) ? this.map.get(key) : null; }
  setItem(key, value) { this.map.set(String(key), String(value)); }
  removeItem(key) { this.map.delete(key); }
}

globalThis.localStorage = new MemoryStorage();
const consent = await import('../js/privacy-consent.js');

test('gallery sharing is off by default', () => {
  localStorage.removeItem('cvnova-gallery-sharing-consent-v1');
  assert.equal(consent.hasCvGalleryConsent(), false);
});

test('gallery sharing requires an explicit opt-in', () => {
  assert.equal(consent.setCvGalleryConsent(true), true);
  assert.equal(consent.hasCvGalleryConsent(), true);
});

test('turning sharing off revokes future consent', () => {
  consent.setCvGalleryConsent(false);
  assert.equal(consent.hasCvGalleryConsent(), false);
});
