
#!/usr/bin/env bash

# native.cr postinstall — downloads the prebuilt CLI and platform libraries.
#
# Verification policy:
#   * Current release artifacts: SHA-256 verification required.
#   * Pinned libgc/libpcre v0.1.6: deliberately NOT verified.
#
# Current release verification:
#   1. Try individual artifact.sha256.
#   2. Fall back to the release CHECKSUMS manifest.
#   3. Refuse installation if neither provides a valid checksum.
#
# libgc/libpcre are deliberately pinned to v0.1.6.
# Updating these requires revalidating the native engines.

set -Eeuo pipefail

echo "[native.cr] Post-install setup"

# ============================================================
# Detect OS and architecture
# ============================================================

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

case "$OS" in
  linux)
    OS="linux"
    ;;
  darwin)
    OS="darwin"
    ;;
  *)
    echo "[native.cr] Unsupported operating system: $OS" >&2
    exit 1
    ;;
esac

case "$ARCH" in
  x86_64)
    ARCH="x86_64"
    ;;
  aarch64|arm64)
    ARCH="arm64"
    ;;
  *)
    echo "[native.cr] Unsupported architecture: $ARCH" >&2
    exit 1
    ;;
esac

echo "[native.cr] Detected OS: $OS, Arch: $ARCH"

# ============================================================
# Get latest GitHub release
# ============================================================

VERSION="$(
  curl -fsSL \
    https://api.github.com/repos/slick-lab/native.cr/releases/latest |
    grep -o '"tag_name": "[^"]*"' |
    cut -d'"' -f4 || true
)"

if [[ -z "$VERSION" ]]; then
  VERSION="v0.1.8"
fi

echo "[native.cr] Latest version: $VERSION"

# Pinned GC/PCRE release.
GC_PCRE_VERSION="v0.1.6"

RELEASE_BASE="https://github.com/slick-lab/native.cr/releases/download"

CHECKSUMS_CURRENT="$RELEASE_BASE/$VERSION/CHECKSUMS"

# ============================================================
# Determine installation directory
# ============================================================

if [[ -d "/usr/local/bin" && -w "/usr/local/bin" ]]; then
  INSTALL_DIR="/usr/local/bin"

elif [[ -w "$HOME/.local/bin" ]]; then
  INSTALL_DIR="$HOME/.local/bin"

else
  INSTALL_DIR="./bin"
  mkdir -p "$INSTALL_DIR"
fi

echo "[native.cr] Installing CLI to: $INSTALL_DIR"

# ============================================================
# SHA-256 utility
# ============================================================

sha256_file() {
  local file="$1"

  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | awk '{print $1}'

  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" | awk '{print $1}'

  else
    echo "[native.cr] No SHA-256 utility available" >&2
    return 1
  fi
}

# ============================================================
# Download and verify current-release artifacts
# ============================================================

# fetch_and_verify <output-path> <artifact-url> <checksums-url>
#
# Individual checksum is preferred.
# Combined CHECKSUMS is the fallback.
#
# The final output is only installed after verification.

fetch_and_verify() {
  local out="$1"
  local url="$2"
  local sums_url="$3"

  local base
  local tmp
  local checksum_tmp
  local checksum_url
  local expected=""
  local actual=""

  base="$(basename "$out")"

  mkdir -p "$(dirname "$out")"

  tmp="${out}.download.$$"
  checksum_tmp="${tmp}.sha256"

  echo "[native.cr] Downloading $base"

  # Download artifact.
  curl -fLsS --retry 3 -o "$tmp" "$url" || {
    echo "[native.cr] FAILED download: $url" >&2
    rm -f "$tmp" "$checksum_tmp"
    return 1
  }

  # ----------------------------------------------------------
  # Try individual checksum first.
  # ----------------------------------------------------------

  checksum_url="${url}.sha256"

  if curl -fLsS --retry 2 -o "$checksum_tmp" "$checksum_url"; then

    expected="$(awk 'NF {print $1; exit}' "$checksum_tmp")"

    echo "[native.cr] Using individual checksum: $base.sha256"

  else

    # --------------------------------------------------------
    # Fall back to combined CHECKSUMS.
    # --------------------------------------------------------

    echo "[native.cr] Individual checksum unavailable."
    echo "[native.cr] Falling back to CHECKSUMS."

    if ! curl -fLsS --retry 3 -o "$checksum_tmp" "$sums_url"; then
      echo "[native.cr] FAILED to download CHECKSUMS" >&2
      rm -f "$tmp" "$checksum_tmp"
      return 1
    fi

    expected="$(
      awk -v file="$base" '
        {
          name=$2
          sub(/^\*/, "", name)

          if (name == file) {
            print $1
            exit
          }
        }
      ' "$checksum_tmp"
    )"

  fi

  # ----------------------------------------------------------
  # Validate expected checksum.
  # ----------------------------------------------------------

  if [[ ! "$expected" =~ ^[[:xdigit:]]{64}$ ]]; then
    echo "[native.cr] Missing or invalid SHA-256 for $base" >&2
    rm -f "$tmp" "$checksum_tmp"
    return 1
  fi

  # ----------------------------------------------------------
  # Calculate actual checksum.
  # ----------------------------------------------------------

  actual="$(sha256_file "$tmp")"

  expected="${expected,,}"
  actual="${actual,,}"

  # ----------------------------------------------------------
  # Compare.
  # ----------------------------------------------------------

  if [[ "$actual" != "$expected" ]]; then
    echo "[native.cr] CHECKSUM MISMATCH: $base" >&2
    echo "[native.cr] Expected: $expected" >&2
    echo "[native.cr] Actual:   $actual" >&2

    rm -f "$tmp" "$checksum_tmp"
    return 1
  fi

  # ----------------------------------------------------------
  # Install verified artifact.
  # ----------------------------------------------------------

  mv -f "$tmp" "$out"
  rm -f "$checksum_tmp"

  echo "[native.cr] SHA-256 verified: $base"
}

# ============================================================
# Download pinned artifacts WITHOUT checksum verification
# ============================================================

# fetch_pinned <output-path> <artifact-url>
#
# Intentionally does not download or check any checksum.
# HTTP failures still abort the download.

fetch_pinned() {
  local out="$1"
  local url="$2"
  local tmp

  mkdir -p "$(dirname "$out")"

  tmp="${out}.download.$$"

  echo "[native.cr] Downloading pinned artifact: $(basename "$out")"

  curl -fLsS --retry 3 -o "$tmp" "$url" || {
    echo "[native.cr] FAILED download: $url" >&2
    rm -f "$tmp"
    return 1
  }

  mv -f "$tmp" "$out"

  echo "[native.cr] Downloaded pinned artifact without checksum verification: $(basename "$out")"
}

# ============================================================
# Download CLI binary
# ============================================================

BINARY_URL="$RELEASE_BASE/$VERSION/native.cr-${OS}-${ARCH}"
OUTPUT_PATH="$INSTALL_DIR/native.cr"

echo ""
echo "[native.cr] Downloading CLI"

fetch_and_verify \
  "$OUTPUT_PATH" \
  "$BINARY_URL" \
  "$CHECKSUMS_CURRENT"

chmod +x "$OUTPUT_PATH"

echo "[native.cr] CLI installed successfully"

# ============================================================
# Prepare native library directory
# ============================================================

mkdir -p lib/native

# ============================================================
# Download Android libraries
# ============================================================

echo ""
echo "[native.cr] Downloading Android prebuilt libraries..."

fetch_and_verify \
  lib/native/native_engine.o \
  "$RELEASE_BASE/$VERSION/native_engine.o" \
  "$CHECKSUMS_CURRENT"

fetch_and_verify \
  lib/native/libnative_cr_android.jar \
  "$RELEASE_BASE/$VERSION/libnative_cr_android.jar" \
  "$CHECKSUMS_CURRENT"

echo "[native.cr] Android libraries downloaded"

# ============================================================
# Download pinned GC and PCRE libraries
# NO CHECKSUM VERIFICATION
# ============================================================

echo ""
echo "[native.cr] Downloading pinned GC/PCRE libraries..."

fetch_pinned \
  lib/native/libgc.a \
  "$RELEASE_BASE/$GC_PCRE_VERSION/libgc.a"

fetch_pinned \
  lib/native/libpcre.a \
  "$RELEASE_BASE/$GC_PCRE_VERSION/libpcre.a"

echo "[native.cr] Pinned GC/PCRE libraries downloaded"

# ============================================================
# Download iOS libraries (macOS only)
# ============================================================

if [[ "$OS" == "darwin" ]]; then

  echo ""
  echo "[native.cr] Downloading iOS prebuilt libraries..."

  fetch_and_verify \
    lib/native/libnative_cr_ios.a \
    "$RELEASE_BASE/$VERSION/libnative_cr_ios.a" \
    "$CHECKSUMS_CURRENT"

  echo "[native.cr] iOS libraries downloaded"

fi

# ============================================================
# Finish
# ============================================================

echo ""
echo "[native.cr] Post-install complete!"
echo "[native.cr] Run 'native.cr doctor' to verify setup"

# ============================================================
# PATH notice
# ============================================================

case ":$PATH:" in
  *":$INSTALL_DIR:"*)
    ;;
  *)
    echo "[native.cr] Add $INSTALL_DIR to your PATH"
    ;;
esac
