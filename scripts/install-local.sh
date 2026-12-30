#!/usr/bin/env bash
set -euo pipefail

# Install local wrappers, OpenCode rules, and the optional Orca remote helper.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BIN_DIR="${HOME}/.local/bin"
mkdir -p "${BIN_DIR}"

install -m 0755 "${REPO_DIR}/bin/claude-codemie-proxy" "${BIN_DIR}/claude-codemie-proxy"
install -m 0755 "${REPO_DIR}/scripts/orca-remote-exec" "${BIN_DIR}/orca-remote-exec"

AGENTS_SRC="${REPO_DIR}/configs/opencode/AGENTS.md"
AGENTS_DST="${HOME}/.config/opencode/AGENTS.md"
mkdir -p "$(dirname "${AGENTS_DST}")"
if [ ! -f "${AGENTS_DST}" ]; then
  cp "${AGENTS_SRC}" "${AGENTS_DST}"
else
  while IFS= read -r line; do
    [ -z "${line}" ] && continue
    case "${line}" in
      \#*) continue ;;
    esac
    grep -Fqx -- "${line}" "${AGENTS_DST}" || printf '%s\n' "${line}" >> "${AGENTS_DST}"
  done < "${AGENTS_SRC}"
fi

echo "Installed:"
echo "  ${BIN_DIR}/claude-codemie-proxy"
echo "  ${BIN_DIR}/orca-remote-exec"
echo "  ${AGENTS_DST}"
echo
echo "Make sure ~/.local/bin and ~/.npm-global/bin are on PATH."
echo "For remote execution set ORCA_REMOTE_ENV and ORCA_REMOTE_WORKTREE before using orca-remote-exec."
