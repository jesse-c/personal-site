#!/usr/bin/env bash
set -euo pipefail

# Install a pinned D2 release and verify its SHA-256 digest before use.
VERSION="${1:-v0.7.1}"
case "$VERSION" in
  v0.7.1) SHA256="eb172adf59f38d1e5a70ab177591356754ffaf9bebb84e0ca8b767dfb421dad7" ;;
  *) echo "unknown D2 version: $VERSION" >&2; exit 1 ;;
esac

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

ARCHIVE="d2-${VERSION}-linux-amd64.tar.gz"
URL="https://github.com/d2lang/d2/releases/download/${VERSION}/${ARCHIVE}"

curl -fsSL --retry 3 -o "$TMP/$ARCHIVE" "$URL"
echo "${SHA256}  ${TMP}/${ARCHIVE}" | sha256sum --check --status

tar -xzf "$TMP/$ARCHIVE" -C "$TMP"
install -m 0755 "$TMP"/d2-*/bin/d2 /usr/local/bin/d2
d2 --version
