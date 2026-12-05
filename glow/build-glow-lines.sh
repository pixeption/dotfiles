#!/bin/sh
# Builds ~/.local/bin/glow-lines: Glow with a line between table rows, which Glamour has no setting for.
set -eu
command -v go >/dev/null || { echo "go is missing: brew install go" >&2; exit 1; }
version=${1:-v$(glow --version | awk '{print $3}')}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

git clone -q --depth 1 --branch "$version" https://github.com/charmbracelet/glow "$tmp/glow"
cd "$tmp/glow"
go mod download charm.land/glamour/v2
cp -R "$(go list -m -f '{{.Dir}}' charm.land/glamour/v2)" "$tmp/glamour"
chmod -R u+w "$tmp/glamour"

table="$tmp/glamour/ansi/table.go"
sed -i '' 's/ctx\.table\.lipgloss\.BorderBottom(false)/&; ctx.table.lipgloss.BorderRow(true)/' "$table"
grep -q 'BorderRow(true)' "$table" || { echo "patch did not apply to $version" >&2; exit 1; }

go mod edit -replace charm.land/glamour/v2="$tmp/glamour"
go build -trimpath -ldflags "-s -w -X main.Version=$version" -o "$HOME/.local/bin/glow-lines" .
echo "built glow-lines from Glow $version"
