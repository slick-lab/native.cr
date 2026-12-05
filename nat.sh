
#!/usr/bin/env bash
set -Eeuo pipefail

# ============================================================
# native.cr Android SDK / NDK installer and build script
# ============================================================

ANDROID_HOME="${ANDROID_HOME:-$HOME/developer/dev/android-sdk}"
ANDROID_NDK_VERSION="25.2.9519653"
ANDROID_PLATFORM="android-34"
ANDROID_BUILD_TOOLS="34.0.0"

CMDLINE_TOOLS_URL="https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip"
GRADLE_VERSION="8.7"

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ANDROID_PROJECT="$PROJECT_ROOT/src/native/engine/android"

log() {
    printf '\n\033[1;36m==> %s\033[0m\n' "$*"
}

fail() {
    printf '\nERROR: %s\n' "$*" >&2
    exit 1
}

command -v apt-get >/dev/null || fail "This script requires Debian, Ubuntu, or Kali Linux."
command -v sudo >/dev/null || fail "sudo is required."

# ------------------------------------------------------------
# Install system dependencies
# ------------------------------------------------------------

log "Installing Java 21 and build utilities"

sudo apt-get update
sudo apt-get install -y \
    openjdk-21-jdk \
    unzip \
    wget \
    curl \
    make

# ------------------------------------------------------------
# Configure Java
# ------------------------------------------------------------

JAVAC_PATH="$(readlink -f "$(command -v javac)")"

export JAVA_HOME
JAVA_HOME="$(dirname "$(dirname "$JAVAC_PATH")")"

export PATH="$JAVA_HOME/bin:$PATH"

java -version
javac -version

# ------------------------------------------------------------
# Configure Android SDK
# ------------------------------------------------------------

export ANDROID_HOME
ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_SDK_ROOT

mkdir -p "$ANDROID_HOME/cmdline-tools"

SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"

# ------------------------------------------------------------
# Install command-line tools if missing or broken
# ------------------------------------------------------------

if [[ ! -x "$SDKMANAGER" ]] || ! "$SDKMANAGER" --version >/dev/null 2>&1; then

    log "Installing Android command-line tools"

    TMP_DIR="$(mktemp -d)"

    wget -q "$CMDLINE_TOOLS_URL" \
        -O "$TMP_DIR/cmdline-tools.zip"

    unzip -q "$TMP_DIR/cmdline-tools.zip" \
        -d "$TMP_DIR"

    [[ -x "$TMP_DIR/cmdline-tools/bin/sdkmanager" ]] \
        || fail "Invalid Android command-line tools archive."

    rm -rf "$ANDROID_HOME/cmdline-tools/latest"

    mv "$TMP_DIR/cmdline-tools" \
        "$ANDROID_HOME/cmdline-tools/latest"

    rm -rf "$TMP_DIR"

fi

SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"

# ------------------------------------------------------------
# Accept licenses
# ------------------------------------------------------------

log "Accepting Android SDK licenses"

yes | "$SDKMANAGER" --licenses || true

# ------------------------------------------------------------
# Install SDK, build tools and NDK
# ------------------------------------------------------------

log "Installing Android SDK and NDK"

"$SDKMANAGER" --install \
    "platform-tools" \
    "platforms;$ANDROID_PLATFORM" \
    "build-tools;$ANDROID_BUILD_TOOLS" \
    "ndk;$ANDROID_NDK_VERSION"

# ------------------------------------------------------------
# Configure NDK
# ------------------------------------------------------------

export ANDROID_NDK="$ANDROID_HOME/ndk/$ANDROID_NDK_VERSION"
export ANDROID_NDK_HOME="$ANDROID_NDK"

export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"

NDK_COMPILER="$ANDROID_NDK/toolchains/llvm/prebuilt/linux-x86_64/bin/aarch64-linux-android24-clang"

[[ -x "$NDK_COMPILER" ]] \
    || fail "Android NDK compiler not found: $NDK_COMPILER"

# ------------------------------------------------------------
# Download Gradle wrapper JAR
# ------------------------------------------------------------

log "Downloading Gradle wrapper JAR"

mkdir -p "$PROJECT_ROOT/gradle/wrapper"

curl -fL \
    "https://raw.githubusercontent.com/gradle/gradle/v${GRADLE_VERSION}/gradle/wrapper/gradle-wrapper.jar" \
    -o "$PROJECT_ROOT/gradle/wrapper/gradle-wrapper.jar"

[[ -s "$PROJECT_ROOT/gradle/wrapper/gradle-wrapper.jar" ]] \
    || fail "Gradle wrapper JAR download failed."

# ------------------------------------------------------------
# Build Android dependencies
# ------------------------------------------------------------

[[ -f "$ANDROID_PROJECT/Makefile" ]] \
    || fail "Android Makefile not found."

log "Downloading Android dependencies"

make -C "$ANDROID_PROJECT" deps

# ------------------------------------------------------------
# Build native_engine.o and libnative_cr_android.jar
# ------------------------------------------------------------

log "Building Android native engine and Java archive"

make -C "$ANDROID_PROJECT"

# ------------------------------------------------------------
# Verify outputs
# ------------------------------------------------------------

NATIVE_OBJECT="$ANDROID_PROJECT/build/native_engine.o"
JAVA_ARCHIVE="$ANDROID_PROJECT/build/libnative_cr_android.jar"

[[ -s "$NATIVE_OBJECT" ]] \
    || fail "native_engine.o was not generated."

[[ -s "$JAVA_ARCHIVE" ]] \
    || fail "libnative_cr_android.jar was not generated."

# ------------------------------------------------------------
# Persist environment variables in Zsh
# ------------------------------------------------------------

log "Configuring ~/.zshrc"

touch "$HOME/.zshrc"

for line in \
    'export JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v javac)")")")"' \
    'export ANDROID_HOME="$HOME/developer/dev/android-sdk"' \
    'export ANDROID_SDK_ROOT="$ANDROID_HOME"' \
    'export ANDROID_NDK="$ANDROID_HOME/ndk/25.2.9519653"' \
    'export ANDROID_NDK_HOME="$ANDROID_NDK"' \
    'export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"'
do
    grep -Fqx "$line" "$HOME/.zshrc" || printf '%s\n' "$line" >> "$HOME/.zshrc"
done

# ------------------------------------------------------------
# Finish
# ------------------------------------------------------------

log "Android build completed successfully"

printf '\nGenerated files:\n'
ls -lh \
    "$NATIVE_OBJECT" \
    "$JAVA_ARCHIVE" \
    "$PROJECT_ROOT/gradle/wrapper/gradle-wrapper.jar"

printf '\nReload your shell:\n'
printf 'source ~/.zshrc\n'

