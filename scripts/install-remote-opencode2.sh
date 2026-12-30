#!/usr/bin/env bash
set -euo pipefail

# Run this script on the remote WSL/Linux machine.
# Installs OpenCode/OpenCode 2 (same version as the Mac setup) without needing opencode.ai.
VERSION="${OPENCODE_VERSION:-2.5.1}"
ARCH="$(uname -m)"
case "${ARCH}" in
  x86_64|amd64) ASSET="opencode-linux-x64.tar.gz" ;;
  aarch64|arm64) ASSET="opencode-linux-arm64.tar.gz" ;;
  *) echo "Unsupported architecture: ${ARCH}" >&2; exit 1 ;;
esac

URL="https://github.com/anomalyco/opencode/releases/download/v${VERSION}/${ASSET}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "${TMP_DIR}"' EXIT

echo "Downloading OpenCode ${VERSION} (${ARCH})..."
curl -fL --retry 3 --max-time 600 -o "${TMP_DIR}/opencode.tar.gz" "${URL}"
mkdir -p "${HOME}/.opencode/bin"
tar -xzf "${TMP_DIR}/opencode.tar.gz" -C "${HOME}/.opencode/bin"
chmod +x "${HOME}/.opencode/bin/opencode"
ln -sfn "${HOME}/.opencode/bin/opencode" "${HOME}/.opencode/bin/opencode2"

grep -q '.opencode/bin' "${HOME}/.bashrc" 2>/dev/null || \
  echo 'export PATH="$HOME/.opencode/bin:$PATH"' >> "${HOME}/.bashrc"

export PATH="${HOME}/.opencode/bin:${PATH}"
opencode --version
opencode2 --version
echo "Next: opencode2 auth login"
