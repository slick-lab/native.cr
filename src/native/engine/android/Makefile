
# native.cr Android Engine Makefile
#
# Usage:
#   make
#   make deps
#   make java
#   make native
#   make dir=../../../../../dist/android
#   make clean

SHELL := /bin/bash

# --------------------------------------------------
# Configuration
# --------------------------------------------------

ANDROID_SDK_ROOT ?= $(ANDROID_HOME)
ANDROID_NDK_HOME ?= $(ANDROID_NDK)

ANDROID_API ?= 34
MIN_ANDROID_API ?= 24
JAVA_RELEASE ?= 8

dir ?= build
OUT_DIR := $(abspath $(dir))

JAVAC ?= javac
JAR ?= jar

ANDROID_JAR := $(ANDROID_SDK_ROOT)/platforms/android-$(ANDROID_API)/android.jar

# Project root libs directory
LIBS_DIR := ../../../../../libs

# --------------------------------------------------
# NDK configuration
# --------------------------------------------------

HOST_OS := $(shell uname -s)
HOST_ARCH := $(shell uname -m)

ifeq ($(HOST_OS),Linux)
  ifeq ($(HOST_ARCH),aarch64)
    NDK_HOST := linux-aarch64
  else
    NDK_HOST := linux-x86_64
  endif
else ifeq ($(HOST_OS),Darwin)
  ifeq ($(HOST_ARCH),arm64)
    NDK_HOST := darwin-arm64
  else
    NDK_HOST := darwin-x86_64
  endif
else
  NDK_HOST := windows-x86_64
endif

NDK_BIN := $(ANDROID_NDK_HOME)/toolchains/llvm/prebuilt/$(NDK_HOST)/bin
ANDROID_CC := $(NDK_BIN)/aarch64-linux-android$(MIN_ANDROID_API)-clang

CFLAGS := -fPIC -O2

# --------------------------------------------------
# Java dependencies
# --------------------------------------------------

JAVA_SOURCES := $(shell find java -type f -name '*.java' | sort)

JAVA_DEPS := \
  $(LIBS_DIR)/androidx-core.jar \
  $(LIBS_DIR)/androidx-annotation.jar \
  $(LIBS_DIR)/androidx-collection.jar \
  $(LIBS_DIR)/androidx-recyclerview.jar \
  $(LIBS_DIR)/androidx-biometric.jar \
  $(LIBS_DIR)/androidx-appcompat.jar \
  $(LIBS_DIR)/androidx-fragment.jar \
  $(LIBS_DIR)/androidx-activity.jar \
  $(LIBS_DIR)/androidx-lifecycle-runtime.jar \
  $(LIBS_DIR)/google-billing.jar \
  $(LIBS_DIR)/firebase-messaging.jar \
  $(LIBS_DIR)/firebase-common.jar \
  $(LIBS_DIR)/firebase-components.jar \
  $(LIBS_DIR)/firebase-installations.jar \
  $(LIBS_DIR)/firebase-encoders.jar \
  $(LIBS_DIR)/firebase-encoders-json.jar \
  $(LIBS_DIR)/firebase-iid-interop.jar \
  $(LIBS_DIR)/play-services-basement.jar \
  $(LIBS_DIR)/play-services-base.jar \
  $(LIBS_DIR)/play-services-tasks.jar

empty :=
space := $(empty) $(empty)

CLASSPATH := $(ANDROID_JAR):$(subst $(space),:,$(strip $(JAVA_DEPS)))

# --------------------------------------------------
# Targets
# --------------------------------------------------

.PHONY: all deps check java native clean help

all: java native

help:
	@echo "Targets:"
	@echo "  make deps       Download Java dependencies"
	@echo "  make java       Compile Java and create JAR"
	@echo "  make native     Compile Android native object"
	@echo "  make            Build both artifacts"
	@echo "  make dir=PATH   Choose output directory"
	@echo "  make clean      Remove output directory"

# --------------------------------------------------
# Download dependencies
# --------------------------------------------------

deps:
	@mkdir -p "$(LIBS_DIR)"
	@set -e; \
	download_aar() { \
	  name="$$1"; group="$$2"; artifact="$$3"; version="$$4"; \
	  group_path=$$(echo "$$group" | tr '.' '/'); \
	  url="https://dl.google.com/dl/android/maven2/$$group_path/$$artifact/$$version/$$artifact-$$version.aar"; \
	  tmp=$$(mktemp -d); \
	  echo "Downloading $$artifact $$version"; \
	  curl -fsSL "$$url" -o "$$tmp/library.aar"; \
	  unzip -p "$$tmp/library.aar" classes.jar > "$(LIBS_DIR)/$$name.jar"; \
	  rm -rf "$$tmp"; \
	}; \
	download_jar() { \
	  name="$$1"; group="$$2"; artifact="$$3"; version="$$4"; \
	  group_path=$$(echo "$$group" | tr '.' '/'); \
	  url="https://dl.google.com/dl/android/maven2/$$group_path/$$artifact/$$version/$$artifact-$$version.jar"; \
	  echo "Downloading $$artifact $$version"; \
	  curl -fsSL "$$url" -o "$(LIBS_DIR)/$$name.jar"; \
	}; \
	download_aar androidx-core androidx.core core 1.12.0; \
	download_jar androidx-annotation androidx.annotation annotation 1.7.1; \
	download_jar androidx-collection androidx.collection collection 1.4.0; \
	download_aar androidx-recyclerview androidx.recyclerview recyclerview 1.3.2; \
	download_aar androidx-biometric androidx.biometric biometric 1.1.0; \
	download_aar androidx-appcompat androidx.appcompat appcompat 1.6.1; \
	download_aar androidx-fragment androidx.fragment fragment 1.6.2; \
	download_aar androidx-activity androidx.activity activity 1.8.2; \
	download_aar androidx-lifecycle-runtime androidx.lifecycle lifecycle-runtime 2.6.2; \
	download_aar google-billing com.android.billingclient billing 6.2.1; \
	download_aar firebase-messaging com.google.firebase firebase-messaging 23.4.0; \
	download_aar firebase-common com.google.firebase firebase-common 20.4.2; \
	download_aar firebase-components com.google.firebase firebase-components 17.1.1; \
	download_aar firebase-installations com.google.firebase firebase-installations 17.2.0; \
	download_jar firebase-encoders com.google.firebase firebase-encoders 17.0.0; \
	download_aar firebase-encoders-json com.google.firebase firebase-encoders-json 18.0.0; \
	download_aar firebase-iid-interop com.google.firebase firebase-iid-interop 17.1.0; \
	download_aar play-services-basement com.google.android.gms play-services-basement 18.3.0; \
	download_aar play-services-base com.google.android.gms play-services-base 18.3.0; \
	download_aar play-services-tasks com.google.android.gms play-services-tasks 18.1.0
	@echo "Dependencies downloaded into $(LIBS_DIR)"

# --------------------------------------------------
# Checks
# --------------------------------------------------

check:
	@test -x "$$(command -v $(JAVAC))" || \
	  { echo "ERROR: javac not found"; exit 1; }
	@test -x "$$(command -v $(JAR))" || \
	  { echo "ERROR: jar not found"; exit 1; }
	@test -f "$(ANDROID_JAR)" || \
	  { echo "ERROR: Android SDK android.jar missing: $(ANDROID_JAR)"; exit 1; }

check-deps:
	@for f in $(JAVA_DEPS); do \
	  test -f "$$f" || { echo "ERROR: Missing dependency: $$f"; exit 1; }; \
	done

# --------------------------------------------------
# Java compilation
# --------------------------------------------------

java: check deps check-deps
	@echo "Compiling Java helpers..."
	@mkdir -p "$(OUT_DIR)/classes"
	$(JAVAC) \
	  -encoding UTF-8 \
	  -source $(JAVA_RELEASE) \
	  -target $(JAVA_RELEASE) \
	  -Xlint:-options \
	  -classpath "$(CLASSPATH)" \
	  -d "$(OUT_DIR)/classes" \
	  $(JAVA_SOURCES)
	@echo "Creating Java JAR..."
	$(JAR) cf "$(OUT_DIR)/libnative_cr_android.jar" -C "$(OUT_DIR)/classes" .
	@echo "Java build complete."

# --------------------------------------------------
# Native compilation
# --------------------------------------------------

native: check
	@test -x "$(ANDROID_CC)" || \
	  { echo "ERROR: Android NDK compiler missing: $(ANDROID_CC)"; exit 1; }
	@mkdir -p "$(OUT_DIR)"
	@echo "Compiling Android native engine..."
	$(ANDROID_CC) $(CFLAGS) -c native.c -o "$(OUT_DIR)/native_engine.o"
	@echo "Native build complete."

# --------------------------------------------------
# Clean
# --------------------------------------------------

clean:
	rm -rf "$(OUT_DIR)"
