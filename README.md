# arxiv-sort

Sorts the day's arXiv announcements into categories you define, and writes them
to a static HTML page with titles, abstracts and links.

The script reads the arXiv RSS feed, asks Claude which categories each paper
matches, and builds the page. Claude returns labels only: titles, abstracts and
links always come straight from the feed. Replacements are left out; new papers
and cross-lists are kept.

The script runs on its own, whenever you call it. The optional daily run uses a
systemd user timer, so that part needs Linux with systemd. On other systems,
such as macOS, run the script by hand or with another scheduler: see
[Without systemd](#without-systemd-macos-and-others).

## Requirements

- Python 3.11 or later (no extra packages)
- [Claude Code](https://code.claude.com/docs), installed and signed in with your
  Claude plan. Runs count towards your plan's usage limits.
- systemd, only for the automatic daily run

## Install

```
./install.sh
```

This installs for your user only, without root:

| File in this repo | Installed as |
| --- | --- |
| `arxiv-sort.py` | `~/.local/bin/arxiv-sort` |
| `config.example.toml` | `~/.config/arxiv-sort/config.toml`, only if you don't have one yet |
| `systemd/arxiv-sort.service`, `.timer` | `~/.config/systemd/user/` |

To update, pull or edit the repo and run `./install.sh` again. Your
configuration is kept. To remove the script and timer, run
`./install.sh --uninstall`; your configuration and saved data stay.

## Configure

Edit `~/.config/arxiv-sort/config.toml`:

```toml
channels = ["astro-ph", "gr-qc"]

[[category]]
title = "Neutron star mergers"
description = """
Binary neutron star and neutron star-black hole mergers: simulations, ejecta,
kilonovae and remnants. Not isolated neutron stars or pulsars.
"""
```

Add one `[[category]]` block per topic. They appear on the page in this order.
Claude goes by the description, so say what belongs and what doesn't.

Other settings, which must go above the first `[[category]]`:

| Setting | Default | Meaning |
| --- | --- | --- |
| `channels` | (required) | Archives (`astro-ph`) or single categories (`astro-ph.HE`) |
| `model` | `"haiku"` | Claude model to use |
| `catch_all` | `"Everything else"` | Title of the section for unmatched papers |
| `batch_size` | `40` | Papers per call to Claude |
| `mathjax` | `true` | Render LaTeX; loads MathJax from the web when you open the page |
| `claude_command` | `"claude"` | How to start Claude Code |

If Claude Code is installed in a toolbox rather than on the host, try
`claude_command = "toolbox run claude"` (untested).

## Use

```
arxiv-sort --output ~/arxiv/today.html
```

| Option | Meaning |
| --- | --- |
| `-o`, `--output FILE` | Page to write. `{date}` becomes the announcement date. Can be repeated. Default: `./arxiv-{date}.html` |
| `-d`, `--date YYYY-MM-DD` | Rebuild a day fetched earlier, instead of reading today's feed |
| `--resort` | Ask Claude again even if the papers are already sorted |
| `-c`, `--config FILE` | Use another configuration file |

Running it twice on the same day reuses the saved labels. If you change a
category's title or description, or the model, the papers are sorted again.

To try out a new description on papers you have already seen:

```
arxiv-sort --date 2026-12-23 --output ~/arxiv/test.html
```

## Run it every day

### With systemd

```
./install.sh --timer
```

It runs Monday to Friday at 00:30 New York time, usually 06:30 in Rome, after the
feed updates. If the laptop was off or asleep, it runs once it is back and you
are logged in. Each run writes `~/arxiv/<date>.html` and `~/arxiv/latest.html`.

```
systemctl --user list-timers arxiv-sort.timer    # next run
systemctl --user start arxiv-sort.service        # run now
journalctl --user -u arxiv-sort.service          # log
systemctl --user disable --now arxiv-sort.timer  # switch off
```

### Without systemd (macOS and others)

The script itself does not use systemd, and should run anywhere Python and
Claude Code do, though it has not been tested on macOS. Either:

- run `./install.sh` without `--timer`. It also copies the two systemd files,
  which are harmless without systemd; or
- skip the installer and run the script from the repo, after editing the
  configuration:

  ```
  cp config.example.toml config.toml
  ./arxiv-sort.py --config config.toml --output ~/arxiv/today.html
  ```

On macOS, check `python3 --version` first: the Python that comes with Apple's
developer tools may be older than 3.11. The configuration and saved data use the
same `~/.config` and `~/.local/share` paths as on Linux.

For a daily run, have your own scheduler, such as launchd on macOS or cron, run
this command:

```
~/.local/bin/arxiv-sort --output ~/arxiv/{date}.html --output ~/arxiv/latest.html
```

- Schedule it Monday to Friday, some time after midnight New York time. The feed
  only carries the current day, so a day without a run is lost.
- Schedulers often have a shorter `PATH` than your terminal. If needed, start the
  command with the full path to Python 3.11 or later, and set `claude_command` to
  the full path of `claude`.
- launchd does not expand `~`, so write out the path to the script there.

## Troubleshooting

- **"No new papers in the feed":** normal at weekends and on arXiv holidays.
  Existing pages are left alone.
- **A "Not sorted yet" section:** Claude could not be reached, or a usage limit
  was hit. Retry just those papers with `--date`. The log has the reason.
- **"cannot find 'claude'":** set `claude_command` to the full path, which
  `command -v claude` prints.
- **Authentication error:** run `claude` in a terminal and sign in.
- **"was never fetched":** the RSS feed only carries the current day, so a day
  the script never ran on cannot be recovered.

## Saved data

Each day's papers and labels are kept in `~/.local/share/arxiv-sort/<date>.json`.
Deleting a file is safe, but that day can then no longer be rebuilt.
