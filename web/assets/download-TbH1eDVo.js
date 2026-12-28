import"./tokens-B2MHr4iC.js";const l=document.getElementById("download-root");function s(t){return t.replace(/[&<>"']/g,e=>{switch(e){case"&":return"&amp;";case"<":return"&lt;";case">":return"&gt;";case'"':return"&quot;";case"'":return"&#39;";default:return e}})}function d(t){if(!t)return!1;try{const e=new URL(t.trim());if(e.protocol!=="https:"||e.username||e.password||e.port&&e.port!=="443")return!1;const a=e.pathname.toLowerCase();if(e.pathname.includes("..")||e.pathname.includes("\\")||a.includes("%2e")||a.includes("%2f")||a.includes("%5c"))return!1;const n=e.hostname.toLowerCase();return n==="github.com"?e.pathname.startsWith("/nkpcore/lloyd-erp/releases/"):["objects.githubusercontent.com","objects.githubassets.com","releases.githubusercontent.com","release-assets.githubusercontent.com","github-releases.githubusercontent.com","lloyd-erp-sand.vercel.app"].includes(n)}catch{return!1}}async function u(){l.innerHTML='<div class="card card-tonal">Checking latest verified release…</div>';try{const t=await fetch("/api/ota?current_version=0.0.0",{headers:{Accept:"application/json"}});if(!t.ok)throw new Error(`HTTP ${t.status}`);const e=await t.json(),a=e.latest_version?`v${e.latest_version.replace(/^v/,"")}`:"Latest",n=!!e.paused,c=!n&&d(e.download_url)?e.download_url:null,r=n?null:e.sha256??null,i=e.release_notes??"";l.innerHTML=`
      <header class="topbar">
        <h1 class="topbar-title">Lloyd Attendance for Android</h1>
        <a class="btn btn-outlined" href="/">Open Web App</a>
      </header>
      <section class="card card-tonal stack">
        <div>
          ${n?`<span class="badge badge-borderline">UPDATES PAUSED · ${s(a)}</span>`:`<span class="badge badge-healthy">LIVE RELEASE · ${s(a)}</span>`}
        </div>
        <p style="margin:0; color:var(--md-on-surface-variant);">
          Download the signed release APK directly from GitHub Releases. Stale local copies are never served.
        </p>
        ${c?`<a class="btn btn-primary" href="${s(c)}" rel="noopener noreferrer">Download ${s(a)} APK</a>`:`<div class="notice">${n?"Updates are temporarily paused by the administrator.":"Direct APK link is temporarily unavailable. Check GitHub Releases directly."}</div>`}
        ${r?`
              <div class="card stack" style="gap:6px;">
                <strong style="font-size:0.86rem;">SHA-256 Checksum</strong>
                <code style="font-family:var(--font-mono); font-size:0.78rem; overflow-wrap:anywhere;">${s(r)}</code>
                <button type="button" class="btn btn-tonal" id="copy-sha">Copy checksum</button>
              </div>
            `:""}
        ${i?`<div class="card" style="white-space:pre-wrap; font-size:0.9rem;">${s(i)}</div>`:""}
      </section>
    `,document.getElementById("copy-sha")?.addEventListener("click",async()=>{if(!r)return;const o=document.getElementById("copy-sha");try{await navigator.clipboard.writeText(r),o&&(o.textContent="Copied!")}catch{o&&(o.textContent="Copy unavailable")}})}catch{l.innerHTML=`
      <header class="topbar">
        <h1 class="topbar-title">Lloyd Attendance for Android</h1>
        <a class="btn btn-outlined" href="/">Open Web App</a>
      </header>
      <div class="error-box" role="alert">
        Could not load live release metadata right now. Please try again in a moment.
      </div>
    `}}u();
