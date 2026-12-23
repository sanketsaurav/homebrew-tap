#!/usr/bin/env bash
# Publishes one release of a command line tool, from a directory of GoReleaser
# archives and their checksums.txt:
#
#   1. uploads the files to <bucket>/v<version>/, which never changes again
#   2. checks they download from https://dl.sanketsaurav.com/<project>/
#   3. writes Formula/<project>.rb and pushes it to this tap
#   4. uploads install.sh, then moves `latest`
#
# `latest` goes last, so a release that fails partway reaches nobody through
# the installer, and running it again picks up where it stopped. Called by
# .github/workflows/publish.yml, from a checkout of this tap.
#
# Reads PROJECT, VERSION, DESCRIPTION, HOMEPAGE, LICENSE, DIST, BUCKET,
# R2_ACCOUNT_ID, and the AWS_* credentials for the bucket.
set -euo pipefail

for name in PROJECT VERSION DESCRIPTION HOMEPAGE LICENSE DIST BUCKET \
  R2_ACCOUNT_ID AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY; do
  [[ -n "${!name:-}" ]] || { echo "::error::$name is not set"; exit 1; }
done
[[ "$PROJECT" =~ ^[a-z][a-z0-9-]*$ ]] || { echo "::error::bad project name: $PROJECT"; exit 1; }
VERSION="${VERSION#v}"
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] || {
  echo "::error::expected a version like 1.2.3, got $VERSION"
  exit 1
}

tap=$(cd "$(dirname "$0")/.." && pwd)
base="${DL_BASE:-https://dl.sanketsaurav.com}/$PROJECT"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

export AWS_DEFAULT_REGION=auto
export AWS_ENDPOINT_URL="${AWS_ENDPOINT_URL:-https://$R2_ACCOUNT_ID.r2.cloudflarestorage.com}"
# R2 doesn't accept the extra checksums newer AWS CLIs add by default.
export AWS_REQUEST_CHECKSUM_CALCULATION=when_required
export AWS_RESPONSE_CHECKSUM_VALIDATION=when_required

put() { # put <file> <key> <content-type> <cache-control>
  aws s3 cp "$1" "s3://$BUCKET/$2" --content-type "$3" --cache-control "$4" --only-show-errors
}

# Prints an object, or nothing if it doesn't exist. Any other failure stops
# the release: a network error must not read as "not published yet".
read_object() {
  local count
  count=$(aws s3api list-objects-v2 --bucket "$BUCKET" --prefix "$1" \
    --query "length(Contents[?Key=='$1'] || \`[]\`)" --output text)
  [[ "$count" == 0 ]] || aws s3 cp "s3://$BUCKET/$1" - --only-show-errors
}

text="text/plain; charset=utf-8"
immutable="public, max-age=31536000, immutable"
short="public, max-age=60, must-revalidate"

(cd "$DIST" && sha256sum --check --strict checksums.txt)

# --- 1. The version's files ---------------------------------------------------
# checksums.txt goes up last, so its presence means the version is complete.
published=$(read_object "v$VERSION/checksums.txt")
if [[ -z "$published" ]]; then
  while read -r _ file; do
    put "$DIST/$file" "v$VERSION/$file" application/octet-stream "$immutable"
  done < "$DIST/checksums.txt"
  for file in "$DIST"/checksums.txt.*; do
    [[ -e "$file" ]] && put "$file" "v$VERSION/${file##*/}" application/octet-stream "$immutable"
  done
  put "$DIST/checksums.txt" "v$VERSION/checksums.txt" "$text" "$immutable"
elif [[ "$published" == "$(cat "$DIST/checksums.txt")" ]]; then
  echo "v$VERSION is already uploaded"
else
  echo "::error::v$VERSION is already published with different files. Release a new version instead."
  exit 1
fi

# --- 2. The public URLs ---------------------------------------------------------
while read -r _ file; do
  curl -fsSI --retry 5 --retry-all-errors --retry-delay 2 "$base/v$VERSION/$file" >/dev/null || {
    echo "::error::$base/v$VERSION/$file does not download. Is the dl Worker deployed with a binding for $PROJECT?"
    exit 1
  }
done < "$DIST/checksums.txt"

if [[ "$VERSION" == *-* ]]; then
  echo "v$VERSION is a prerelease: Homebrew and latest stay where they are"
  exit 0
fi
latest=$(read_object latest)
if [[ -n "$latest" && "$(printf '%s\n' "${latest#v}" "$VERSION" | sort -V | tail -1)" != "$VERSION" ]]; then
  echo "$latest is newer than v$VERSION: Homebrew and latest stay where they are"
  exit 0
fi

# --- 3. The formula -------------------------------------------------------------
sha() {
  awk -v f="${PROJECT}_${VERSION}_$1.tar.gz" \
    '$2 == f { print $1; found = 1 } END { exit !found }' "$DIST/checksums.txt" ||
    { echo "::error::no $1 archive in checksums.txt" >&2; return 1; }
}
sha_darwin_arm64=$(sha darwin_arm64)
sha_darwin_amd64=$(sha darwin_amd64)
sha_linux_arm64=$(sha linux_arm64)
sha_linux_amd64=$(sha linux_amd64)
class=$(awk -F- '{ for (i = 1; i <= NF; i++) printf "%s%s", toupper(substr($i, 1, 1)), substr($i, 2) }' <<< "$PROJECT")

write_formula() {
  cat > "$tap/Formula/$PROJECT.rb" <<RUBY
# Written by dl/publish.sh on every $PROJECT release. Don't edit by hand.
class $class < Formula
  desc "$DESCRIPTION"
  homepage "$HOMEPAGE"
  version "$VERSION"
  license "$LICENSE"

  on_macos do
    on_arm do
      url "$base/v$VERSION/${PROJECT}_${VERSION}_darwin_arm64.tar.gz"
      sha256 "$sha_darwin_arm64"
    end
    on_intel do
      url "$base/v$VERSION/${PROJECT}_${VERSION}_darwin_amd64.tar.gz"
      sha256 "$sha_darwin_amd64"
    end
  end

  on_linux do
    on_arm do
      url "$base/v$VERSION/${PROJECT}_${VERSION}_linux_arm64.tar.gz"
      sha256 "$sha_linux_arm64"
    end
    on_intel do
      url "$base/v$VERSION/${PROJECT}_${VERSION}_linux_amd64.tar.gz"
      sha256 "$sha_linux_amd64"
    end
  end

  def install
    bin.install "$PROJECT"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/$PROJECT version")
  end
end
RUBY
}

cd "$tap"
git config user.name "github-actions[bot]"
git config user.email "41898282+github-actions[bot]@users.noreply.github.com"
write_formula
git add "Formula/$PROJECT.rb"
if git diff --cached --quiet; then
  echo "Formula/$PROJECT.rb is up to date"
else
  git commit -m "$PROJECT v$VERSION"
  # Another project may have pushed since the checkout.
  for attempt in 1 2 3; do
    git pull --rebase origin main && git push origin HEAD:main && break
    [[ "$attempt" != 3 ]] || { echo "::error::could not push the formula"; exit 1; }
    sleep 2
  done
fi

# --- 4. The installer, then latest ----------------------------------------------
env_name=$(tr 'a-z-' 'A-Z_' <<< "$PROJECT")
sed -e "s|__PROJECT__|$PROJECT|g" -e "s|__BASE__|$base|g" -e "s|__ENV__|$env_name|g" \
  "$tap/dl/install.sh" > "$work/install.sh"
sh -n "$work/install.sh"
put "$work/install.sh" install.sh "$text" "$short"
echo "v$VERSION" > "$work/latest"
put "$work/latest" latest "$text" "$short"
echo "Published $PROJECT v$VERSION: curl -fsSL $base/install.sh | sh"
