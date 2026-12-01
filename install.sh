#!/usr/bin/env bash
# Install this Helix config and its Steel extensions into ~/.config.
#
# Existing files are backed up next to the originals as <file>.bak-<timestamp>.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
HELIX_DIR="$CONFIG_HOME/helix"
CMADE_DIR="$CONFIG_HOME/cmade"
STAMP="$(date +%Y%m%d-%H%M%S)"

mkdir -p "$HELIX_DIR/themes" "$CMADE_DIR/snippets"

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

cp "$REPO_DIR/cmade/cmakep.scm"             "$CMADE_DIR/"
cp "$REPO_DIR/cmade/cmakep-core.scm"        "$CMADE_DIR/"
cp "$REPO_DIR/cmade/README.md"              "$CMADE_DIR/"
cp "$REPO_DIR/cmade/snippets/snippets.toml" "$CMADE_DIR/snippets/"
cp "$REPO_DIR/cmade/snippets/snippet_server.py" "$CMADE_DIR/snippets/"

# helix.scm does (require "cmakep.scm"), so the plugin must be reachable from
# the Helix config directory. Symlink it to the single copy in ~/.config/cmade.
ln -sf "$CMADE_DIR/cmakep.scm"      "$HELIX_DIR/cmakep.scm"
ln -sf "$CMADE_DIR/cmakep-core.scm" "$HELIX_DIR/cmakep-core.scm"

# languages.toml points at the snippet server with an absolute path. Rewrite it
# for the machine we are installing on.
sed -i "s|/home/thanasis|$HOME|g" "$HELIX_DIR/languages.toml"

echo "Installed Helix config to $HELIX_DIR"
echo "Installed Steel extensions to $CMADE_DIR"
echo "Restart Helix to pick everything up."
