# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A single-file Python script (`arxiv-sort.py`) that reads the day's arXiv RSS feed, has Claude label each paper with user-defined categories, and writes a static HTML page. `README.md` is the user documentation (options, settings, troubleshooting).

Constraints: Python 3.11+ standard library only, no third-party packages; per-user install, no root.

## Commands

There is no build step, linter configuration or test suite. Run the script straight from the repo:

```
./arxiv-sort.py -c config.example.toml -o /tmp/test.html                   # today's feed
./arxiv-sort.py -c config.example.toml -o /tmp/test.html -d YYYY-MM-DD     # a saved day, no feed fetch
bash -n install.sh                                                         # syntax check
```

- Runs read and write the user's real archive in `~/.local/share/arxiv-sort/`. Running with a different config discards and replaces that day's saved labels. Set `XDG_DATA_HOME` to a scratch directory when developing (copy a `<date>.json` into its `arxiv-sort/` subdirectory to use `--date`).
- Classification calls `claude -p` and counts towards the user's plan limits. To exercise everything else without it, use a config with `claude_command = "false"`: unlabelled papers land in "Not sorted yet" and the exit code is 1.
- The installed copy is `~/.local/bin/arxiv-sort`; repo edits only reach it, and the systemd timer, after `./install.sh`.

## Architecture

`main()` runs: `load_config` → `fetch_feed`/`parse_feed` → per-day JSON archive → `classify` → `render`.

- **The archive is the central state.** `<date>.json` holds `papers`, `channels`, `labels` (paper id → ordered matches) and `config_key`. It is saved before Claude is called, because the feed only carries the current day, and again after each batch, so a rerun classifies only papers missing from `labels`.
- **Missing vs. empty labels differ.** An id absent from `labels` means not sorted yet (will be retried); an empty list means Claude matched nothing (goes to `catch_all`).
- **`config_key` invalidates labels.** It hashes the model and the category titles and descriptions. A new setting that affects classification must be added to it; presentation settings should not be. Changes to `SYSTEM_PROMPT` are not covered: use `--resort`.
- **Claude returns labels only.** `ask_claude` constrains output with a JSON schema, then drops unknown ids and categories. Titles, abstracts and links always come from the feed; keep it that way. Paper text is untrusted: the CLI runs with no tools or MCP servers, and everything is passed through `escape` in the HTML.
- **Subscription billing.** `ask_claude` strips `ANTHROPIC_API_KEY` and `ANTHROPIC_AUTH_TOKEN` from the environment so that runs use the Claude plan.
- **Failure handling.** Per-batch problems raise `ClaudeError`, which `classify` logs before moving on (two passes in total); the page is still written, with a warning. Configuration and feed errors use `sys.exit`. An empty feed (weekend, holiday) exits 0 without touching existing pages.
- **Rendering.** A paper has its full entry under its best match only, and a one-line pointer under each further match.

## Keeping things in sync

A new or changed setting touches `load_config`, `config.example.toml` and the README table. Paths are defined separately in `arxiv-sort.py` (`CONFIG_PATH`, `DATA_DIR`) and `install.sh`; both honour the XDG variables.
