# repo-root.yazi

A [Yazi](https://github.com/sxyazi/yazi) plugin that marks directories that are the root of a
[jj (Jujutsu)](https://github.com/jj-vcs/jj) or git repository, and shows their state at a glance.

| Sign | Meaning |
|---|---|
| `󰊢` green | everything committed and pushed |
| `󰊢` orange + `` yellow | uncommitted work in the working copy |
| `󰊢` orange + `` blue | commits not pushed yet |

A directory counts as a repository root when it contains `.jj/repo`, `.git/HEAD`, or a `.git` file
(worktrees, submodules). An empty `.git` or `.jj` folder is ignored.

All commands are read-only: jj runs with `--ignore-working-copy` (no snapshot, no new operation),
git runs with `--no-optional-locks`. In colocated jj repositories, the count of uncommitted
files comes from `git status`, so it is always current. In jj-only repositories it reflects the
last snapshot.

The state is read when Yazi loads the directory listing.

Requires Yazi 26.8.15 or newer and a Nerd Font.

## Install

```sh
ya pkg add TomLebeda/repo-root
```

In `~/.config/yazi/init.lua`:

```lua
require("repo-root"):setup()
```

In `~/.config/yazi/yazi.toml`:

```toml
[[plugin.prepend_fetchers]]
url = "*/"
run = "repo-root"
group = "repo-root"
```

## Options

All options are optional:

```lua
require("repo-root"):setup({
	order = 1600, -- position in the linemode, relative to other plugins (git.yazi uses 1500)
	sign = "󰊢",
	wip_sign = "",
	unpushed_sign = "",
	style = ui.Style():fg("#fab387"), -- repository with work in progress
	synced_style = ui.Style():fg("#a6e3a1"), -- repository fully committed and pushed
	wip_style = ui.Style():fg("#f9e2af"),
	unpushed_style = ui.Style():fg("#89b4fa"),
})
```

## Note

Yazi's fetcher API is marked as unstable, so this plugin may need changes after a Yazi update.
It follows the structure of the official [git.yazi](https://github.com/yazi-rs/plugins/tree/main/git.yazi).
