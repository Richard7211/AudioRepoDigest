#!/usr/bin/env bash
# Push AudioRepoDigest Actions secrets from the repo's .env file.
# Requires: gh auth login, and a fork you own (not upstream TheColby/...).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV_FILE="${ENV_FILE:-${REPO_ROOT}/.env}"
REPO="${1:-${GITHUB_REPO:-}}"
export PATH="${HOME}/.local/bin:${PATH}"

if ! command -v gh >/dev/null 2>&1; then
  echo "Install GitHub CLI first: sudo apt install gh   (then: gh auth login)" >&2
  exit 1
fi

if [[ -z "${REPO}" ]]; then
  echo "Usage: GITHUB_REPO=YOUR_USER/AudioRepoDigest $0" >&2
  echo "   or: $0 YOUR_USER/AudioRepoDigest" >&2
  exit 1
fi

if [[ ! -f "${ENV_FILE}" ]]; then
  echo "Missing ${ENV_FILE}. Copy from .env.example and fill in values." >&2
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "Run: gh auth login" >&2
  exit 1
fi

echo "Repository: ${REPO}"
echo "Source: ${ENV_FILE}"
echo ""

# Do not `source` .env in bash: values like REPORT_CRON=0 20 * * 0 break the shell.
cd "${REPO_ROOT}"
exec uv run python - "${REPO}" <<'PY'
from __future__ import annotations

import os
import subprocess
import sys

from audiorepodigest.config import DigestSettings, load_settings

REPO = sys.argv[1]


def is_placeholder(value: str) -> bool:
    if not value.strip():
        return True
    if "your_" in value:
        return True
    if value.strip() == "ghp_your_github_token":
        return True
    return False


def set_secret(name: str, value: str) -> None:
    if is_placeholder(value):
        print(f"skip {name} (placeholder or empty in .env)")
        return
    subprocess.run(
        ["gh", "secret", "set", name, "-R", REPO, "-b", value],
        check=True,
    )
    print(f"set {name}")


# Prevent shell-exported SMTP_* from overriding .env during sync.
for key in (
    "SMTP_PASSWORD",
    "SMTP_USERNAME",
    "SMTP_HOST",
    "SMTP_PORT",
    "SMTP_FROM",
    "GITHUB_TOKEN",
    "REPORT_RECIPIENT_EMAIL",
    "REPORT_RECIPIENT_NAME",
):
    os.environ.pop(key, None)

settings: DigestSettings = load_settings()

set_secret("SMTP_HOST", settings.smtp_host)
set_secret("SMTP_PORT", str(settings.smtp_port))
set_secret("SMTP_USERNAME", settings.smtp_username)
set_secret("SMTP_PASSWORD", settings.smtp_password)
set_secret("SMTP_FROM", settings.smtp_from)
set_secret("REPORT_RECIPIENT_EMAIL", settings.report_recipient_email)
set_secret("REPORT_RECIPIENT_NAME", settings.report_recipient_name)

if not is_placeholder(settings.github_token):
    set_secret("AUDIOREPODIGEST_GITHUB_TOKEN", settings.github_token)
else:
    print("skip AUDIOREPODIGEST_GITHUB_TOKEN (optional)")

set_secret("REPORT_TIMEZONE", settings.report_timezone)
set_secret("REPORT_VERBOSITY", settings.report_verbosity.value)
set_secret("EMAIL_SUBJECT_PREFIX", settings.email_subject_prefix)
set_secret("SMTP_USE_STARTTLS", str(settings.smtp_use_starttls).lower())
set_secret("SMTP_USE_SSL", str(settings.smtp_use_ssl).lower())

print()
print("Done. Test: Actions → AudioRepoDigest → Run workflow")
PY