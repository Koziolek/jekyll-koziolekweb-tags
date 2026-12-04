#!/usr/bin/env bash
# Release gema jekyll-koziolekweb-tags.
#
# Użycie:  ./release.sh <wersja> [--dry-run]     np. ./release.sh 0.5.0
#
# Kroki: sprawdzenia -> testy -> podbicie version.rb -> CHANGELOG (Unreleased -> wersja)
#        -> build -> [potwierdzenie] -> commit + tag -> push -> gem push.
# Zastępuje `rake myrelease` (ten szuka pliku VERSION, którego nie ma, i dopisuje cały git log).
# --dry-run: wszystko do builda włącznie, bez commita, tagu i pushy (zmiany w plikach są cofane).
set -euo pipefail
cd "$(dirname "$0")"

VERSION="${1:-}"; DRY=0
[[ "${2:-}" == "--dry-run" ]] && DRY=1
[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Użycie: $0 <x.y.z> [--dry-run]" >&2; exit 1; }

GEMSPEC=$(ls ./*.gemspec | head -1)
NAME=$(ruby -e 'puts Gem::Specification.load(ARGV[0]).name' "$GEMSPEC")
VERSION_FILE=lib/jekyll/koziolekweb/tags/version.rb
TAG="v$VERSION"
die() { echo "BŁĄD: $*" >&2; exit 1; }
step() { echo; echo "==> $*"; }

step "Sprawdzenia"
[[ "$(git rev-parse --abbrev-ref HEAD)" == "master" ]] || die "nie jesteś na master"
# untracked (stare .gem, swap Vima) nie blokują, zmiany w śledzonych plikach tak
[[ -z "$(git status --porcelain --untracked-files=no)" ]] || die "niezacommitowane zmiany w śledzonych plikach (zacommituj je najpierw)"
git rev-parse "$TAG" >/dev/null 2>&1 && die "tag $TAG już istnieje"
if curl -sf "https://rubygems.org/api/v1/versions/$NAME.json" | grep -q "\"number\":\"$VERSION\""; then
  die "wersja $VERSION jest już na rubygems.org"
fi
git fetch -q origin && [[ "$(git rev-parse HEAD)" == "$(git merge-base HEAD origin/master)" ]] || die "lokalny master jest za origin/master (zrób pull) lub rozjechany"
grep -q '^## Unreleased' CHANGELOG.md || echo "UWAGA: brak sekcji '## Unreleased' w CHANGELOG.md, dopiszę tylko nagłówek wersji"

step "Testy"
ruby -Ilib -Itest -e 'Dir["test/test_*.rb"].sort.each { |f| require "./" + f }'

step "Podbicie wersji -> $VERSION"
sed -i -E "s/VERSION = \"[0-9.]+\"/VERSION = \"$VERSION\"/" "$VERSION_FILE"
grep -q "VERSION = \"$VERSION\"" "$VERSION_FILE" || die "nie udało się zmienić $VERSION_FILE"
if grep -q '^## Unreleased' CHANGELOG.md; then
  sed -i "s/^## Unreleased/## $VERSION/" CHANGELOG.md
else
  printf '## %s\n\n' "$VERSION" | cat - CHANGELOG.md > CHANGELOG.md.tmp && mv CHANGELOG.md.tmp CHANGELOG.md
fi

step "Build"
BUILD_DIR=pkg
mkdir -p "$BUILD_DIR"
gem build "$GEMSPEC" --output "$BUILD_DIR/$NAME-$VERSION.gem"
GEM_FILE="$BUILD_DIR/$NAME-$VERSION.gem"

if [[ $DRY -eq 1 ]]; then
  step "DRY RUN: cofam zmiany w version.rb i CHANGELOG.md"
  git checkout -- "$VERSION_FILE" CHANGELOG.md
  echo "Zbudowano $GEM_FILE, nic nie wypchnięto."
  exit 0
fi

echo
git --no-pager diff --stat
read -r -p "Wydać $NAME $VERSION (commit, tag, push, gem push)? [tak/N] " ANS
if [[ "$ANS" != "tak" ]]; then
  git checkout -- "$VERSION_FILE" CHANGELOG.md
  echo "Przerwano, zmiany cofnięte."; exit 1
fi

step "Commit i tag"
git add "$VERSION_FILE" CHANGELOG.md
git commit -m "release $TAG"
git tag -a "$TAG" -m "Release $TAG"

step "Push do origin (commit + tag)"
git push origin master "$TAG"

step "gem push (może zapytać o OTP)"
gem push "$GEM_FILE"

cat <<EOF

Gotowe: $NAME $VERSION.
W blogu: zmień wersję w Gemfile na "~> $VERSION" i uruchom: bundle update $NAME
EOF
