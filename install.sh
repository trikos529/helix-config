#!/usr/bin/env bash
# Install this Helix config and its Steel extensions into ~/.config.
#
# Existing files are backed up next to the originals as <file>.bak-<timestamp>.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
HELIX_DIR="$CONFIG_HOME/helix"
CMADE_DIR="$CONFIG_HOME/cmade"
SNIPPETS_DIR="$CONFIG_HOME/snippets"
STAMP="$(date +%Y%m%d-%H%M%S)"

mkdir -p "$HELIX_DIR/themes" "$CMADE_DIR" "$SNIPPETS_DIR"

backup() {
  local target="$1"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    cp -a "$target" "$target.bak-$STAMP"
  fi
}

for f in config.toml languages.toml init.scm helix.scm themes/custom.toml; do
  backup "$HELIX_DIR/$f"
done

cp "$REPO_DIR/helix/config.toml"            "$HELIX_DIR/"
cp "$REPO_DIR/helix/languages.toml"         "$HELIX_DIR/"
cp "$REPO_DIR/helix/init.scm"               "$HELIX_DIR/"
cp "$REPO_DIR/helix/helix.scm"              "$HELIX_DIR/"
cp "$REPO_DIR/helix/themes/custom.toml"     "$HELIX_DIR/themes/"

cp "$REPO_DIR/cmade/cmade.scm"              "$CMADE_DIR/"
cp "$REPO_DIR/cmade/cmade-core.scm"         "$CMADE_DIR/"
cp "$REPO_DIR/cmade/README.md"              "$CMADE_DIR/"

cp "$REPO_DIR/snippets/snippets.toml"         "$SNIPPETS_DIR/"
cp "$REPO_DIR/snippets/snippet_server.py"     "$SNIPPETS_DIR/"
cp "$REPO_DIR/snippets/snippets.html"         "$SNIPPETS_DIR/"
cp "$REPO_DIR/snippets/render_snippets.py"    "$SNIPPETS_DIR/"
cp "$REPO_DIR/snippets/README.md"             "$SNIPPETS_DIR/"

# helix.scm does (require "cmade.scm"), so the plugin must be reachable from
# the Helix config directory. Symlink it to the single copy in ~/.config/cmade.
ln -sf "$CMADE_DIR/cmade.scm"      "$HELIX_DIR/cmade.scm"
ln -sf "$CMADE_DIR/cmade-core.scm" "$HELIX_DIR/cmade-core.scm"

# Drop the symlinks left behind by the old cmakep name.
rm -f "$HELIX_DIR/cmakep.scm" "$HELIX_DIR/cmakep-core.scm"

# languages.toml points at the snippet server with an absolute path. Rewrite it
# for the machine we are installing on (portable sed: works with GNU and BSD).
tmp="$(mktemp)"
sed "s|/home/thanasis|$HOME|g" "$HELIX_DIR/languages.toml" > "$tmp"
mv "$tmp" "$HELIX_DIR/languages.toml"

echo "Installed Helix config to $HELIX_DIR"
echo "Installed the cmade plugin to $CMADE_DIR"
echo "Installed the snippet server to $SNIPPETS_DIR"
echo "Restart Helix to pick everything up."
