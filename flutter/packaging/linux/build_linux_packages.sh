#!/usr/bin/env bash
# Build the Linux distribution packages from a completed Flutter release bundle.
# Usage: packaging/linux/build_linux_packages.sh <release-version>
# Output: dist/linux/exam-trainer-<release-version>-linux-x86_64.AppImage
#         dist/linux/exam-trainer_<release-version>_amd64.deb
set -euo pipefail

VERSION="${1:?usage: build_linux_packages.sh <release-version>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REPO_ROOT="$(cd "$ROOT/.." && pwd)"
BUNDLE="${BUNDLE:-$ROOT/build/linux/x64/release/bundle}"
OUT="${OUT:-$ROOT/dist/linux}"
ICON="$ROOT/packaging/linux/exam-trainer.png"

if [ ! -x "$BUNDLE/exam_trainer" ]; then
  echo "Flutter Linux bundle not found at $BUNDLE" >&2
  exit 1
fi
if [ ! -f "$ICON" ]; then
  echo "Application icon not found at $ICON" >&2
  exit 1
fi

mkdir -p "$OUT"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

write_desktop() {
  local exec_line="$1"
  local target="$2"
  cat > "$target" <<EOF
[Desktop Entry]
Type=Application
Name=Exam Trainer
Comment=Practise multiple-choice exams from your own PDF files
Exec=$exec_line
Icon=exam-trainer
Terminal=false
Categories=Education;Office;
Keywords=exam;study;pdf;quiz;
StartupNotify=true
EOF
  chmod 0644 "$target"
}

# ---------------------------------------------------------------------------
# Debian package (.deb)
# ---------------------------------------------------------------------------
DEB_DIR="$WORK/deb/exam-trainer_${VERSION}_amd64"
mkdir -p \
  "$DEB_DIR/DEBIAN" \
  "$DEB_DIR/opt/exam-trainer" \
  "$DEB_DIR/usr/bin" \
  "$DEB_DIR/usr/share/applications" \
  "$DEB_DIR/usr/share/icons/hicolor/512x512/apps" \
  "$DEB_DIR/usr/share/doc/exam-trainer"

cp -a "$BUNDLE/." "$DEB_DIR/opt/exam-trainer/"
chmod 0755 "$DEB_DIR/opt/exam-trainer/exam_trainer"
find "$DEB_DIR/opt/exam-trainer" -type f -exec chmod a+r {} +
chmod 0644 "$ICON"
cp "$ICON" "$DEB_DIR/usr/share/icons/hicolor/512x512/apps/exam-trainer.png"

cat > "$DEB_DIR/usr/bin/exam-trainer" <<'EOF'
#!/bin/sh
exec /opt/exam-trainer/exam_trainer "$@"
EOF
chmod 0755 "$DEB_DIR/usr/bin/exam-trainer"

write_desktop "/opt/exam-trainer/exam_trainer" "$DEB_DIR/usr/share/applications/exam-trainer.desktop"
cp "$REPO_ROOT/LICENSE" "$DEB_DIR/usr/share/doc/exam-trainer/LICENSE"
cp "$ROOT/THIRD_PARTY_NOTICES.md" "$DEB_DIR/usr/share/doc/exam-trainer/THIRD_PARTY_NOTICES.md"
cp "$ROOT/third_party/pdfium/README.md" "$DEB_DIR/usr/share/doc/exam-trainer/PDFIUM_NOTICES.md"
chmod 0644 "$DEB_DIR/usr/share/doc/exam-trainer/"*

INSTALLED_KB="$(du -sk "$DEB_DIR/opt" "$DEB_DIR/usr" | awk '{sum += $1} END {print sum}')"
DEB_VERSION="${VERSION//-/\~}"
cat > "$DEB_DIR/DEBIAN/control" <<EOF
Package: exam-trainer
Version: $DEB_VERSION
Section: education
Priority: optional
Architecture: amd64
Installed-Size: $INSTALLED_KB
Maintainer: themusdi <themusdi@users.noreply.github.com>
Homepage: https://github.com/themusdi/ExamTrainerUNEC
Description: Practise multiple-choice exams from your own PDF files
 Exam Trainer is a cross-platform desktop study application. It imports
 question-bank PDF files, supports six exam modes, revision lists, history,
 statistics and PDF/CSV/JSON exports. Application data stays in the user's
 home directory and is not removed when the package is uninstalled.
Depends: libc6 (>= 2.35), libstdc++6, libgcc-s1, libgtk-3-0, libgl1, libx11-6, libxi6, libxfixes3, libxkbcommon0, libwayland-client0, libwayland-egl1, libepoxy0, libfontconfig1, libfreetype6, libpango-1.0-0, libcairo2, libgdk-pixbuf-2.0-0, libglib2.0-0
Recommends: xdg-utils
EOF
chmod 0644 "$DEB_DIR/DEBIAN/control"

DEB_OUT="$OUT/exam-trainer_${VERSION}_amd64.deb"
dpkg-deb --root-owner-group --build "$DEB_DIR" "$DEB_OUT"
echo "Built $DEB_OUT"

# ---------------------------------------------------------------------------
# AppImage
# ---------------------------------------------------------------------------
APPDIR="$WORK/AppDir"
mkdir -p \
  "$APPDIR/usr/bin" \
  "$APPDIR/usr/share/applications" \
  "$APPDIR/usr/share/icons/hicolor/512x512/apps" \
  "$APPDIR/usr/share/doc/exam-trainer"

cp -a "$BUNDLE/." "$APPDIR/usr/bin/"
chmod 0755 "$APPDIR/usr/bin/exam_trainer"
cp "$ICON" "$APPDIR/exam-trainer.png"
ln -s exam-trainer.png "$APPDIR/.DirIcon"
cp "$ICON" "$APPDIR/usr/share/icons/hicolor/512x512/apps/exam-trainer.png"
write_desktop "exam_trainer" "$APPDIR/exam-trainer.desktop"
cp "$APPDIR/exam-trainer.desktop" "$APPDIR/usr/share/applications/exam-trainer.desktop"
cp "$REPO_ROOT/LICENSE" "$APPDIR/usr/share/doc/exam-trainer/LICENSE"
cp "$ROOT/THIRD_PARTY_NOTICES.md" "$APPDIR/usr/share/doc/exam-trainer/THIRD_PARTY_NOTICES.md"

cat > "$APPDIR/AppRun" <<'EOF'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/exam_trainer" "$@"
EOF
chmod 0755 "$APPDIR/AppRun"

APPIMAGETOOL="${APPIMAGETOOL:-$WORK/appimagetool-x86_64.AppImage}"
APPIMAGETOOL_URL="${APPIMAGETOOL_URL:-https://github.com/AppImage/AppImageKit/releases/download/continuous/appimagetool-x86_64.AppImage}"
# The upstream continuous asset can change; fail closed unless the exact
# reviewed tool binary matches. Update this hash deliberately with a new audit.
APPIMAGETOOL_SHA256="${APPIMAGETOOL_SHA256:-b90f4a8b18967545fda78a445b27680a1642f1ef9488ced28b65398f2be7add2}"
if [ ! -x "$APPIMAGETOOL" ]; then
  curl -fsSL -o "$APPIMAGETOOL" "$APPIMAGETOOL_URL"
  chmod +x "$APPIMAGETOOL"
fi
echo "$APPIMAGETOOL_SHA256  $APPIMAGETOOL" | sha256sum -c -
APP_OUT="$OUT/exam-trainer-${VERSION}-linux-x86_64.AppImage"
APPIMAGE_EXTRACT_AND_RUN=1 ARCH=x86_64 "$APPIMAGETOOL" --no-appstream "$APPDIR" "$APP_OUT"
chmod 0755 "$APP_OUT"
echo "Built $APP_OUT"
