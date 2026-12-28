// Variables used by Scriptable.
// These must be at the very top of the file. Do not edit.
// icon-color: teal; icon-glyph: graduation-cap;

/**
 * Lloyd College ERP Attendance iOS Widget (M3 Expressive Warm Palette)
 *
 * Security:
 * - Zero hardcoded passwords. On first interactive run inside Scriptable,
 *   prompts securely via Alert and stores ONLY session tokens in iOS Keychain.
 * - Uses persistent per-install UUID in Keychain and POST /auth/refresh.
 */

const API_BASE = "https://erp.lloydcollege.in/api";
const KEYCHAIN_ACCESS = "lloyd_erp_access_token";
const KEYCHAIN_REFRESH = "lloyd_erp_refresh_token";
const KEYCHAIN_DEVICE_ID = "lloyd_erp_device_id";

// Unified M3 Expressive Brand Palette (Honey Bronze, Linen, Cotton Rose, Muted Teal, Light Coral)
const MD3 = {
  surface: Color.dynamic(new Color("#FDFBF7"), new Color("#0D1117")),
  surfaceContainer: Color.dynamic(new Color("#F7EDE2"), new Color("#212A36")),
  primary: Color.dynamic(new Color("#2E7D6F"), new Color("#34D399")),
  secondary: Color.dynamic(new Color("#B45309"), new Color("#FBBF24")),
  critical: Color.dynamic(new Color("#DC2626"), new Color("#F87171")),
  onSurface: Color.dynamic(new Color("#2B2D42"), new Color("#F3F4F6")),
  onSurfaceVariant: Color.dynamic(new Color("#5A626D"), new Color("#A0AEC0")),
  unrecorded: Color.dynamic(new Color("#64748B"), new Color("#94A3B8")),
  healthyBg: Color.dynamic(new Color("#D4EAE5"), new Color("#064E3B")),
  borderlineBg: Color.dynamic(new Color("#FEF3C7"), new Color("#451A03")),
  criticalBg: Color.dynamic(new Color("#FEE2E2"), new Color("#450A0A"))
};

function getOrCreateDeviceId() {
  if (Keychain.contains(KEYCHAIN_DEVICE_ID)) {
    const existing = Keychain.get(KEYCHAIN_DEVICE_ID);
    if (existing && existing.trim().length > 0) return existing.trim();
  }
  const fresh = typeof UUID !== "undefined" ? UUID.string() : `ios-${Date.now()}-${Math.random().toString(16).slice(2, 10)}`;
  Keychain.set(KEYCHAIN_DEVICE_ID, fresh);
  return fresh;
}

async function safeLoadJson(req) {
  const raw = await req.loadString();
  const statusCode = req.response ? req.response.statusCode : 0;
  let json = null;
  if (raw && raw.trim().length > 0) {
    try {
      json = JSON.parse(raw);
    } catch (_) {
      json = null;
    }
  }
  return { statusCode, json };
}

async function promptCredentialsAndLogin() {
  if (config.runsInWidget) {
    throw new Error("Open script in Scriptable to sign in.");
  }

  const alert = new Alert();
  alert.title = "Lloyd ERP Sign In";
  alert.message = "Password is used once to obtain Keychain tokens and is not saved.";
  alert.addTextField("Admission Number");
  alert.addSecureTextField("Password");
  alert.addAction("Sign In");
  alert.addCancelAction("Cancel");

  const choice = await alert.presentAlert();
  if (choice === -1) throw new Error("Sign-in cancelled.");

  const username = alert.textFieldValue(0).trim();
  const password = alert.textFieldValue(1);
  if (!username || !password) throw new Error("Enter both admission number and password.");

  const req = new Request(`${API_BASE}/auth/login`);
  req.method = "POST";
  req.headers = { "Content-Type": "application/json", Accept: "application/json" };
  req.body = JSON.stringify({
    username,
    password,
    device_id: getOrCreateDeviceId(),
    app_version: "2.0.0",
    timezone: "Asia/Kolkata",
    browser_name: "Scriptable",
    browser_version: "2.0.0",
    os_name: "iOS",
    device_type: "mobile"
  });

  const { statusCode, json } = await safeLoadJson(req);
  if (statusCode !== 200 || !json?.data?.access_token) {
    throw new Error(json?.message || `Sign-in failed (HTTP ${statusCode || "network"}).`);
  }

  Keychain.set(KEYCHAIN_ACCESS, json.data.access_token);
  if (json.data.refresh_token) {
    Keychain.set(KEYCHAIN_REFRESH, json.data.refresh_token);
  }
  return json.data.access_token;
}

/**
 * Returns { status: 'ok', token } | { status: 'expired' } | { status: 'transient' }.
 * Transient errors never wipe Keychain tokens or prompt re-login.
 */
async function refreshAccessToken() {
  if (!Keychain.contains(KEYCHAIN_REFRESH)) return { status: "expired", token: null };
  const refresh = Keychain.get(KEYCHAIN_REFRESH);
  if (!refresh) return { status: "expired", token: null };

  const req = new Request(`${API_BASE}/auth/refresh`);
  req.method = "POST";
  req.headers = { "Content-Type": "application/json", Accept: "application/json" };
  req.body = JSON.stringify({ refresh_token: refresh });

  try {
    const { statusCode, json } = await safeLoadJson(req);
    if (statusCode === 401 || statusCode === 403) {
      if (Keychain.contains(KEYCHAIN_ACCESS)) Keychain.remove(KEYCHAIN_ACCESS);
      if (Keychain.contains(KEYCHAIN_REFRESH)) Keychain.remove(KEYCHAIN_REFRESH);
      return { status: "expired", token: null };
    }
    if (statusCode === 200 && json?.data?.access_token) {
      Keychain.set(KEYCHAIN_ACCESS, json.data.access_token);
      if (json.data.refresh_token) Keychain.set(KEYCHAIN_REFRESH, json.data.refresh_token);
      return { status: "ok", token: json.data.access_token };
    }
    return { status: "transient", token: null };
  } catch (_) {
    return { status: "transient", token: null };
  }
}

async function getAccessToken() {
  if (Keychain.contains(KEYCHAIN_ACCESS)) {
    const tok = Keychain.get(KEYCHAIN_ACCESS);
    if (tok && tok.length > 10) return tok;
  }
  const renewed = await refreshAccessToken();
  if (renewed.status === "ok" && renewed.token) return renewed.token;
  if (renewed.status === "transient") {
    throw new Error("Network temporarily unavailable.");
  }
  return promptCredentialsAndLogin();
}

async function fetchAttendance() {
  let token = await getAccessToken();

  const requestMonthly = async (bearer) => {
    const req = new Request(`${API_BASE}/student/me/monthly-attendance`);
    req.headers = { Authorization: `Bearer ${bearer}`, Accept: "application/json" };
    return safeLoadJson(req);
  };

  let { statusCode, json } = await requestMonthly(token);
  if (statusCode === 401) {
    const renewed = await refreshAccessToken();
    if (renewed.status === "ok" && renewed.token) {
      token = renewed.token;
    } else if (renewed.status === "transient") {
      throw new Error("Network temporarily unavailable.");
    } else {
      token = await promptCredentialsAndLogin();
    }
    ({ statusCode, json } = await requestMonthly(token));
  }
  if (statusCode !== 200 || !json) {
    throw new Error(`HTTP ${statusCode}`);
  }

  let present = 0;
  let total = 0;
  const months = json?.data?.months || [];
  for (const m of months) {
    present += Number(m.present || 0);
    total += Number(m.total || 0);
  }
  return { present, total, pct: total > 0 ? (present / total) * 100 : null };
}

async function createWidget() {
  const widget = new ListWidget();
  widget.backgroundColor = MD3.surface;
  widget.setPadding(14, 16, 14, 16);

  const header = widget.addStack();
  header.centerAlignContent();
  const title = header.addText("LLOYD ATTENDANCE");
  title.font = Font.boldSystemFont(11);
  title.textColor = MD3.primary;
  header.addSpacer();
  const timeText = header.addDate(new Date());
  timeText.applyTimeStyle();
  timeText.font = Font.systemFont(10);
  timeText.textColor = MD3.onSurfaceVariant;

  widget.addSpacer(8);

  try {
    const data = await fetchAttendance();
    let accent = MD3.unrecorded;
    let pillBg = MD3.surfaceContainer;
    let badge = "NO DATA";
    let pctLabel = "--.-%";
    let advice = "No classes recorded yet";

    if (data.pct !== null) {
      pctLabel = `${data.pct.toFixed(1)}%`;
      if (data.pct >= 75.0) {
        accent = MD3.primary;
        pillBg = MD3.healthyBg;
        badge = "SAFE";
        const skip = Math.max(0, Math.floor((100 * data.present - 75 * data.total) / 75));
        advice = skip > 0 ? `Safe to skip ${skip} class${skip === 1 ? "" : "es"}` : "Right on the 75% line";
      } else if (data.pct >= 70.0) {
        accent = MD3.secondary;
        pillBg = MD3.borderlineBg;
        badge = "BORDERLINE";
        const need = Math.max(0, Math.ceil((75 * data.total - 100 * data.present) / 25));
        advice = `Attend next ${need} class${need === 1 ? "" : "es"}`;
      } else {
        accent = MD3.critical;
        pillBg = MD3.criticalBg;
        badge = "SHORTAGE";
        const need = Math.max(0, Math.ceil((75 * data.total - 100 * data.present) / 25));
        advice = `Shortage: attend next ${need}`;
      }
    }

    const row = widget.addStack();
    row.centerAlignContent();
    const pctText = row.addText(pctLabel);
    pctText.font = Font.boldSystemFont(32);
    pctText.textColor = accent;
    row.addSpacer(12);

    const meta = row.addStack();
    meta.layoutVertically();
    const badgeBox = meta.addStack();
    badgeBox.backgroundColor = pillBg;
    badgeBox.cornerRadius = 999;
    badgeBox.setPadding(3, 8, 3, 8);
    const badgeText = badgeBox.addText(badge);
    badgeText.font = Font.boldSystemFont(9);
    badgeText.textColor = accent;

    meta.addSpacer(4);
    const counts = meta.addText(data.total > 0 ? `${data.present} / ${data.total} attended` : "0 / 0 recorded");
    counts.font = Font.systemFont(11);
    counts.textColor = MD3.onSurfaceVariant;

    widget.addSpacer(10);
    const banner = widget.addStack();
    banner.backgroundColor = MD3.surfaceContainer;
    banner.cornerRadius = 10;
    banner.setPadding(7, 10, 7, 10);
    const adviceText = banner.addText(advice);
    adviceText.font = Font.semiboldSystemFont(11);
    adviceText.textColor = MD3.onSurface;
  } catch (err) {
    const t = widget.addText("Sign-in required");
    t.font = Font.boldSystemFont(13);
    t.textColor = MD3.critical;
    widget.addSpacer(4);
    const sub = widget.addText(String(err.message || "Run inside Scriptable to sign in."));
    sub.font = Font.systemFont(10);
    sub.textColor = MD3.onSurfaceVariant;
  }

  return widget;
}

async function run() {
  const widget = await createWidget();
  if (config.runsInWidget) {
    Scriptable.setWidget(widget);
  } else {
    widget.presentMedium();
  }
  Scriptable.complete();
}

run();
