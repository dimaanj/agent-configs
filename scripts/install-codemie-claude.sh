#!/usr/bin/env bash
set -euo pipefail

# Install CodeMie CLI and Claude Code, link ~/.local/bin/claude,
# and render ~/.codemie/codemie-cli.config.json from the example template.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREFIX="${NPM_GLOBAL_PREFIX:-$HOME/.npm-global}"
CODEMIE_VERSION="${CODEMIE_VERSION:-0.17.10}"
CLAUDE_CODE_VERSION="${CLAUDE_CODE_VERSION:-2.1.281}"
NPM_BIN="${NPM_BIN:-npm}"

mkdir -p "${PREFIX}/bin" "${HOME}/.local/bin"

"${NPM_BIN}" install -g --prefix "${PREFIX}" \
  "@codemieai/code@${CODEMIE_VERSION}" \
  "@anthropic-ai/claude-code@${CLAUDE_CODE_VERSION}"

if [ -e "${HOME}/.local/bin/claude" ] && [ ! -L "${HOME}/.local/bin/claude" ]; then
  mv "${HOME}/.local/bin/claude" "${HOME}/.local/bin/claude.bak.$(date +%s)"
fi
ln -sfn "${PREFIX}/bin/claude" "${HOME}/.local/bin/claude"

# Orca's non-interactive shell can put Homebrew's old Claude ahead of
# ~/.local/bin. Repoint a Homebrew cask claude symlink to the supported
# npm-installed Claude so codemie-claude (and Orca's model probe) use it.
for candidate in /opt/homebrew/bin/claude /usr/local/bin/claude; do
  if [ -L "${candidate}" ]; then
    case "$(readlink "${candidate}")" in
      *Caskroom/claude-code/*|*Cellar/claude-code/*)
        if ln -sfn "${PREFIX}/bin/claude" "${candidate}" 2>/dev/null; then
          echo "Repointed ${candidate} -> ${PREFIX}/bin/claude"
        else
          echo "Warning: could not repoint ${candidate}; make sure 'claude' resolves to ${PREFIX}/bin/claude" >&2
        fi
        ;;
    esac
  fi
done

CONFIG_DIR="${HOME}/.codemie"
CONFIG="${CONFIG_DIR}/codemie-cli.config.json"
mkdir -p "${CONFIG_DIR}"
if [ ! -f "${CONFIG}" ]; then
  if [ -z "${CODEMIE_URL:-}" ] || [ -z "${CODEMIE_EMAIL:-}" ]; then
    echo "~/.codemie/codemie-cli.config.json is missing." >&2
    echo "Re-run with CODEMIE_URL=https://your-host CODEMIE_EMAIL=you@example.com (optional CODEMIE_PROJECT=...)" >&2
    exit 1
  fi
  python3 -c '
import json, os, sys
src, dst = sys.argv[1], sys.argv[2]
url = os.environ["CODEMIE_URL"].rstrip("/")
email = os.environ["CODEMIE_EMAIL"]
project = os.environ.get("CODEMIE_PROJECT") or email
with open(src, encoding="utf-8") as fh:
    cfg = json.load(fh)
profile = cfg["profiles"]["default"]
profile["baseUrl"] = url + "/code-assistant-api"
cfg["userEmail"] = email
cfg["workspace"]["codeMieUrl"] = url
cfg["workspace"]["codeMieProject"] = project
with open(dst, "w", encoding="utf-8") as fh:
    json.dump(cfg, fh, indent=2, ensure_ascii=False)
    fh.write("\n")
' "${REPO_DIR}/configs/codemie/codemie-cli.config.example.json" "${CONFIG}"
fi

echo "Installed:"
echo "  codemie $("${PREFIX}/bin/codemie" --version 2>/dev/null || echo "${CODEMIE_VERSION}")"
echo "  claude  $("${PREFIX}/bin/claude" --version 2>/dev/null || echo "${CLAUDE_CODE_VERSION}")"
echo "  ${HOME}/.local/bin/claude -> ${PREFIX}/bin/claude"
echo "  ${CONFIG}"
echo
echo "Make sure ${PREFIX}/bin and ~/.local/bin are on PATH."
echo "Check that 'claude --version' is ${CLAUDE_CODE_VERSION} (not old Homebrew 2.1.x)."
echo "Next: authenticate with 'codemie profile login' (or 'codemie profile refresh'), then run 'codemie doctor'."
