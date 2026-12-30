# Contributing to straps-suite

## Tests

Run these commands from the directory that contains `straps-suite/` and its sibling checkouts:

```sh
nvim --headless -u NONE -l straps-suite/tests/run.lua
STRAPS_SUITE_ECO_ROOT=$PWD nvim --headless -u NONE -l straps-suite/tests/integration.lua
nix build --no-link --no-write-lock-file path:./straps-suite
nix flake check --no-write-lock-file path:./straps-suite
```

`tests/run.lua` runs the unit tests and `tests/integration.lua` sets up the suite against the sibling checkouts. `nix flake check` also runs the lazy.nvim, vim.pack and Nixvim checks defined in `flake.nix`. Each command exits with status 0 when its tests pass.

The `unit-nightly` and `integration-nightly` checks run those two files on the Neovim nightly that `flake.lock` pins, on every system except `x86_64-darwin`. A weekly CI run uses the newest nightly.

`integration.lua` loads these sibling directories: `straps`, `straps-brief`, `straps-buff`, `straps-chartifier`, `straps-classifier`, `straps-diagrams`, `straps-divergent`, `straps-everything`, `straps-exoskeleton`, `straps-eyecandy`, `straps-kagi`, `straps-management`, `straps-org`, `straps-precedent`, `straps-recipes`, `straps-related`, `straps-renamer`, `straps-render.nvim`, `straps-tables`, and `straps-messaging` or, when that directory is absent, `straps-message-protocol`. It loads buff.nvim from `straps-buff/.deps/buff`, which is git-ignored. Create it with `(cd straps-buff && nix run path:.#fetch-deps --no-write-lock-file)`, or by entering the straps-buff dev shell. To use other paths, set `STRAPS_SUITE_SOURCES` to a JSON object that maps each name in `tests/integration.lua` to a directory.

Outside Nix, `integration.lua` needs a SQLite shared library that `dlopen` can find. On NixOS, point `LD_LIBRARY_PATH` at the nixpkgs SQLite:

```sh
LD_LIBRARY_PATH=$(nix eval --raw nixpkgs#sqlite.out)/lib STRAPS_SUITE_ECO_ROOT=$PWD nvim --headless -u NONE -l straps-suite/tests/integration.lua
```

## Dependency updates

Renovate groups revision updates for the inputs listed in `renovate.json` into one PR. **Require the `test` status check on the default branch before giving the [Renovate GitHub App](https://github.com/apps/renovate) access to `straps-suite`.** Renovate merges the group after checks pass, subject to branch rules.

Run `nix flake check --no-update-lock-file` from the suite root before activation. If Nix reports a stale lock, run `nix flake lock`, review the changes and repeat the check. On the first hosted PR, verify that Renovate updates both `flake.nix` and `flake.lock` and that `test` passes before merge.

Review other inputs by hand, including both Buff inputs, Render, Related, Messaging and infrastructure dependencies. Check the matching pins in `lazy.lua`, `tests/lazy.lua` and `doc/straps-suite.txt` when changing compatibility revisions. For Messaging, check the Android upgrade instructions.

## Documentation

Behavior changes go in `doc/straps-suite.txt` in the same change. Change `README.md` only when the change alters the pitch, the requirements, the install steps, the quick start, the headline features or a data disclosure; the README holds no full option reference, limits or edge cases.
