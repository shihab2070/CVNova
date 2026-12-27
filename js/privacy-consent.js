// CVNova privacy controls for optional admin-gallery sharing.
// Consent is stored locally and is OFF unless the user explicitly enables it.
const CONSENT_KEY = 'cvnova-gallery-sharing-consent-v1';

export function hasCvGalleryConsent() {
  try { return localStorage.getItem(CONSENT_KEY) === 'yes'; }
  catch { return false; }
}

export function setCvGalleryConsent(enabled) {
  try {
    if (enabled) localStorage.setItem(CONSENT_KEY, 'yes');
    else localStorage.removeItem(CONSENT_KEY);
    return true;
  } catch {
    return false;
  }
}

export function mountCvGalleryConsent(container) {
  if (!container || container.querySelector('[data-cv-gallery-consent]')) return null;

  const panel = document.createElement('section');
  panel.className = 'cvn-privacy-consent';
  panel.dataset.cvGalleryConsent = '';
  panel.setAttribute('aria-label', 'Optional CV gallery sharing');
  panel.innerHTML = `
    <label class="cvn-privacy-consent__label">
      <input type="checkbox" data-cv-gallery-consent-toggle>
      <span>
        <strong>Optional: share a copy with the CVNova admin gallery</strong>
        <small>When enabled, future CV Gallery saves may share your CV details with the site administrator for support and review. It is OFF by default. Photo Vault uploads are handled separately.</small>
      </span>
    </label>
    <p class="cvn-privacy-consent__note">Turning this off stops future sharing. It does not automatically delete copies already sent before this setting was changed.</p>
    <span class="cvn-privacy-consent__status" aria-live="polite"></span>
  `;

  const toggle = panel.querySelector('[data-cv-gallery-consent-toggle]');
  const status = panel.querySelector('.cvn-privacy-consent__status');
  toggle.checked = hasCvGalleryConsent();
  panel.dataset.enabled = toggle.checked ? 'true' : 'false';
  toggle.addEventListener('change', () => {
    const saved = setCvGalleryConsent(toggle.checked);
    if (!saved) {
      toggle.checked = false;
      panel.dataset.enabled = 'false';
      status.textContent = 'Could not save this setting in this browser. Sharing remains off.';
      return;
    }
    panel.dataset.enabled = toggle.checked ? 'true' : 'false';
    status.textContent = toggle.checked
      ? 'Sharing enabled for future saves.'
      : 'Sharing disabled. Future CV and photo saves will stay in your account/browser.';
  });

  container.prepend(panel);
  return panel;
}
