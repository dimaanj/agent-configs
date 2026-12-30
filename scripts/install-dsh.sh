#!/usr/bin/env bash
set -euo pipefail

# Install DeepSeek Harness under nvm and install the ~/.local/bin/dsh wrapper.
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
NODE_VERSION="${DSH_NODE_VERSION:-24.22.3}"
DSH_VERSION="${DSH_VERSION:-0.3.0-rc.4}"
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"

if [ ! -s "${NVM_DIR}/nvm.sh" ]; then
  echo "nvm not found at ${NVM_DIR}/nvm.sh" >&2
  echo "Install nvm first: https://github.com/nvm-sh/nvm#installing-and-updating" >&2
  exit 1
fi

# shellcheck disable=SC1090
. "${NVM_DIR}/nvm.sh"

nvm install "${NODE_VERSION}"
nvm alias default "${NODE_VERSION}"

NODE_BIN_DIR="${NVM_DIR}/versions/node/v${NODE_VERSION#v}/bin"
if [ ! -x "${NODE_BIN_DIR}/npm" ]; then
  echo "npm not found in ${NODE_BIN_DIR}" >&2
  exit 1
fi

"${NODE_BIN_DIR}/npm" install -g "@deepseek-ai/dsh@${DSH_VERSION}"

mkdir -p "${HOME}/.local/bin"
install -m 0755 "${REPO_DIR}/bin/dsh" "${HOME}/.local/bin/dsh"

echo "Installed DSH ${DSH_VERSION} with Node ${NODE_VERSION}"
echo "Wrapper: ${HOME}/.local/bin/dsh"
echo
echo "Next: run 'dsh --profile web' and add your DeepSeek API key in the Web UI."
echo "Then test: dsh --profile headless \"Ответь ровно одним словом: OK\""
