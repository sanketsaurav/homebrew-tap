#!/bin/sh
# Installs __PROJECT__ on macOS or Linux:
#
#   curl -fsSL __BASE__/install.sh | sh
#
# __ENV___VERSION=v1.2.3 installs that version instead of the latest, and
# __ENV___INSTALL_DIR changes where it goes (default: ~/.local/bin).
set -eu

project="__PROJECT__"
base="__BASE__"

die() {
  printf 'error: %s\n' "$1" >&2
  exit 1
}

# Everything runs from main, called on the last line, so a download cut short
# partway runs nothing.
main() {
  for tool in curl tar awk; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool is required"
  done
  if command -v sha256sum >/dev/null 2>&1; then
    hash="sha256sum"
  elif command -v shasum >/dev/null 2>&1; then
    hash="shasum -a 256"
  else
    die "sha256sum or shasum is required to verify the download"
  fi

  case "$(uname -s)" in
    Darwin) os="darwin" ;;
    Linux) os="linux" ;;
    *) die "this installer supports macOS and Linux, not $(uname -s)" ;;
  esac
  case "$(uname -m)" in
    arm64 | aarch64) arch="arm64" ;;
    x86_64 | amd64) arch="amd64" ;;
    *) die "there is no $project build for $(uname -m)" ;;
  esac
  # A shell running under Rosetta reports x86_64 on an Apple silicon Mac.
  if [ "$os" = darwin ] && [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ]; then
    arch="arm64"
  fi

  version="${__ENV___VERSION:-}"
  if [ -z "$version" ]; then
    version=$(curl -fsSL "$base/latest") || die "could not read the latest version from $base/latest"
  fi
  version="${version#v}"

  dir="${__ENV___INSTALL_DIR:-}"
  if [ -z "$dir" ]; then
    [ -n "${HOME:-}" ] || die "HOME is not set; set __ENV___INSTALL_DIR"
    dir="$HOME/.local/bin"
  fi

  archive="${project}_${version}_${os}_${arch}.tar.gz"
  tmp=$(mktemp -d)
  staged=""
  trap 'rm -rf "$tmp"; [ -z "$staged" ] || rm -f "$staged"' EXIT
  trap 'exit 1' HUP INT TERM

  printf 'Downloading %s %s for %s/%s\n' "$project" "$version" "$os" "$arch"
  curl -fsSL "$base/v$version/checksums.txt" -o "$tmp/checksums.txt" ||
    die "could not download $project $version; is that version published?"
  expected=$(awk -v f="$archive" '$2 == f { print $1 }' "$tmp/checksums.txt")
  [ -n "$expected" ] || die "$project $version has no build for $os/$arch"
  curl -fSL --progress-bar "$base/v$version/$archive" -o "$tmp/$archive" ||
    die "could not download $base/v$version/$archive"
  actual=$($hash "$tmp/$archive" | awk '{ print $1 }')
  [ "$actual" = "$expected" ] || die "checksum mismatch for $archive; nothing was installed"

  tar -xzf "$tmp/$archive" -C "$tmp" "$project"
  mkdir -p "$dir"
  # Copy next to the destination, then rename: replacing a running binary in
  # place fails on Linux and gets it killed on macOS.
  staged="$dir/.$project.$$"
  cp "$tmp/$project" "$staged"
  chmod 755 "$staged"
  mv -f "$staged" "$dir/$project"
  staged=""
  printf 'Installed %s %s to %s\n' "$project" "$version" "$dir/$project"

  found=$(command -v "$project" 2>/dev/null) || found=""
  if [ -z "$found" ]; then
    printf '\n%s is not on your PATH. Add this to your shell profile:\n' "$dir"
    printf "  export PATH=\"%s:\$PATH\"\n" "$dir"
  elif [ "$found" != "$dir/$project" ]; then
    printf '\nNote: %s runs %s, an earlier entry on your PATH.\n' "$project" "$found"
  fi
}

main
