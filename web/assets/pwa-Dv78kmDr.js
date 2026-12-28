import"./tokens-B2MHr4iC.js";const Y="https://erp.lloydcollege.in/api",w="lloyd_pwa_access_token",S="lloyd_pwa_refresh_token",I="lloyd_pwa_student_id",Q="lloyd_pwa_device_id",Z="lloyd_pwa_persist";function U(){return localStorage.getItem(Z)==="true"?localStorage:sessionStorage}function ie(){let e=localStorage.getItem(Q);return e||(e=typeof crypto.randomUUID=="function"?crypto.randomUUID():`web-${Date.now()}`,localStorage.setItem(Q,e)),e}function z(){return!!(sessionStorage.getItem(w)||sessionStorage.getItem(S)||localStorage.getItem(w)||localStorage.getItem(S))}function T(e){return sessionStorage.getItem(e)||localStorage.getItem(e)}function ce(e,a,t,n){localStorage.setItem(Z,n?"true":"false");const s=n?localStorage:sessionStorage,r=n?sessionStorage:localStorage;r.removeItem(w),r.removeItem(S),r.removeItem(I),s.setItem(w,e),a&&s.setItem(S,a),t>0&&s.setItem(I,String(t))}function K(){for(const e of[sessionStorage,localStorage])e.removeItem(w),e.removeItem(S),e.removeItem(I)}let C=null;async function G(e){const a=T(w);if(e&&a&&a!==e)return"ok";const t=T(S);if(!t)return"expired";try{const n=await fetch(`${Y}/auth/refresh`,{method:"POST",headers:{"Content-Type":"application/json",Accept:"application/json"},body:JSON.stringify({refresh_token:t})});if(n.status===401||n.status===403)return K(),"expired";if(!n.ok)return"transient";const s=await n.json(),r=s?.data?.access_token?.trim()??"";if(!r)return"transient";const c=s?.data?.refresh_token?.trim()??t,o=U();return o.setItem(w,r),o.setItem(S,c),"ok"}catch{return"transient"}}async function V(e=null){if(C)return C;const t=(async()=>{if(typeof navigator<"u"&&navigator.locks&&typeof navigator.locks.request=="function"){let n="transient";return await navigator.locks.request("lloyd_pwa_auth_refresh",async()=>{n=await G(e)}),n}return G(e)})().finally(()=>{C=null});return C=t,t}async function R(e,a=!1){let t=T(w);if(!t){const s=await V(null);if(s==="expired")throw new Error("AUTH_EXPIRED");if(s==="transient")throw new Error("Could not refresh session right now. Please try again.");t=T(w)}let n;try{n=await fetch(`${Y}${e}`,{headers:{Accept:"application/json",...t?{Authorization:`Bearer ${t}`}:{}}})}catch{throw new Error("Could not reach the college ERP API. If your browser blocks cross-origin requests, use the Android app.")}if(n.status===401&&!a){const s=await V(t);if(s==="ok")return R(e,!0);throw s==="expired"?new Error("AUTH_EXPIRED"):new Error("Session refresh temporarily unavailable. Please retry in a moment.")}return n}async function le(e,a,t){let n;try{n=await fetch(`${Y}/auth/login`,{method:"POST",headers:{"Content-Type":"application/json",Accept:"application/json"},body:JSON.stringify({username:e.trim(),password:a,device_id:ie(),app_version:"2.0.0",timezone:"Asia/Kolkata",browser_name:"LloydPWA",browser_version:"2.0.0",os_name:navigator.platform||"Web",device_type:"web"})})}catch{throw new Error("Network or browser CORS restriction prevented connecting to the ERP API. Use the Android app at /download if this persists.")}if(n.status===401||n.status===403)throw new Error("Invalid admission number or password.");if(!n.ok)throw new Error(`Sign-in failed (HTTP ${n.status}).`);const s=await n.json(),r=s?.data?.access_token?.trim()??"",c=s?.data?.refresh_token?.trim()??"",o=Number(s?.data?.profile_id??s?.data?.user?.id??0);if(!r)throw new Error("ERP login response did not include a session token.");ce(r,c,o,t)}async function de(){const e=await R("/student/me/monthly-attendance");if(!e.ok)throw new Error(`Monthly attendance failed (HTTP ${e.status}).`);const a=await e.json(),t=(a.data?.months??[]).map(o=>{const u=Number(o.present??0),g=Number(o.total??0);return{year:Number(o.year??0),monthNumber:Number(o.month_number??0),monthLabel:String(o.month_label??""),present:u,total:g,percentage:Number(o.percentage??(g>0?u*100/g:0))}});let n=Number(T(I)??0);n<=0&&Number(a.data?.student_id??0)>0&&(n=Number(a.data?.student_id),U().setItem(I,String(n)));const s={studentId:n,name:String(a.data?.student_name??""),admissionNo:"",email:"",section:"",course:"",branch:"",semester:"",rollNo:""};try{const o=await R("/profile/me");if(o.ok){const g=(await o.json()).data??{},d=g.profile??g,f=g.academic??{};s.name=String(d.name??d.student_name??s.name),s.admissionNo=String(d.admission_no??d.username??""),s.email=String(d.email??""),s.section=String(f.section??d.section??""),s.course=String(f.course??d.course??""),s.branch=String(f.branch??d.branch??""),s.semester=String(f.semester??d.semester??""),s.rollNo=String(f.roll_no??d.roll_no??"");const i=Number(d.student_id??d.id??0);s.studentId<=0&&i>0&&(s.studentId=i,n=i,U().setItem(I,String(i)))}}catch{}const r=[];let c=n>0;if(n>0){let o=1,u=1,g=!1;for(;o<=u&&o<=100;){const d=await R(`/attendance/student?student_id=${encodeURIComponent(n)}&page=${o}&page_size=100&sort=desc`);if(!d.ok)throw new Error(`Attendance logs failed (HTTP ${d.status}).`);const f=await d.json(),i=Number(f.meta?.total_pages),p=f.data??[];Number.isFinite(i)&&i>=1?u=Math.min(1e4,Math.floor(i)):p.length>=100&&(g=!0);for(const l of p){const B=Number(l.student_id??0);if(B>0&&B!==n)throw new Error("Security check failed: mismatched student identity in attendance log.");const _=String(l.attendance_date??"").trim();r.push({id:Number(l.id??0),subjectId:l.subject_id?Number(l.subject_id):void 0,subjectName:String(l.subject_name??l.subject??""),facultyName:String(l.created_by_name??l.teacher_name??l.faculty_name??""),lectureNo:l.class_lecture?String(l.class_lecture):void 0,status:String(l.status??""),attendanceDate:_.length>=10?_.slice(0,10):_,createdAt:l.created_at?String(l.created_at):void 0})}o+=1}c=o>u&&!g}return{profile:s,months:t,records:r,isHistoryComplete:c,fetchedAt:Date.now()}}const ue=[75,80,85,90];function E(e,a){return a<=0?null:Math.max(0,Math.min(e,a))*100/a}function P(e){return e===null?"--.-%":`${e.toFixed(1)}%`}function q(e,a=70,t=75){return e===null?"unrecorded":e>=t?"healthy":e>=a?"borderline":"critical"}function ee(e,a,t){if(a<=0||t<=0||t>=100)return 0;const n=Math.max(0,Math.min(e,a)),s=t*a-100*n;if(s<=0)return 0;const r=100-t;return Math.floor((s+r-1)/r)}function te(e,a,t){if(a<=0||t<=0||t>=100)return 0;const s=100*Math.max(0,Math.min(e,a))-t*a;return s<0?0:Math.floor(s/t)}function ae(e,a){const t={};for(const n of ue)t[n]={target:n,classesNeeded:ee(e,a,n),canBunk:te(e,a,n)};return t}function me(e,a){if(a<=0)return{headline:"No classes recorded yet",detail:"Attendance advice appears once classes are marked.",isSafe:!0,canBunk75:0,needed75:0};const t=Math.max(0,Math.min(e,a)),n=E(t,a)??0,s=te(t,a,75),r=ee(t,a,75);if(n>=75){if(s>0){const o=s===1?"class":"classes";return{headline:`Safe to skip ${s} ${o}`,detail:`You stay at or above 75% after missing ${s} ${o}.`,isSafe:!0,canBunk75:s,needed75:0}}return{headline:"Right on the 75% line",detail:"Attend the next class to keep your buffer safe.",isSafe:!0,canBunk75:0,needed75:0}}return{headline:`Attend next ${r} ${r===1?"class":"classes"}`,detail:"Consecutive attendance needed to reach 75%.",isSafe:!1,canBunk75:0,needed75:r}}function pe(e,a,t,n,s=70){const r=Math.max(0,a),c=Math.max(0,Math.min(e,r)),o=Math.max(0,t),u=Math.max(0,n),g=E(c,r),d=c+o,f=r+o+u,i=E(d,f),p=(i??0)-(g??0);return{projectedPresent:d,projectedTotal:f,projectedPercentage:i,delta:p,health:q(i,s),thresholds:ae(d,f)}}function he(e,a,t){const n=o=>/^[=+\-@\t\r]/.test(o)?`'${o}`:o,s=o=>`"${n(o).replace(/"/g,'""')}"`,r=["Subject,Present,Absent,Total,Percentage"];for(const o of e)r.push(`${s(o.name)},${o.present},${o.absent},${o.total},${s(P(E(o.present,o.total)))}`);const c=Math.max(0,t-a);return r.push(`"Overall",${a},${c},${t},${s(P(E(a,t)))}`),r.join(`
`)}const M="lloyd_pwa_theme",k=document.getElementById("app");let v=null,$=!1,y=null,N=0,D=0,x=75,b=new Date(new Date().getFullYear(),new Date().getMonth(),1),L=ne(new Date),A=!1,O="",F="all",j=!1;function ne(e){return`${e.getFullYear()}-${String(e.getMonth()+1).padStart(2,"0")}-${String(e.getDate()).padStart(2,"0")}`}function h(e){return e.replace(/[&<>"']/g,a=>{switch(a){case"&":return"&amp;";case"<":return"&lt;";case">":return"&gt;";case'"':return"&quot;";case"'":return"&#39;";default:return a}})}function H(e){const a=e==="dark"?"dark":"light";document.documentElement.setAttribute("data-theme",a);const t=document.querySelector('meta[name="theme-color"]');t&&t.setAttribute("content",a==="dark"?"#121110":"#FBF7F2")}function fe(){const e=window.location.pathname.replace(/\/+$/,"")||"/";return e==="/calendar"?"calendar":e==="/simulator"?"simulator":e==="/profile"?"profile":"dashboard"}function se(e){const a=e==="dashboard"?"/":`/${e}`;window.location.pathname!==a&&window.history.pushState({},"",a),m()}function J(e){let a=0,t=0;if(e){for(const r of e.months)a+=r.present,t+=r.total;if(t===0&&e.records.length>0)for(const r of e.records){const c=r.status.trim().toLowerCase();c==="present"?(a+=1,t+=1):c==="absent"&&(t+=1)}}const n=new Map;for(const r of e?.records??[]){const c=r.status.trim().toLowerCase();if(c!=="present"&&c!=="absent")continue;const o=r.subjectId?`id_${r.subjectId}`:r.subjectName.trim().toLowerCase(),u=n.get(o)??{name:r.subjectName||"Unnamed subject",present:0,absent:0,total:0};c==="present"&&(u.present+=1),c==="absent"&&(u.absent+=1),u.total=u.present+u.absent,n.set(o,u)}const s=[...n.values()].sort((r,c)=>r.name.localeCompare(c.name));return{present:a,total:t,absent:Math.max(0,t-a),subjects:s}}function re(e,a,t=122){const n=(t-14)/2,s=2*Math.PI*n,r=e===null?0:Math.max(0,Math.min(1,e/100)),c={healthy:"var(--att-healthy)",borderline:"var(--att-borderline)",critical:"var(--att-critical)",unrecorded:"var(--att-unrecorded)"};return`
    <svg width="${t}" height="${t}" viewBox="0 0 ${t} ${t}" role="img" aria-label="Overall attendance ${h(P(e))}">
      <circle cx="${t/2}" cy="${t/2}" r="${n}" fill="none" stroke="var(--md-surface-highest)" stroke-width="11" />
      <circle cx="${t/2}" cy="${t/2}" r="${n}" fill="none" stroke="${c[a]??"var(--att-unrecorded)"}" stroke-width="11"
        stroke-linecap="round" stroke-dasharray="${s}" stroke-dashoffset="${s*(1-r)}"
        transform="rotate(-90 ${t/2} ${t/2})" />
      <text x="50%" y="52%" dominant-baseline="middle" text-anchor="middle"
        fill="var(--md-on-surface)" font-size="22" font-weight="800" class="tabular">${h(P(e))}</text>
    </svg>
  `}function ge(){const e=localStorage.getItem(M)==="dark"?"dark":"light",a=e==="dark"?"light":"dark";k.innerHTML=`
    <main id="main-content" class="app-shell" style="max-width:440px; padding-top:28px;">
      <div class="row" style="margin-bottom:14px;">
        <span style="font-size:0.82rem; font-weight:700; color:var(--md-on-surface-variant);">Student Companion</span>
        <div class="topbar-actions">
          <button type="button" class="theme-pill" id="login-theme-toggle" aria-label="Switch theme">${e==="dark"?"Light mode":"Dark mode"}</button>
          <a class="theme-pill" style="display:inline-flex; align-items:center; text-decoration:none;" href="/download/" aria-label="Download Android app">APK</a>
        </div>
      </div>
      <div class="login-card stack">
        <div style="text-align:center;">
          <h1 class="topbar-title" style="font-size:1.65rem; letter-spacing:-0.03em;">Lloyd Attendance</h1>
          <p style="margin:6px 0 0; color:var(--md-on-surface-variant); font-size:0.9rem;">
            Sign in with your college ERP credentials. Your password is never stored.
          </p>
        </div>
        ${y?`<div class="error-box" role="alert" aria-live="polite">${h(y)}</div>`:""}
        <form id="login-form" class="stack">
          <div class="field">
            <label for="erp-user">Admission number</label>
            <input id="erp-user" name="username" class="input" autocomplete="username" spellcheck="false" required placeholder="Enter admission number…" />
          </div>
          <div class="field">
            <label for="erp-pass">Password</label>
            <input id="erp-pass" name="password" type="password" class="input" autocomplete="current-password" required placeholder="Enter password…" />
          </div>
          <label style="display:flex; align-items:center; gap:8px; font-size:0.88rem;">
            <input id="erp-persist" type="checkbox" /> Keep me signed in on this device
          </label>
          <button type="submit" class="btn btn-primary" style="min-height:48px;" ${$?"disabled":""}>
            ${$?"Signing in…":"Sign in"}
          </button>
        </form>
      </div>
    </main>
  `,document.getElementById("login-theme-toggle")?.addEventListener("click",()=>{localStorage.setItem(M,a),H(a),m()}),document.getElementById("login-form")?.addEventListener("submit",async t=>{t.preventDefault();const n=document.getElementById("erp-user").value,s=document.getElementById("erp-pass").value,r=document.getElementById("erp-persist").checked;$=!0,y=null,m();try{await le(n,s,r),await W(),se("dashboard")}catch(c){y=c instanceof Error?c.message:"Unable to sign in.",$=!1,m()}})}function be(){const{present:e,total:a,absent:t,subjects:n}=J(v),s=E(e,a),r=q(s),c=me(e,a),o=r==="healthy"?"SAFE":r==="borderline"?"BORDERLINE":r==="critical"?"SHORTAGE":"NO DATA";return`
    ${v&&!v.isHistoryComplete?'<div class="notice">Partial history loaded. Older records beyond the sync cap may not appear.</div>':""}
    <section class="card card-tonal hero-depth">
      <div class="hero-grid">
        ${re(s,r)}
        <div class="stack" style="gap:8px;">
          <div class="row" style="align-items:center;">
            <span class="badge badge-${r}">${o}</span>
          </div>
          <h2 style="margin:0; font-size:1.2rem;">${h(c.headline)}</h2>
          <p style="margin:0; color:var(--md-on-surface-variant); font-size:0.9rem;">${h(c.detail)}</p>
        </div>
      </div>
      <div class="metrics-row tabular">
        <div class="metric-box"><div class="metric-val" style="color:var(--att-healthy);">${e}</div><div class="metric-lbl">Present</div></div>
        <div class="metric-box"><div class="metric-val" style="color:var(--att-critical);">${t}</div><div class="metric-lbl">Absent</div></div>
        <div class="metric-box"><div class="metric-val">${a}</div><div class="metric-lbl">Total</div></div>
      </div>
    </section>

    <section class="stack">
      <div class="row">
        <h2 style="margin:0; font-size:1.1rem;">Course subjects</h2>
        <span class="tabular" style="color:var(--md-on-surface-variant); font-size:0.88rem;">${n.length}</span>
      </div>
      ${n.length===0?'<div class="card" style="text-align:center; color:var(--md-on-surface-variant);">No subjects recorded yet.</div>':n.map(u=>{const g=E(u.present,u.total),d=q(g),f=ae(u.present,u.total)[75],i=f.classesNeeded>0?`Need ${f.classesNeeded}`:`Buffer ${f.canBunk}`,p=d==="healthy"?"var(--att-healthy)":d==="borderline"?"var(--att-borderline)":"var(--att-critical)";return`
                  <article class="card">
                    <div class="row">
                      <strong style="overflow-wrap:anywhere;">${h(u.name)}</strong>
                      <span class="tabular" style="font-weight:800; color:${p};">${h(P(g))}</span>
                    </div>
                    <div class="progress-track"><div class="progress-fill" style="width:${Math.min(100,g??0)}%; background:${p};"></div></div>
                    <div class="row" style="margin-top:8px; font-size:0.82rem; color:var(--md-on-surface-variant);">
                      <span class="tabular">${u.present}/${u.total} attended</span>
                      <span style="color:${p}; font-weight:700;">${i}</span>
                    </div>
                  </article>
                `}).join("")}
    </section>
  `}function ve(){const e=v?.records??[],a=`${b.getFullYear()}-${String(b.getMonth()+1).padStart(2,"0")}`,t=new Map;let n=0,s=0;for(const i of e){if(!i.attendanceDate.startsWith(a))continue;const p=t.get(i.attendanceDate)??{present:0,absent:0,total:0},l=i.status.trim().toLowerCase();l==="present"?(p.present+=1,p.total+=1,n+=1):l==="absent"&&(p.absent+=1,p.total+=1,s+=1),t.set(i.attendanceDate,p)}const c=(new Date(b.getFullYear(),b.getMonth(),1).getDay()+6)%7,o=new Date(b.getFullYear(),b.getMonth()+1,0).getDate(),u=ne(new Date),g=new Intl.DateTimeFormat(void 0,{month:"long",year:"numeric"}).format(b),d=[];for(let i=0;i<c;i+=1)d.push("<div></div>");for(let i=1;i<=o;i+=1){const p=`${a}-${String(i).padStart(2,"0")}`,l=t.get(p),B=!l||l.total===0?"":l.present>0&&l.absent===0?"present":l.absent>0&&l.present===0?"absent":"mixed",_=p===L?"selected":"",oe=p===u?"today":"";d.push(`
      <button type="button" class="cal-day ${B} ${_} ${oe} tabular" data-date="${p}" aria-label="${p}">
        <span>${i}</span>
        ${l&&l.total>0?`<span class="cal-day-sub">${l.present}/${l.total}</span>`:""}
      </button>
    `)}const f=e.filter(i=>i.attendanceDate===L);return`
    <section class="card card-tonal stack">
      <div class="row">
        <button type="button" class="btn btn-icon" id="cal-prev" aria-label="Previous month">‹</button>
        <div style="text-align:center;">
          <strong>${h(g)}</strong>
          <div class="tabular" style="font-size:0.78rem; color:var(--md-on-surface-variant);">${n} present · ${s} absent</div>
        </div>
        <button type="button" class="btn btn-icon" id="cal-next" aria-label="Next month">›</button>
      </div>
      <div class="cal-grid">
        ${["M","T","W","T","F","S","S"].map(i=>`<div class="cal-head">${i}</div>`).join("")}
        ${d.join("")}
      </div>
    </section>

    <section class="stack">
      <div class="row">
        <h2 style="margin:0; font-size:1.05rem;">${h(L)}</h2>
        <button type="button" class="btn btn-outlined" id="open-search">Search &amp; Filter</button>
      </div>
      ${f.length===0?'<div class="card" style="text-align:center; color:var(--md-on-surface-variant);">No lectures marked on this day.</div>':f.map(i=>{const p=i.status.trim().toLowerCase(),l=p==="present"?"healthy":p==="absent"?"critical":"unrecorded";return`
                  <article class="card row">
                    <div>
                      <strong>${h(i.subjectName||"Unknown subject")}</strong>
                      ${i.lectureNo?`<div style="font-size:0.82rem; color:var(--md-on-surface-variant);">Lecture #${h(i.lectureNo)}</div>`:""}
                    </div>
                    <span class="badge badge-${l}">${h(i.status.toUpperCase())}</span>
                  </article>
                `}).join("")}
    </section>
  `}function ye(){const{present:e,total:a}=J(v),t=pe(e,a,N,D),n=t.thresholds[x],s=t.delta>=0?`+${t.delta.toFixed(1)}%`:`${t.delta.toFixed(1)}%`;return`
    <section class="card card-tonal stack" style="justify-items:center; text-align:center;">
      ${re(t.projectedPercentage,t.health,144)}
      <div class="tabular" style="font-weight:700;">${t.projectedPresent} / ${t.projectedTotal} classes (${s})</div>
      <div class="chips" role="group" aria-label="Target threshold">
        ${[75,80,85,90].map(r=>`<button type="button" class="chip" data-target="${r}" aria-pressed="${x===r}">${r}%</button>`).join("")}
      </div>
      <p style="margin:0; color:var(--md-on-surface-variant); font-size:0.9rem;">
        ${n.classesNeeded>0?`Attend next ${n.classesNeeded} consecutive classes to reach ${x}%.`:`Safe to skip ${n.canBunk} classes while staying at or above ${x}%.`}
      </p>
    </section>
    <section class="card stack">
      <div class="field">
        <label for="sim-p">Future classes attended: <strong class="tabular">+${N}</strong></label>
        <input id="sim-p" type="range" min="0" max="40" value="${N}" />
      </div>
      <div class="field">
        <label for="sim-a">Future classes missed: <strong class="tabular">+${D}</strong></label>
        <input id="sim-a" type="range" min="0" max="40" value="${D}" />
      </div>
      <button type="button" class="btn btn-outlined" id="sim-reset">Reset simulation</button>
    </section>
  `}function $e(){const e=v?.profile,a=localStorage.getItem(M)||"system";return`
    <section class="card card-tonal stack" style="gap:4px;">
      <h2 style="margin:0; font-size:1.25rem;">${h(e?.name||"--")}</h2>
      ${e?.admissionNo?`<div style="color:var(--md-on-surface-variant); font-size:0.9rem;">${h(e.admissionNo)}</div>`:""}
      ${[e?.course,e?.branch,e?.semester].filter(Boolean).length?`<div style="color:var(--md-on-surface-variant); font-size:0.88rem;">${h([e?.course,e?.branch,e?.semester].filter(Boolean).join(" · "))}</div>`:""}
      ${[e?.section?`Section ${e.section}`:"",e?.email??""].filter(Boolean).length?`<div style="color:var(--md-on-surface-variant); font-size:0.86rem;">${h([e?.section?`Section ${e.section}`:"",e?.email??""].filter(Boolean).join(" · "))}</div>`:""}
    </section>
    <section class="card stack">
      <strong>Appearance</strong>
      <div class="chips" role="group" aria-label="Theme mode">
        ${["system","light","dark"].map(t=>`<button type="button" class="chip" data-theme-choice="${t}" aria-pressed="${a===t}">${t[0].toUpperCase()}${t.slice(1)}</button>`).join("")}
      </div>
    </section>
    <section class="card stack">
      <button type="button" class="btn btn-tonal" id="export-csv">Export Attendance CSV</button>
      <a class="btn btn-outlined" href="/download/">Download Android App (APK)</a>
      <button type="button" class="btn btn-outlined" id="sign-out" style="color:var(--md-error); border-color:var(--md-error);">Sign out</button>
    </section>
  `}function we(){const e=O.trim().toLowerCase(),a=(v?.records??[]).filter(t=>{const n=t.status.trim().toLowerCase();return F==="present"&&n!=="present"||F==="absent"&&n!=="absent"?!1:e?t.subjectName.toLowerCase().includes(e)||t.attendanceDate.includes(e):!0});return`
    <div class="dialog-backdrop" id="search-backdrop" role="dialog" aria-modal="true" aria-label="Search all classes">
      <div class="sheet stack">
        <div class="row">
          <h2 style="margin:0; font-size:1.15rem;">Search all classes</h2>
          <button type="button" class="btn btn-icon" id="close-search" aria-label="Close search">×</button>
        </div>
        <input id="search-input" class="input" type="search" value="${h(O)}" placeholder="Subject or YYYY-MM-DD…" />
        <div class="chips">
          ${["all","present","absent"].map(t=>`<button type="button" class="chip" data-status="${t}" aria-pressed="${F===t}">${t[0].toUpperCase()}${t.slice(1)}</button>`).join("")}
        </div>
        <div class="stack" style="max-height:46svh; overflow:auto;">
          ${a.length===0?'<div style="text-align:center; padding:16px; color:var(--md-on-surface-variant);">No matching classes found.</div>':a.slice(0,100).map(t=>{const n=t.status.trim().toLowerCase(),s=n==="present"?"healthy":n==="absent"?"critical":"unrecorded",r=/^\d{4}-\d{2}-\d{2}$/.test(t.attendanceDate)?t.attendanceDate:"";return`
                      <button type="button" class="card row" style="text-align:left; cursor:pointer; width:100%;" data-jump-date="${h(r)}">
                        <div>
                          <strong>${h(t.subjectName||"Unknown")}</strong>
                          <div style="font-size:0.8rem; color:var(--md-on-surface-variant);" class="tabular">${h(t.attendanceDate)}</div>
                        </div>
                        <span class="badge badge-${s}">${h(t.status.toUpperCase())}</span>
                      </button>
                    `}).join("")}
        </div>
      </div>
    </div>
  `}function ke(){return`
    <div class="dialog-backdrop" id="quick-backdrop" role="dialog" aria-modal="true" aria-label="Quick actions">
      <div class="sheet stack">
        <div class="row">
          <h2 style="margin:0; font-size:1.15rem;">Quick actions</h2>
          <button type="button" class="btn btn-icon" id="close-quick" aria-label="Close quick actions">×</button>
        </div>
        <button type="button" class="btn btn-tonal" data-nav="calendar">Open Calendar &amp; Search</button>
        <button type="button" class="btn btn-tonal" data-nav="simulator">Open Bunk Simulator</button>
        <button type="button" class="btn btn-outlined" id="quick-csv">Export Attendance CSV</button>
        <a class="btn btn-outlined" href="/download/">Download Android APK</a>
      </div>
    </div>
  `}function m(){if(!z()){ge();return}const e=fe(),a={dashboard:v?.profile.name||"Overview",calendar:"Calendar",simulator:"Simulator",profile:"Profile"};k.innerHTML=`
    <main id="main-content" class="app-shell stack">
      <header class="topbar">
        <h1 class="topbar-title">${h(a[e])}</h1>
        <div class="topbar-actions">
          <a class="btn btn-outlined" href="/download/">App</a>
          <button type="button" class="btn btn-tonal" id="refresh-btn" ${$?"disabled":""}>${$?"Syncing…":"Sync"}</button>
          <button type="button" class="btn btn-icon" id="open-quick" aria-label="Quick actions">⊞</button>
        </div>
      </header>
      ${y?`<div class="error-box" role="alert" aria-live="polite">${h(y)}</div>`:""}
      ${$&&!v?'<div class="card" style="text-align:center;">Loading attendance…</div>':""}
      ${e==="dashboard"?be():e==="calendar"?ve():e==="simulator"?ye():$e()}
    </main>
    <nav class="bottom-nav" aria-label="Main navigation">
      <div class="bottom-nav-inner">
        ${["dashboard","calendar","simulator","profile"].map(t=>{const n=t[0].toUpperCase()+t.slice(1);return`<a class="nav-link" href="${t==="dashboard"?"/":`/${t}`}" data-nav="${t}" ${e===t?'aria-current="page"':""}><span>${n}</span></a>`}).join("")}
      </div>
    </nav>
    ${A?we():""}
    ${j?ke():""}
  `,Se()}function X(){if(!v)return;const{present:e,total:a,subjects:t}=J(v),n=he(t,e,a),s=new Blob([n],{type:"text/csv;charset=utf-8"}),r=URL.createObjectURL(s),c=document.createElement("a");c.href=r,c.download="attendance_report.csv",c.click(),setTimeout(()=>URL.revokeObjectURL(r),1e3)}function Se(){k.querySelectorAll("[data-nav]").forEach(e=>{e.addEventListener("click",a=>{a.preventDefault(),j=!1,se(e.dataset.nav)})}),document.getElementById("refresh-btn")?.addEventListener("click",()=>W()),document.getElementById("open-quick")?.addEventListener("click",()=>{j=!0,m()}),document.getElementById("close-quick")?.addEventListener("click",()=>{j=!1,m()}),document.getElementById("quick-backdrop")?.addEventListener("click",e=>{e.target===e.currentTarget&&(j=!1,m())}),document.getElementById("quick-csv")?.addEventListener("click",X),document.getElementById("cal-prev")?.addEventListener("click",()=>{b=new Date(b.getFullYear(),b.getMonth()-1,1),m()}),document.getElementById("cal-next")?.addEventListener("click",()=>{b=new Date(b.getFullYear(),b.getMonth()+1,1),m()}),k.querySelectorAll("[data-date]").forEach(e=>{e.addEventListener("click",()=>{L=e.dataset.date,m()})}),document.getElementById("open-search")?.addEventListener("click",()=>{A=!0,m()}),document.getElementById("close-search")?.addEventListener("click",()=>{A=!1,m()}),document.getElementById("search-backdrop")?.addEventListener("click",e=>{e.target===e.currentTarget&&(A=!1,m())}),document.getElementById("search-input")?.addEventListener("input",e=>{const a=e.target,t=a.selectionStart??a.value.length;O=a.value,m();const n=document.getElementById("search-input");n?.focus(),n?.setSelectionRange(t,t)}),k.querySelectorAll("[data-status]").forEach(e=>{e.addEventListener("click",()=>{F=e.dataset.status,m()})}),k.querySelectorAll("[data-jump-date]").forEach(e=>{e.addEventListener("click",()=>{const a=e.dataset.jumpDate??"";if(!/^\d{4}-\d{2}-\d{2}$/.test(a))return;const[t,n]=a.split("-").map(Number);b=new Date(t,n-1,1),L=a,A=!1,m()})}),document.getElementById("sim-p")?.addEventListener("change",e=>{N=Number(e.target.value),m()}),document.getElementById("sim-a")?.addEventListener("change",e=>{D=Number(e.target.value),m()}),document.getElementById("sim-reset")?.addEventListener("click",()=>{N=0,D=0,m()}),k.querySelectorAll("[data-target]").forEach(e=>{e.addEventListener("click",()=>{x=Number(e.dataset.target),m()})}),k.querySelectorAll("[data-theme-choice]").forEach(e=>{e.addEventListener("click",()=>{const a=e.dataset.themeChoice;localStorage.setItem(M,a),H(a),m()})}),document.getElementById("export-csv")?.addEventListener("click",X),document.getElementById("sign-out")?.addEventListener("click",()=>{K(),v=null,y=null,m()})}async function W(){if(z()){$=!0,y=null,m();try{v=await de()}catch(e){e instanceof Error&&e.message==="AUTH_EXPIRED"?(K(),v=null,y="Session expired. Please sign in again."):y=e instanceof Error?e.message:"Unable to sync attendance."}finally{$=!1,m()}}}window.addEventListener("popstate",()=>m());H(localStorage.getItem(M)||"light");"serviceWorker"in navigator&&navigator.serviceWorker.register("/sw.js").catch(()=>{});z()?W():m();
