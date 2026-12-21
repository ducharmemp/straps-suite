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

`integration.lua` loads these sibling directories: `straps`, `straps-buff`, `straps-chartifier`, `straps-classifier`, `straps-diagrams`, `straps-divergent`, `straps-exoskeleton`, `straps-eyecandy`, `straps-kagi`, `straps-management`, `straps-precedent`, `straps-recipes`, `straps-related`, `straps-renamer`, `straps-render.nvim`, `straps-tables`, and `straps-messaging` or, when that directory is absent, `straps-message-protocol`. It loads buff.nvim from `straps-buff/.deps/buff`, which is git-ignored. Create it with `(cd straps-buff && nix run path:.#fetch-deps --no-write-lock-file)`, or by entering the straps-buff dev shell. To use other paths, set `STRAPS_SUITE_SOURCES` to a JSON object that maps each name in `tests/integration.lua` to a directory.

Outside Nix, `integration.lua` needs a SQLite shared library that `dlopen` can find. On NixOS, point `LD_LIBRARY_PATH` at the nixpkgs SQLite:

```sh
LD_LIBRARY_PATH=$(nix eval --raw nixpkgs#sqlite.out)/lib STRAPS_SUITE_ECO_ROOT=$PWD nvim --headless -u NONE -l straps-suite/tests/integration.lua
```

## Documentation

Behavior changes go in `doc/straps-suite.txt` in the same change. Change `README.md` only when the change alters the pitch, the requirements, the install steps, the quick start, the headline features or a data disclosure; the README holds no full option reference, limits or edge cases.
