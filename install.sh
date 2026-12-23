#!/usr/bin/env bash
# Install, update or remove arxiv-sort for the current user. No root needed.
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: ./install.sh [--timer | --uninstall | --help]

  (no option)   install or update the script; an existing configuration is kept
  --timer       the same, and switch on the daily run
  --uninstall   remove the script and the timer; keeps configuration and saved data
EOF
}

action=install
case "${1:-}" in
    "") ;;
    --timer) action=timer ;;
    --uninstall) action=uninstall ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
esac
if [ $# -gt 1 ]; then usage >&2; exit 2; fi

here=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
bin="$HOME/.local/bin"
conf="${XDG_CONFIG_HOME:-$HOME/.config}"
data="${XDG_DATA_HOME:-$HOME/.local/share}/arxiv-sort"
units="$conf/systemd/user"

if [ "$action" = uninstall ]; then
    systemctl --user disable --now arxiv-sort.timer 2>/dev/null || true
    rm -f "$bin/arxiv-sort" "$units/arxiv-sort.service" "$units/arxiv-sort.timer"
    systemctl --user daemon-reload 2>/dev/null || true
    echo "Removed arxiv-sort. Kept, delete by hand if unwanted:"
    echo "  $conf/arxiv-sort"
    echo "  $data"
    exit 0
fi

if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null; then
    echo "Python 3.11 or later is required." >&2
    exit 1
fi

mkdir -p "$bin" "$conf/arxiv-sort" "$units"
install -m 755 "$here/arxiv-sort.py" "$bin/arxiv-sort"
install -m 644 "$here/systemd/arxiv-sort.service" "$here/systemd/arxiv-sort.timer" "$units/"
echo "Installed $bin/arxiv-sort"

if [ -e "$conf/arxiv-sort/config.toml" ]; then
    echo "Kept your configuration: $conf/arxiv-sort/config.toml"
else
    install -m 644 "$here/config.example.toml" "$conf/arxiv-sort/config.toml"
    echo "Created $conf/arxiv-sort/config.toml: edit it to set your categories"
fi

if ! PATH="$PATH:$bin" command -v claude >/dev/null; then
    echo "Note: 'claude' was not found. Install Claude Code, or set claude_command in the configuration."
fi
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "Note: $bin is not in your PATH, so call the script by its full path." ;;
esac

if [ "$action" = timer ]; then
    systemctl --user daemon-reload
    systemctl --user enable --now arxiv-sort.timer
    echo "The daily run is on."
else
    # Pick up changed units if the timer is already in use.
    systemctl --user daemon-reload 2>/dev/null || true
    echo "To switch on the daily run: ./install.sh --timer"
fi
