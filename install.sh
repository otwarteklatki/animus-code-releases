#!/usr/bin/env sh
# install.sh — one-command installer for the animus-code CLI.
# Downloads a prebuilt release binary. No git, no bun, no SSH key needed.
# Linux x86_64 and macOS Apple Silicon only. Re-run any time to update.
# `animus update` drives this same script with ANIMUS_CODE_UPDATE=1 and
# ANIMUS_CODE_VERSION set, so the download/verify/swap logic lives only here.
set -eu

RELEASES_REPO="${ANIMUS_CODE_RELEASES_REPO:-otwarteklatki/animus-code-releases}"
ROOT="${ANIMUS_CODE_DIR:-$HOME/.local/share/animus-code}"
BIN_DIR="${ANIMUS_CODE_BIN_DIR:-$HOME/.local/bin}"
API_URL="${ANIMUS_CODE_API_URL:-https://api.github.com/repos/$RELEASES_REPO/releases/latest}"
DOWNLOAD_URL="${ANIMUS_CODE_DOWNLOAD_URL:-https://github.com/$RELEASES_REPO/releases/download}"

say() { printf 'animus-code: %s\n' "$*"; }
die() { printf 'animus-code: %s\n' "$*" >&2; exit 1; }

strip_v() {
  # strip_v <ref> — drop a leading 'v' the same way for a pinned
  # ANIMUS_CODE_VERSION and an auto-resolved release tag, so the two
  # can't drift apart the way they did before.
  case "$1" in
    v*) printf '%s\n' "${1#v}" ;;
    *) printf '%s\n' "$1" ;;
  esac
}

fetch() {
  # fetch <url> <outfile> — non-zero on any network or HTTP error.
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$2" "$1"
    return $?
  fi
  if command -v wget >/dev/null 2>&1; then
    wget -q -O "$2" "$1"
    return $?
  fi
  die "need curl or wget to install"
}

rate_limited() {
  # rate_limited <url> — best-effort re-check after fetch fails, so an
  # unauthenticated GitHub API 403/429 reads as one plain sentence
  # instead of a generic network error.
  if command -v curl >/dev/null 2>&1; then
    case "$(curl -s -o /dev/null -w '%{http_code}' "$1" 2>/dev/null)" in
      403|429) return 0 ;;
      *) return 1 ;;
    esac
  fi
  if command -v wget >/dev/null 2>&1; then
    if wget -q -O /dev/null --server-response "$1" 2>&1 | grep -qE '^ *HTTP/[0-9.]+ +(403|429)( |$)'; then
      return 0
    fi
    return 1
  fi
  return 1
}

verify() {
  # verify <dir> <tarball> — checksum sidecar sits next to the tarball.
  if command -v sha256sum >/dev/null 2>&1; then
    ( cd "$1" && sha256sum -c "$2.sha256" ) >/dev/null
    return $?
  fi
  if command -v shasum >/dev/null 2>&1; then
    ( cd "$1" && shasum -a 256 -c "$2.sha256" ) >/dev/null
    return $?
  fi
  die "need sha256sum or shasum to verify the download"
}

current_version() {
  [ -L "$ROOT/current" ] || return 1
  target=$(readlink "$ROOT/current") || return 1
  case "$target" in
    versions/*) printf '%s\n' "${target#versions/}" ;;
    *) return 1 ;;
  esac
}

ensure_bin_link() {
  mkdir -p "$BIN_DIR"
  [ -e "$BIN_DIR/animus" ] || [ -L "$BIN_DIR/animus" ] || ln -s "$ROOT/current/bin/animus" "$BIN_DIR/animus"
}

path_hint() {
  case ":$PATH:" in
    *":$BIN_DIR:"*) return 0 ;;
  esac
  case "${SHELL:-}" in
    */fish)
      say "note: $BIN_DIR is not on your PATH. Add this line to ~/.config/fish/config.fish:"
      say "  set -gx PATH $BIN_DIR \$PATH"
      ;;
    */zsh)
      say "note: $BIN_DIR is not on your PATH. Add this line to ~/.zshrc:"
      say "  export PATH=\"$BIN_DIR:\$PATH\""
      ;;
    *)
      say "note: $BIN_DIR is not on your PATH. Add this line to ~/.bashrc (or ~/.profile):"
      say "  export PATH=\"$BIN_DIR:\$PATH\""
      ;;
  esac
}

# ---- platform detection: fail with a plain message, not a shell error -----

os_name="${ANIMUS_CODE_OS:-$(uname -s 2>/dev/null || echo unknown)}"
arch_name="${ANIMUS_CODE_ARCH:-$(uname -m 2>/dev/null || echo unknown)}"

case "$os_name/$arch_name" in
  Linux/x86_64|Linux/amd64) os=linux; cpu=x64 ;;
  Darwin/arm64) os=darwin; cpu=arm64 ;;
  *) die "unsupported platform: $os_name/$arch_name (this installs on Linux x86_64 and macOS Apple Silicon only)" ;;
esac

# ---- resolve the version to install ---------------------------------------

if [ -n "${ANIMUS_CODE_VERSION:-}" ]; then
  version=$(strip_v "$ANIMUS_CODE_VERSION")
else
  tmp_json=$(mktemp)
  if ! fetch "$API_URL" "$tmp_json"; then
    rate_limited "$API_URL" && die "GitHub is rate-limiting this network, try again in a few minutes"
    die "could not reach the release API ($API_URL) — check your network connection"
  fi
  tag=$(sed -n 's/.*"tag_name": *"\([^"]*\)".*/\1/p' "$tmp_json" | head -n1)
  rm -f "$tmp_json"
  [ -n "$tag" ] || die "could not determine the latest release version from $API_URL"
  version=$(strip_v "$tag")
fi

asset="animus-code-${version}-${os}-${cpu}"
tarball="$asset.tar.gz"

# ---- already up to date? skip the download, still fix up loose ends ------

mkdir -p "$ROOT/versions"
rm -rf "$ROOT"/versions/.download.* 2>/dev/null || true

have=$(current_version 2>/dev/null || true)
if [ "$have" = "$version" ] && [ -x "$ROOT/current/bin/animus" ] && [ -x "$ROOT/current/bin/opencode" ]; then
  say "already up to date (v$version)"
  ensure_bin_link
  path_hint
  exit 0
fi

# ---- download, verify, extract into a scratch dir first -------------------

work=$(mktemp -d "$ROOT/versions/.download.XXXXXX")
trap 'rm -rf "$work"' EXIT

say "downloading $tarball"
fetch "$DOWNLOAD_URL/v$version/$tarball" "$work/$tarball" ||
  die "could not download $tarball — it may not be published yet for this platform, or the network is unreachable"
fetch "$DOWNLOAD_URL/v$version/$tarball.sha256" "$work/$tarball.sha256" ||
  die "could not download the checksum for $tarball"

say "verifying checksum"
verify "$work" "$tarball" ||
  die "checksum verification failed for $tarball — the download may be corrupted, try again"

tar -xzf "$work/$tarball" -C "$work"
[ -x "$work/bin/animus" ] || die "$tarball did not contain bin/animus"
[ -x "$work/bin/opencode" ] || die "$tarball did not contain bin/opencode"
rm -f "$work/$tarball" "$work/$tarball.sha256"

# ---- atomic swap: extract fully before current ever points at it ----------

dest="$ROOT/versions/$version"
rm -rf "$dest"
mv "$work" "$dest"
trap - EXIT

# -n/-h: if current is already a symlink to a directory, replace the symlink
# itself rather than following it and landing inside the old version's dir
# (plain `mv` has exactly that failure mode against an existing symlink).
ln -sfn "versions/$version" "$ROOT/current"

ensure_bin_link

# Driven by `animus update`: the person already has a working install, so
# skip the first-run messaging (PATH hint, sign-in next steps).
if [ "${ANIMUS_CODE_UPDATE:-}" = "1" ]; then
  say "v$version installed"
  exit 0
fi

path_hint

cat <<EOF

animus-code $version installed.

  bin: $BIN_DIR/animus

next steps:
  animus          first run signs you in with Slack (Anima International workspace)
  animus version  confirm the install
EOF
