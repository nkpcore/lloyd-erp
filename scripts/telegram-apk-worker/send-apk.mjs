import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SCRIPT_DIR = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(SCRIPT_DIR, '..', '..');
const DEFAULT_APK_PATH = path.join(
  REPO_ROOT,
  'flutter_app',
  'build',
  'app',
  'outputs',
  'flutter-apk',
  'app-release.apk',
);
const DEFAULT_ENV_PATH = path.join(REPO_ROOT, '.env.telegram.local');
const STATE_PATH = path.join(SCRIPT_DIR, '.last-sent.json');
const TELEGRAM_MAX_BYTES = 50 * 1024 * 1024; // Bot API sendDocument hard limit
const MIN_APK_BYTES = 1 * 1024 * 1024; // Ignore empty/truncated stub files
const POLL_INTERVAL_MS = 5000;
const STABLE_DELAY_MS = 2000;

function parseArgs(argv) {
  const opts = {
    apkPath: DEFAULT_APK_PATH,
    envPath: DEFAULT_ENV_PATH,
    watch: false,
    once: false,
    force: false,
    dryRun: false,
    getChatId: false,
    label: '',
  };
  for (let i = 0; i < argv.length; i++) {
    const arg = argv[i];
    if (arg === '--watch') opts.watch = true;
    else if (arg === '--once') opts.once = true;
    else if (arg === '--force') opts.force = true;
    else if (arg === '--dry-run') opts.dryRun = true;
    else if (arg === '--get-chat-id') opts.getChatId = true;
    else if (arg === '--file' && argv[i + 1]) opts.apkPath = path.resolve(argv[++i]);
    else if (arg === '--env' && argv[i + 1]) opts.envPath = path.resolve(argv[++i]);
    else if (arg === '--label' && argv[i + 1]) opts.label = argv[++i];
    else if (arg === '--help' || arg === '-h') {
      printHelp();
      process.exit(0);
    } else {
      throw new Error(`Unknown argument: ${arg}`);
    }
  }
  if (!opts.watch && !opts.once && !opts.getChatId) {
    opts.watch = true;
  }
  return opts;
}

function printHelp() {
  console.log(`Lloyd ERP Telegram APK Worker

Usage:
  node scripts/telegram-apk-worker/send-apk.mjs [options]

Options:
  --watch            Watch APK path and upload whenever a new build finishes (default)
  --once             Upload the current APK once (if changed or --force) and exit
  --force            Upload even if SHA-256 matches the last sent build
  --dry-run          Validate file, SHA-256, and caption without contacting Telegram
  --get-chat-id      List recent chat IDs that messaged your bot
  --file <path>      APK path (default: flutter_app/build/app/outputs/flutter-apk/app-release.apk)
  --env <path>       Optional env file (default: .env.telegram.local)
  --label <text>     Optional version/tag label to include in caption

Environment variables (or .env.telegram.local):
  TELEGRAM_BOT_TOKEN   Bot token from @BotFather
  TELEGRAM_CHAT_ID     Your numeric chat ID (run --get-chat-id to find it)
`);
}

function loadEnvFile(envPath) {
  if (!fs.existsSync(envPath)) return;
  const content = fs.readFileSync(envPath, 'utf8');
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eq = line.indexOf('=');
    if (eq <= 0) continue;
    const key = line.slice(0, eq).trim();
    if (!/^[A-Z0-9_]+$/.test(key) || process.env[key]) continue;
    let val = line.slice(eq + 1).trim();
    if ((val.startsWith('"') && val.endsWith('"')) || (val.startsWith("'") && val.endsWith("'"))) {
      val = val.slice(1, -1);
    }
    process.env[key] = val;
  }
}

function redactToken(text, token) {
  if (!token) return String(text);
  return String(text).split(token).join('[REDACTED]');
}

function requireToken() {
  const token = (process.env.TELEGRAM_BOT_TOKEN || '').trim();
  if (!token || !token.includes(':')) {
    throw new Error(
      'Missing or invalid TELEGRAM_BOT_TOKEN. Set it as an environment variable or in .env.telegram.local.',
    );
  }
  return token;
}

function requireChatId() {
  const chatId = (process.env.TELEGRAM_CHAT_ID || '').trim();
  if (!chatId || !/^(-?\d+|@[A-Za-z0-9_]{5,})$/.test(chatId)) {
    throw new Error(
      'Missing or invalid TELEGRAM_CHAT_ID. Message your bot in Telegram, then run with --get-chat-id.',
    );
  }
  return chatId;
}

function sleep(ms) {
  return new Promise((resolve) => setTimeout(resolve, ms));
}

function sha256File(filePath) {
  return new Promise((resolve, reject) => {
    const hash = crypto.createHash('sha256');
    const stream = fs.createReadStream(filePath);
    stream.on('data', (chunk) => hash.update(chunk));
    stream.on('end', () => resolve(hash.digest('hex')));
    stream.on('error', reject);
  });
}

function readState() {
  try {
    return JSON.parse(fs.readFileSync(STATE_PATH, 'utf8'));
  } catch {
    return {};
  }
}

function writeState(state) {
  fs.writeFileSync(STATE_PATH, `${JSON.stringify(state, null, 2)}\n`, 'utf8');
}

function formatIst(date) {
  return new Intl.DateTimeFormat('en-IN', {
    timeZone: 'Asia/Kolkata',
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(date);
}

function getGitSummary() {
  try {
    const branch = execFileSync('git', ['rev-parse', '--abbrev-ref', 'HEAD'], {
      cwd: REPO_ROOT,
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
    const commit = execFileSync('git', ['rev-parse', '--short', 'HEAD'], {
      cwd: REPO_ROOT,
      encoding: 'utf8',
      stdio: ['ignore', 'pipe', 'ignore'],
    }).trim();
    return `${branch}@${commit}`;
  } catch {
    return '';
  }
}

function buildCaption({ apkPath, sizeBytes, sha256, label }) {
  const sizeMb = (sizeBytes / (1024 * 1024)).toFixed(2);
  const gitRef = getGitSummary();
  const lines = [
    label ? `Lloyd Attendance APK · ${label}` : 'Lloyd Attendance APK (local build)',
    `File: ${path.basename(apkPath)}`,
    `Size: ${sizeMb} MB`,
    `SHA-256: ${sha256.slice(0, 16)}…`,
    ifText('Commit: ', gitRef),
    `Built: ${formatIst(new Date())} IST`,
  ].filter(Boolean);
  return lines.join('\n').slice(0, 1024);
}

function ifText(prefix, value) {
  return value ? `${prefix}${value}` : '';
}

async function waitForStableFile(filePath, maxWaitMs = 30000) {
  const deadline = Date.now() + maxWaitMs;
  let lastSig = '';
  while (Date.now() < deadline) {
    let stat;
    try {
      stat = fs.statSync(filePath);
    } catch {
      await sleep(STABLE_DELAY_MS);
      continue;
    }
    const sig = `${stat.size}:${Math.floor(stat.mtimeMs)}`;
    if (stat.size >= MIN_APK_BYTES && sig === lastSig) {
      return stat;
    }
    lastSig = sig;
    await sleep(STABLE_DELAY_MS);
  }
  return null;
}

async function telegramPost(token, method, buildBody) {
  const url = `https://api.telegram.org/bot${token}/${method}`;
  let lastErr;
  for (let attempt = 1; attempt <= 3; attempt++) {
    try {
      const resp = await fetch(url, {
        method: 'POST',
        body: buildBody(),
      });
      const json = await resp.json().catch(() => ({}));
      if (resp.ok && json.ok === true) {
        return json.result;
      }
      if (resp.status === 429 && json?.parameters?.retry_after && attempt < 3) {
        const waitSec = Math.min(Number(json.parameters.retry_after) || 5, 30);
        console.warn(`Rate limited by Telegram; retrying in ${waitSec}s...`);
        await sleep(waitSec * 1000);
        continue;
      }
      const desc = redactToken(json.description || `HTTP ${resp.status}`, token);
      lastErr = new Error(`Telegram ${method} failed: ${desc}`);
      if (resp.status >= 500 && attempt < 3) {
        await sleep(2000 * attempt);
        continue;
      }
      throw lastErr;
    } catch (err) {
      lastErr = new Error(redactToken(err?.message || err, token));
      if (attempt < 3) {
        await sleep(2000 * attempt);
        continue;
      }
    }
  }
  throw lastErr;
}

async function sendApk(opts, token, chatId) {
  const stat = await waitForStableFile(opts.apkPath, opts.once ? 10000 : 30000);
  if (!stat) {
    throw new Error(`APK not found or still changing: ${opts.apkPath}`);
  }
  if (stat.size > TELEGRAM_MAX_BYTES) {
    const mb = (stat.size / (1024 * 1024)).toFixed(2);
    throw new Error(`APK is ${mb} MB, exceeding Telegram Bot API's 50 MB sendDocument limit.`);
  }

  const sha256 = await sha256File(opts.apkPath);
  const state = readState();
  if (!opts.force && state.lastSha256 === sha256 && state.lastPath === opts.apkPath) {
    console.log(`Skipped (already sent SHA-256 ${sha256.slice(0, 12)}…). Use --force to resend.`);
    return false;
  }

  const caption = buildCaption({
    apkPath: opts.apkPath,
    sizeBytes: stat.size,
    sha256,
    label: opts.label,
  });

  if (opts.dryRun) {
    console.log('--- DRY RUN ---');
    console.log(caption);
    console.log(`Full SHA-256: ${sha256}`);
    return true;
  }

  const fileBytes = fs.readFileSync(opts.apkPath);
  const fileName = path.basename(opts.apkPath);
  console.log(`Uploading ${fileName} (${(stat.size / (1024 * 1024)).toFixed(2)} MB) to Telegram...`);

  await telegramPost(token, 'sendDocument', () => {
    const form = new FormData();
    form.append('chat_id', chatId);
    form.append('caption', caption);
    form.append('document', new Blob([fileBytes], { type: 'application/vnd.android.package-archive' }), fileName);
    return form;
  });

  writeState({
    lastPath: opts.apkPath,
    lastSha256: sha256,
    lastSizeBytes: stat.size,
    lastSentAt: new Date().toISOString(),
  });
  console.log(`Sent! SHA-256 ${sha256.slice(0, 12)}… delivered to Telegram.`);
  return true;
}

async function listChatIds(token) {
  const result = await telegramPost(token, 'getUpdates', () => new URLSearchParams());
  const seen = new Map();
  for (const update of Array.isArray(result) ? result : []) {
    const chat = update?.message?.chat || update?.channel_post?.chat || update?.my_chat_member?.chat;
    if (!chat || seen.has(chat.id)) continue;
    const label = [chat.type, chat.username ? `@${chat.username}` : '', chat.title || chat.first_name || '']
      .filter(Boolean)
      .join(' · ');
    seen.set(chat.id, label);
  }
  if (seen.size === 0) {
    console.log('No chats found yet. Open your bot in Telegram, send "hi", and re-run --get-chat-id.');
    return;
  }
  console.log('Recent chats (set TELEGRAM_CHAT_ID to your ID):');
  for (const [id, label] of seen) {
    console.log(`  ${id}  (${label})`);
  }
}

async function watchLoop(opts, token, chatId) {
  const watchDir = path.dirname(opts.apkPath);
  const targetName = path.basename(opts.apkPath).toLowerCase();
  fs.mkdirSync(watchDir, { recursive: true });

  let inFlight = false;
  let queued = false;
  let lastSeenSig = '';

  const currentSig = () => {
    try {
      const s = fs.statSync(opts.apkPath);
      return `${s.size}:${Math.floor(s.mtimeMs)}`;
    } catch {
      return '';
    }
  };

  const trigger = async (reason) => {
    if (inFlight) {
      queued = true;
      return;
    }
    inFlight = true;
    try {
      console.log(`Build change detected (${reason}); checking APK...`);
      await sendApk({ ...opts, once: false }, token, chatId);
      lastSeenSig = currentSig();
    } catch (err) {
      console.error(redactToken(err?.message || err, token));
    } finally {
      inFlight = false;
      if (queued) {
        queued = false;
        setTimeout(() => void trigger('queued change'), 1000);
      }
    }
  };

  // Seed baseline unless --force is specified.
  lastSeenSig = currentSig();
  if (opts.force && lastSeenSig) {
    await trigger('initial --force');
  } else if (lastSeenSig) {
    const state = readState();
    const initialSha = await sha256File(opts.apkPath).catch(() => '');
    if (initialSha && state.lastSha256 !== initialSha) {
      await trigger('unsent APK found on startup');
    }
  }

  console.log(`Watching ${opts.apkPath}`);
  console.log('Press Ctrl+C to stop.');

  const watcher = fs.watch(watchDir, (_event, filename) => {
    if (filename && filename.toString().toLowerCase() !== targetName) return;
    void trigger('fs.watch');
  });

  const poll = setInterval(() => {
    const sig = currentSig();
    if (sig && sig !== lastSeenSig) {
      lastSeenSig = sig;
      void trigger('poll');
    }
  }, POLL_INTERVAL_MS);

  const shutdown = () => {
    clearInterval(poll);
    watcher.close();
    console.log('\nStopped Telegram APK worker.');
    process.exit(0);
  };
  process.on('SIGINT', shutdown);
  process.on('SIGTERM', shutdown);
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  loadEnvFile(opts.envPath);

  if (opts.getChatId) {
    const token = requireToken();
    await listChatIds(token);
    return;
  }

  const token = opts.dryRun ? (process.env.TELEGRAM_BOT_TOKEN || '').trim() : requireToken();
  const chatId = opts.dryRun ? (process.env.TELEGRAM_CHAT_ID || '').trim() : requireChatId();

  if (opts.once) {
    await sendApk(opts, token, chatId);
    return;
  }
  await watchLoop(opts, token, chatId);
}

main().catch((err) => {
  const token = (process.env.TELEGRAM_BOT_TOKEN || '').trim();
  console.error(redactToken(err?.message || err, token));
  process.exit(1);
});
