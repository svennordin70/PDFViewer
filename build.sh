#!/usr/bin/env bash
set -euo pipefail

APP_NAME="PDFViewer"
APP_BUNDLE="${APP_NAME}.app"
BUILD_DIR="build"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"
RESOURCES_DIR="${CONTENTS_DIR}/Resources"
ICONSET_DIR="${BUILD_DIR}/AppIcon.iconset"
ICON_PNG="${BUILD_DIR}/icon-1024.png"

function Die() {
  echo "ERROR: $*" >&2
  exit 1
}

function RequireCommand() {
  command -v "$1" >/dev/null 2>&1 || Die "required command not found: $1"
}

function RunSwiftc() {
  if command -v xcrun >/dev/null 2>&1; then
    xcrun --sdk macosx swiftc "$@"
  else
    swiftc "$@"
  fi
}

function MakeAppDirectories() {
  rm -rf "$APP_BUNDLE"
  mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$BUILD_DIR"
}

function BuildIcon() {
  RequireCommand swiftc
  RequireCommand sips
  RequireCommand iconutil

  mkdir -p "$ICONSET_DIR"

  local iconMaker="${BUILD_DIR}/make-icon"
  RunSwiftc \
    -O \
    -o "$iconMaker" \
    Tools/make-icon.swift \
    -framework AppKit

  "$iconMaker" "$ICON_PNG"

  sips -z 16 16     "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16.png" >/dev/null
  sips -z 32 32     "$ICON_PNG" --out "$ICONSET_DIR/icon_16x16@2x.png" >/dev/null
  sips -z 32 32     "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32.png" >/dev/null
  sips -z 64 64     "$ICON_PNG" --out "$ICONSET_DIR/icon_32x32@2x.png" >/dev/null
  sips -z 128 128   "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128.png" >/dev/null
  sips -z 256 256   "$ICON_PNG" --out "$ICONSET_DIR/icon_128x128@2x.png" >/dev/null
  sips -z 256 256   "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256.png" >/dev/null
  sips -z 512 512   "$ICON_PNG" --out "$ICONSET_DIR/icon_256x256@2x.png" >/dev/null
  sips -z 512 512   "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512.png" >/dev/null
  sips -z 1024 1024 "$ICON_PNG" --out "$ICONSET_DIR/icon_512x512@2x.png" >/dev/null

  iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
}

function BuildExecutable() {
  RequireCommand swiftc

  export MACOSX_DEPLOYMENT_TARGET="14.0"

  RunSwiftc \
    -O \
    -o "$MACOS_DIR/$APP_NAME" \
    Sources/*.swift \
    -framework AppKit \
    -framework PDFKit \
    -framework QuartzCore \
    -framework CoreImage \
    -framework UniformTypeIdentifiers
}

function CopyResources() {
  cp Info.plist "$CONTENTS_DIR/Info.plist"
  chmod +x "$MACOS_DIR/$APP_NAME"
}

function Main() {
  MakeAppDirectories
  BuildIcon
  BuildExecutable
  CopyResources
  echo "Built ${APP_BUNDLE}"
  echo "Run with: open ${APP_BUNDLE}"
}

Main "$@"
