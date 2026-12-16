#!/usr/bin/env bash
# Install user systemd units for local weekly digests.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HOME_DIR="${HOME:?}"
UNIT_DIR="${HOME_DIR}/.config/systemd/user"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

mkdir -p "${UNIT_DIR}"

substitute() {
  local src="$1"
  local dest="$2"
  sed \
    -e "s|@REPO_ROOT@|${REPO_ROOT}|g" \
    -e "s|@HOME@|${HOME_DIR}|g" \
    "${src}" > "${dest}"
}

substitute "${SCRIPT_DIR}/audiodigest.service" "${UNIT_DIR}/audiodigest.service"
substitute "${SCRIPT_DIR}/audiodigest.timer" "${UNIT_DIR}/audiodigest.timer"

systemctl --user daemon-reload
systemctl --user enable audiodigest.timer
echo "Installed:"
echo "  ${UNIT_DIR}/audiodigest.service"
echo "  ${UNIT_DIR}/audiodigest.timer"
echo ""
echo "Start the timer now:"
echo "  systemctl --user start audiodigest.timer"
echo ""
echo "Test a one-off run (uses .env in repo):"
echo "  systemctl --user start audiodigest.service"
echo ""
echo "Optional — run timers while logged out:"
echo "  loginctl enable-linger \"${USER}\""