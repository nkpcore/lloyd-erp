import './styles/tokens.css';

const root = document.getElementById('download-root')!;

interface OtaInfo {
  latest_version?: string;
  download_url?: string | null;
  release_notes?: string;
  sha256?: string | null;
  paused?: boolean;
}

function escapeText(v: string): string {
  return v.replace(/[&<>"']/g, (ch) => {
    switch (ch) {
      case '&': return '&amp;';
      case '<': return '&lt;';
      case '>': return '&gt;';
      case '"': return '&quot;';
      case "'": return '&#39;';
      default: return ch;
    }
  });
}

function isAllowedApkUrl(raw: string | null | undefined): boolean {
  if (!raw) return false;
  try {
    const u = new URL(raw.trim());
    if (u.protocol !== 'https:') return false;
    if (u.username || u.password) return false;
    if (u.port && u.port !== '443') return false;
    const lowerPath = u.pathname.toLowerCase();
    if (
      u.pathname.includes('..') ||
      u.pathname.includes('\\') ||
      lowerPath.includes('%2e') ||
      lowerPath.includes('%2f') ||
      lowerPath.includes('%5c')
    ) {
      return false;
    }
    const host = u.hostname.toLowerCase();
    if (host === 'github.com') {
      return u.pathname.startsWith('/nkpcore/lloyd-erp/releases/');
    }
    return [
      'objects.githubusercontent.com',
      'objects.githubassets.com',
      'releases.githubusercontent.com',
      'release-assets.githubusercontent.com',
      'github-releases.githubusercontent.com',
      'lloyd-erp-sand.vercel.app',
    ].includes(host);
  } catch {
    return false;
  }
}

async function init(): Promise<void> {
  root.innerHTML = `<div class="card card-tonal">Checking latest verified release…</div>`;
  try {
    const resp = await fetch('/api/ota?current_version=0.0.0', { headers: { Accept: 'application/json' } });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const data = (await resp.json()) as OtaInfo;
    const version = data.latest_version ? `v${data.latest_version.replace(/^v/, '')}` : 'Latest';
    const isPaused = Boolean(data.paused);
    const dlUrl = !isPaused && isAllowedApkUrl(data.download_url) ? data.download_url! : null;
    const sha = !isPaused ? (data.sha256 ?? null) : null;
    const notes = data.release_notes ?? '';

    root.innerHTML = `
      <header class="topbar">
        <h1 class="topbar-title">Lloyd Attendance for Android</h1>
        <a class="btn btn-outlined" href="/">Open Web App</a>
      </header>
      <section class="card card-tonal stack">
        <div>
          ${
            isPaused
              ? `<span class="badge badge-borderline">UPDATES PAUSED · ${escapeText(version)}</span>`
              : `<span class="badge badge-healthy">LIVE RELEASE · ${escapeText(version)}</span>`
          }
        </div>
        <p style="margin:0; color:var(--md-on-surface-variant);">
          Download the signed release APK directly from GitHub Releases. Stale local copies are never served.
        </p>
        ${
          dlUrl
            ? `<a class="btn btn-primary" href="${escapeText(dlUrl)}" rel="noopener noreferrer">Download ${escapeText(version)} APK</a>`
            : `<div class="notice">${isPaused ? 'Updates are temporarily paused by the administrator.' : 'Direct APK link is temporarily unavailable. Check GitHub Releases directly.'}</div>`
        }
        ${
          sha
            ? `
              <div class="card stack" style="gap:6px;">
                <strong style="font-size:0.86rem;">SHA-256 Checksum</strong>
                <code style="font-family:var(--font-mono); font-size:0.78rem; overflow-wrap:anywhere;">${escapeText(sha)}</code>
                <button type="button" class="btn btn-tonal" id="copy-sha">Copy checksum</button>
              </div>
            `
            : ''
        }
        ${notes ? `<div class="card" style="white-space:pre-wrap; font-size:0.9rem;">${escapeText(notes)}</div>` : ''}
      </section>
    `;

    document.getElementById('copy-sha')?.addEventListener('click', async () => {
      if (!sha) return;
      const btn = document.getElementById('copy-sha');
      try {
        await navigator.clipboard.writeText(sha);
        if (btn) btn.textContent = 'Copied!';
      } catch {
        if (btn) btn.textContent = 'Copy unavailable';
      }
    });
  } catch {
    root.innerHTML = `
      <header class="topbar">
        <h1 class="topbar-title">Lloyd Attendance for Android</h1>
        <a class="btn btn-outlined" href="/">Open Web App</a>
      </header>
      <div class="error-box" role="alert">
        Could not load live release metadata right now. Please try again in a moment.
      </div>
    `;
  }
}

void init();
