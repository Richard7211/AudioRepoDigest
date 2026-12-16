# Scheduling AudioRepoDigest

Two options: **GitHub Actions** (no machine always on) or a **local systemd user timer** (this machine must be on at run time). You can use both; avoid sending duplicate emails unless you intend to.

Local paths in this doc assume the repo lives at `~/src/AudioRepoDigest`.

---

## GitHub Actions (recommended for “always scheduled”)

### 1. Fork the repository

1. Open [github.com/TheColby/AudioRepoDigest](https://github.com/TheColby/AudioRepoDigest).
2. Click **Fork** → create the fork under your account (e.g. `richardhocks/AudioRepoDigest`).

Scheduled workflows only run on the default branch of **your** fork. Keep `main` (or your default) in sync if you pull upstream changes.

### 2. Add repository secrets

**Where (web UI):** open your fork → **Settings** → **Secrets and variables** → **Actions** → **New repository secret**.

Direct URL pattern:

`https://github.com/YOUR_GITHUB_USER/AudioRepoDigest/settings/secrets/actions`

(Replace `YOUR_GITHUB_USER` with your account. You must use **your fork**, not `TheColby/AudioRepoDigest` — you cannot add secrets to someone else’s repo unless you are an admin.)

**Sync from local `.env` (after `gh auth login`):**

```bash
sudo apt install gh    # if needed
gh auth login
./deploy/github/sync-secrets-from-env.sh YOUR_GITHUB_USER/AudioRepoDigest
```

| Secret | Required | Notes |
|--------|----------|--------|
| `SMTP_HOST` | yes | e.g. `smtp.gmail.com` |
| `SMTP_PORT` | yes | e.g. `587` |
| `SMTP_USERNAME` | yes | Full Gmail address |
| `SMTP_PASSWORD` | yes | Google **App Password**, not your normal password |
| `SMTP_FROM` | yes | e.g. `AudioRepoDigest <richard.hocks@gmail.com>` |
| `REPORT_RECIPIENT_EMAIL` | yes | Your inbox; comma-separated for multiple |
| `REPORT_RECIPIENT_NAME` | yes | Display name in the email |
| `AUDIOREPODIGEST_GITHUB_TOKEN` | recommended | PAT with public repo read; else `GITHUB_TOKEN` is used (lower rate limits) |
| `REPORT_TIMEZONE` | optional | Default in workflow: `America/New_York` — set e.g. `Asia/Bangkok` |
| `REPORT_VERBOSITY` | optional | `compact`, `standard`, or `detailed` |
| `EMAIL_SUBJECT_PREFIX` | optional | e.g. `[AudioRepoDigest]` |

Gmail: create an App Password under Google Account → Security → 2-Step Verification → App passwords.

**UI:** paste each value in the secret form.

**CLI** (after `gh auth login`):

```bash
REPO="YOUR_GITHUB_USER/AudioRepoDigest"

gh secret set SMTP_HOST -R "$REPO" -b "smtp.gmail.com"
gh secret set SMTP_PORT -R "$REPO" -b "587"
gh secret set SMTP_USERNAME -R "$REPO" -b "richard.hocks@gmail.com"
gh secret set SMTP_FROM -R "$REPO" -b "AudioRepoDigest <richard.hocks@gmail.com>"
gh secret set REPORT_RECIPIENT_EMAIL -R "$REPO" -b "richard.hocks@gmail.com"
gh secret set REPORT_RECIPIENT_NAME -R "$REPO" -b "richard7211"
gh secret set REPORT_TIMEZONE -R "$REPO" -b "Asia/Bangkok"
gh secret set SMTP_PASSWORD -R "$REPO"   # prompted; paste App Password
gh secret set AUDIOREPODIGEST_GITHUB_TOKEN -R "$REPO"   # optional PAT
```

### 3. Run the workflow

Default schedule: **Sundays at 20:00 UTC** (`.github/workflows/weekly-digest.yml`).

1. **Actions → AudioRepoDigest → Run workflow**
2. First run: `dry_run=true` — checks secrets, builds artifacts, no email.
3. Second run: `dry_run=false` — sends the digest.

Optional heartbeat (15 minutes before the main job): **Actions → AudioRepoDigest Heartbeat**.

With `gh`:

```bash
gh workflow run weekly-digest.yml -R "$REPO" -f dry_run=true
gh workflow run weekly-digest.yml -R "$REPO" -f dry_run=false
```

Artifacts (`digest.html`, `.md`, `.json`) are kept 14 days per run.

### 4. Point your local clone at the fork (optional)

```bash
cd ~/src/AudioRepoDigest
git remote rename origin upstream
git remote add origin "https://github.com/YOUR_GITHUB_USER/AudioRepoDigest.git"
git fetch origin
```

---

## Local systemd user timer

Runs `uv run audiodigest run` on the same weekly schedule (**Sunday 20:00 UTC**). The PC must be on; `Persistent=true` runs once after boot if a trigger was missed.

### Prerequisites

- `uv` on `PATH` at `~/.local/bin/uv` (or edit the installed service).
- Filled-in `~/src/AudioRepoDigest/.env` (see `.env.example`).
- `GITHUB_TOKEN` and SMTP values set in `.env`.
- If a shell variable `SMTP_PASSWORD` is exported (old 8-character password), it **overrides** `.env`. Run `unset SMTP_PASSWORD` before local commands, or close the terminal and open a new one.

### Install

```bash
cd ~/src/AudioRepoDigest
chmod +x deploy/systemd/install.sh
./deploy/systemd/install.sh
systemctl --user start audiodigest.timer
```

### Useful commands

```bash
systemctl --user list-timers audiodigest.timer
journalctl --user -u audiodigest.service -n 80 --no-pager
systemctl --user start audiodigest.service    # manual run
systemctl --user stop audiodigest.timer
systemctl --user disable audiodigest.timer
```

### Run when logged out

```bash
loginctl enable-linger "$USER"
```

### Change local run time

Edit `~/.config/systemd/user/audiodigest.timer` after install, e.g. Sunday 21:00 in Bangkok:

```ini
OnCalendar=Sun *-*-* 21:00:00 Asia/Bangkok
```

Then:

```bash
systemctl --user daemon-reload
systemctl --user restart audiodigest.timer
```

`REPORT_TIMEZONE` in `.env` affects how dates appear in the report, not when systemd fires the timer.

---

## Keep `.env` aligned with Actions secrets

Use the same SMTP and recipient values locally and in GitHub Secrets so `preview`, dry-runs, and scheduled runs behave the same. Never commit `.env` (it is gitignored).