# straps-suite

straps-suite configures Straps and twelve extensions through one options table. It owns setup order, optional keymaps, and attention status. Configure the suite before opening a Straps session.

The default classifier runs in auto mode: it sends each assessed tool call, the tool's source, the working directory, computed facts, your first message in the session, up to eight earlier messages that limit, defer, cancel or sign off on the work, your last four messages, your `ask_user` answers, the last 2000 bytes of the agent message your latest message replies to and any `environment` entries you set to the selected adapter, [TypeSafe](https://typesafe.ai) by default or Anthropic or OpenAI with `best_effort.first_judge`, before the human approval dialog. A call the first judge allows but scores as possibly risky, or blocks without being sure, goes with the same data to a second judge, Anthropic by default (OpenAI when that is your only login); `best_effort.second_judge = false` turns it off. The second judge can stop the first kind and release the second. Shell calls also carry the session's recent commands, files the agent wrote that the command uses, and limiting sentences from `AGENTS.md` and `CLAUDE.md`. A rejected assessed call has still been disclosed. Without a working credential for the first judge, calls requiring assessment are denied; without one for the second, risky calls are denied. Review this disclosure before enabling the suite.

## Included plugins

| Extension key | Plugin | Purpose |
| --- | --- | --- |
| `divergent` | [straps-divergent](https://github.com/ducharmemp/straps-divergent) | Copy a conversation into a forked session |
| `exoskeleton` | [straps-exoskeleton](https://github.com/ducharmemp/straps-exoskeleton) | Shared org collaboration notebooks |
| `chartifier` | [straps-chartifier](https://github.com/ducharmemp/straps-chartifier) | Numeric charts |
| `diagrams` | [straps-diagrams](https://github.com/ducharmemp/straps-diagrams) | Flow and sequence diagrams with file references |
| `buff` | [straps-buff](https://github.com/ducharmemp/straps-buff) | Buff browser tools |
| `kagi` | [straps-kagi](https://github.com/ducharmemp/straps-kagi) | Kagi search and page extraction |
| `renamer` | [straps-renamer](https://github.com/ducharmemp/straps-renamer) | Model-generated session titles |
| `messenger` | [straps-messaging](https://github.com/ducharmemp/straps-messaging) | Encrypted message inbox and composer |
| `recipes` | [straps-recipes](https://github.com/ducharmemp/straps-recipes) | Suggestions for recurring read-tool sequences |
| `related` | [straps-related](https://github.com/ducharmemp/straps-related) | Project-local historical file associations |
| `management` | [straps-management](https://github.com/ducharmemp/straps-management) | Check for Straps updates with `:StrapsUpdates` |
| `classifier` | [straps-classifier](https://github.com/ducharmemp/straps-classifier) | Auto-mode tool classification by TypeSafe, Anthropic or OpenAI |

All extensions are enabled. Automatic renaming is disabled; `:StrapsRenameAuto` remains available and sends a transcript excerpt to the session's provider when invoked. Kagi requests disclose queries and URLs to Kagi and may incur charges. The classifier runs in auto mode, described below. The suite adds no publishing bypass.

## Requirements

Use Neovim 0.11 or newer, curl, Straps provider credentials, and a credential for the classifier adapter. The default TypeSafe adapter reads `TYPESAFE_API_KEY` or the classifier's supported key store; the Anthropic and OpenAI adapters use the Straps provider credentials. Kagi requires its own credentials; `:StrapsKagiLogin` stores them without putting a key in command arguments.

The suite registers `message_app` and `ask_app` for the paired phone and `messenger_draft` for local drafts. Set `extensions.messenger.agent_messages = false` to disable the phone tools or `extensions.messenger.agent_drafts = false` to disable the draft tool.

The messenger extension runs `straps-message-client` from `PATH` and keeps its state in `stdpath('state') .. '/straps-messenger'`. The Nixvim module and `trynix` put the helper on Neovim’s `PATH`. For other installations, install the flake’s `straps-message-client` package or build the helper yourself. Follow [the pairing instructions](https://github.com/ducharmemp/straps-messaging#set-up-a-pair) before sending messages. Set `extensions.messenger.helper` to a command name or an absolute path, and `extensions.messenger.state` to an absolute path, to override either. Without the helper, the `:Messenger*` commands report an error when run.

The browser extension requires Buff API v1 at revision `f1bdd8eb5930eade7de888ae3431eafd0ad126b7`. Install Chromium or Chrome separately with its sandbox enabled. Set `BUFF_CHROME` when Buff cannot locate the executable. The suite does not install a browser executable.

## Nixvim

Add the suite flake input, then import one module:

```nix
{
  inputs.straps-suite.url = "github:ducharmemp/straps-suite";
}
```

In the Nixvim configuration:

```nix
{
  imports = [ inputs.straps-suite.nixvimModules.default ];
  plugins.straps-suite = {
    enable = true;
    settings = {
      keymaps = "<leader>t";
      extensions.renamer.auto.enabled = false;
    };
  };
}
```

`plugins.straps-suite.enable` enables the suite. `settings` supplies the shared options table. `package` overrides the suite package. The module packages Straps, all twelve extensions, and compatible Buff. It calls `prepare(settings)` through `extraConfigLuaPre`, then `setup(settings)` through `extraConfigLua`. Both calls run during editor initialization with dependency modules available; dependency plugin scripts run afterward.

Remove separate Straps, extension, and Buff setup configuration. Do not enable their individual Nixvim setup modules alongside the suite. Install Chromium through your system configuration if browser tools are enabled.

## lazy.nvim

Nix uses the revisions in the suite's `flake.lock`. The lazy.nvim example pins Buff for compatibility and otherwise follows upstream unless you pin revisions in your lazy.nvim configuration or lockfile.

Keep the options table local to the spec file and pass the same table to both phases:

```lua
local opts = {
  keymaps = '<leader>t',
  extensions = {
    renamer = { auto = { enabled = false } },
  },
}

return {
  'ducharmemp/straps-suite',
  lazy = false,
  dependencies = {
    'ducharmemp/straps',
    'ducharmemp/straps-divergent',
    'ducharmemp/straps-exoskeleton',
    'ducharmemp/straps-chartifier',
    'ducharmemp/straps-diagrams',
    { 'ducharmemp/buff.nvim', commit = 'f1bdd8eb5930eade7de888ae3431eafd0ad126b7' },
    'ducharmemp/straps-buff',
    'ducharmemp/straps-kagi',
    'ducharmemp/straps-renamer',
    'ducharmemp/straps-messaging',
    'ducharmemp/straps-management',
    'ducharmemp/straps-recipes',
    'ducharmemp/straps-related',
    'ducharmemp/straps-classifier',
  },
  init = function(plugin)
    vim.opt.runtimepath:prepend(plugin.dir)
    require('straps_suite').prepare(opts)
  end,
  config = function()
    require('straps_suite').setup(opts)
  end,
}
```

Do not add `opts`, `config`, or separate setup calls to the dependencies. `init` must run before their plugin scripts. The suite's preparation suppresses the Chartifier, Diagrams and Renamer automatic plugin files so the suite can register them after core setup. Preparation rejects their already-loaded plugin flags; restart Neovim if any of them ran first.

## Setup lifecycle

`require('straps_suite').prepare(opts)` resolves the options before dependency plugin scripts run. `require('straps_suite').setup(opts)` uses the same resolved options after dependencies load. With another plugin manager, reproduce those two phases. Calling only `setup()` after automatic dependency registration is too late.

Identical repeated calls are no-ops. Changed options after preparation or setup require a restart. A partial setup failure also requires a restart; setup does not roll back registration. An enabled dependency that is missing raises an error. Finish setup before opening any session so the classifier installs before Straps freezes its guards.

## Configuration

The suite accepts only these top-level keys:

| Key | Default | Effect |
| --- | --- | --- |
| `core` | Table below | Passed to `require('straps').setup()` |
| `extensions` | All twelve enabled | Each short name accepts `false` or a settings table for that extension |
| `browser` | `{}` | Passed to `require('buff').setup()` |
| `keymaps` | `'<leader>t'` | Mapping prefix; `false` disables suite mappings |
| `attention` | `true` | Enables suite attention tracking |

Unknown suite keys and extension names are errors. The suite merges settings into its defaults. Use `extensions = { buff = false }` to skip browser tool registration; nonempty `browser` settings require the Buff extension. Each upstream extension processes its own settings, including warnings or errors for unsupported options.

An extension set to `false` skips suite setup; its dependency remains installed. Chartifier, Diagrams and Renamer automatic plugin scripts remain suppressed. Commands that dependency plugin scripts register remain available. Collaboration commands can register Exoskeleton tools when invoked. These switches are configuration controls and do not revoke permission or remove installed packages.

The suite's core defaults are:

```lua
{
  max_spawn_depth = 4,
  compact_keep_turns = 2,
  context_management = {
    enabled = false,
    mode = 'mechanical',
    trigger = 0.85,
    target = 0.7,
    keep_turns = 2,
    reserve_tokens = 4096,
    minimum_savings = 128,
    idle_compaction = false,
  },
}
```

The suite configures the classifier in auto mode and sets nothing else for it:

```lua
extensions = {
  classifier = {
    best_effort = { enabled = true, acknowledge_risk = true, disclosure_approved = true, auto = true },
  },
}
```

Auto mode decides from your messages in the session and four default prohibitions: destroying data that cannot be recovered, changing a production or protected system, changing a target nobody named, and doing what you told the agent not to do. It needs no startup scope. **The suite accepts the classifier's risk and disclosure acknowledgements for you.** When the classifier objects to a call, Straps asks you whether to run it anyway, even when a grant would otherwise allow it; your grants never answer that prompt. Missing credentials, classifier errors and changes to a session transcript deny calls requiring assessment without asking. The classifier can remove permission; it cannot grant it.

In a valid session context, stock `spawn`, `spawn_wait`, and `send_message` skip classifier assessment; same-name replacements still require assessment. Core confirmation, guards, and child permission limits still apply. A child can send its task to its provider. The suite does not enable contextual authorization.

To add restrictions on top of your requests, set `best_effort.operator_scope`, for example `{ extensions = { classifier = { best_effort = { operator_scope = "Never touch the prod cluster." } } } }`; the other auto settings stay. To name infrastructure you trust, such as your source host or an internal API and where its credential lives, set `best_effort.environment` to a list of strings; never put a credential value in it. To use the strict classifier instead, set `extensions = { classifier = { best_effort = false } }`. See the classifier documentation before changing its policy.

## Recipes

`extensions.recipes` defaults to `{}`. The suite sets up Recipes before Related. **Set `extensions.recipes = false` to skip Recipes setup.** Recipes has no settings of its own and does not require Related.

In eligible top-level sessions, Recipes can append a suggestion to the third result when a sequence of three distinct default read tools occurred in at least two of the project's last 16 successful runs. Each run gets at most one suggestion. The same sequence stays suppressed until 16 successful project runs finish after the suggestion, even if the proposing run is cancelled.

Recipes keeps project history in memory for the current Neovim process. It records tool names and run bookkeeping without retaining arguments or result content. It suggests proposing a tool or skill and never installs either or writes to `.straps.lua`. See the [Recipes documentation](https://github.com/ducharmemp/straps-recipes) for eligibility and history limits.

## Update checks

Run `:StrapsUpdates` to check for updates. **Each check sends repository names and installed commit hashes to GitHub.** The suite starts no automatic checks unless you set `extensions.management.auto_check = true`. Set `extensions.management = false` to omit the command. Git checkout discovery requires Git on `PATH`.

Nixvim checks the default suite package as a unit when the flake supplies a revision. For a package override or local input without a revision, supply `extensions.management.revisions` with full commit hashes for official inputs that track the default branch. An explicit map replaces the suite revision, including when the map is empty.

## Related files
`extensions.related` defaults to `{}`, delegating the limit to the plugin. The plugin defaults to five hints and accepts integers from 1 through 5; lower overrides remain supported. Set `extensions.related = false` to skip registration. Related registers before the classifier. Learning and suggestions remain enabled with the classifier installed; the classifier's tool-call checks remain unchanged.

Eligible top-level sessions learn project-local file associations from saved writes and from successful `read_file` calls paired with visible `glob` matches in the same completed turn. A read and glob can teach the plugin without saving a file. After enough prior turns, `read_file` can append bounded historical path hints. Hints are untrusted data. The Nix package includes the SQLite shared library and substitutes its absolute path into the related plugin. With lazy.nvim, install a loadable SQLite shared library or set `STRAPS_RELATED_SQLITE_LIB` to its absolute path. See the related plugin documentation for eligibility, storage, and privacy details.

## Context management

Mechanical mode archives eligible old tool results and leaves receipts for retrieval. It preserves user and assistant prose. Protected content can prevent reduction to the target; enabled context management does not guarantee that a request fits.

Dispatch requires a known model input allowance. Unknown model limits block dispatch. A combined `context_limit` requires an effective output reservation. For a custom provider or missing metadata, set `core.context_management.input_limit` to a reviewed allowance within the actual provider limit. An override cannot increase the provider's capacity. The request budget is an estimate and does not guarantee provider acceptance.

Summary mode is an explicit opt-in through `core.context_management.mode = 'summary'`. It makes additional provider requests and incurs tokens. It refuses the Codex route. Structural validation does not establish summary fidelity. Read `:help straps-context-management` before enabling it.

The suite disables the context manager by default, and the legacy `auto_compact_tokens` and `auto_compact_bytes` thresholds remain unset. Enable mechanical context management with:

```lua
local opts = {
  core = { context_management = { enabled = true } },
}
```

For an explicit legacy token threshold, choose a value from the selected model's reviewed budget:

```lua
local opts = {
  core = {
    context_management = { enabled = false },
    auto_compact_tokens = reviewed_token_threshold,
  },
}
```

`reviewed_token_threshold` is a value you must supply. No single threshold applies to every model. Pass the chosen options through both lifecycle phases.

## Keymaps and attention

Suite mappings preserve existing mappings. An installed which-key receives optional mapping descriptions; which-key is not required. Set `keymaps = false` to install no suite mappings, or choose another prefix.

All mappings use normal mode. Append these suffixes to the configured prefix:

| Suffix | Scope | Action |
| --- | --- | --- |
| `n` | Global | New session in a split |
| `v` | Global | New session in a vertical split |
| `t` | Global | New session in a tab |
| `r` | Global | Resume latest in a split |
| `V` | Global | Resume latest in a vertical split |
| `T` | Global | Resume latest in a tab |
| `R` | Global | Resume picker |
| `a` | Global | Agents buffer |
| `s` | Global | Enter transcript search |
| `m` | Global | Model picker |
| `e` | Global | Effort picker |
| `p` | Global | Provider picker |
| `x` | Straps buffer | Stop run |
| `c` | Straps buffer | Continue run |
| `g` | Straps buffer | Enter steering text |
| `k` | Straps buffer | Compact session |
| `N` | Straps buffer | Rename session |
| `u` | Straps buffer | Enter permission grants |

`require('straps_suite.attention').status()` returns text such as `2 working 1 finished`, omits zero components, and returns an empty string when idle. `require('straps_suite.attention').counts()` returns `{ running = N, finished = N }`; `waiting` is a deprecated alias of `finished` kept for statuslines written against the old name. Counts cover top-level sessions. Finished counts a completed run that has not been viewed while Neovim has focus. The counts skip cancelled runs. Viewing the session with focus clears it from the count. Core's `◆ waiting` means a session blocked on a permission request; this count is separate.

The suite reuses core `terminal_status` behavior rather than adding another terminal protocol. Set `core.terminal_status = false` to disable core terminal attention reports.

Zellij task-text integration and compatibility with old `StrapsZellij` globals are deferred. The suite defines no global status wrappers.

## Health and development

Run `:checkhealth straps_suite`, or call `require('straps_suite.health').check()`. Consult each extension's help for its tool contracts and credentials.

From the ecosystem root containing `straps-suite/`, use these verification commands:

```sh
nvim --headless -u NONE -l straps-suite/tests/run.lua
STRAPS_SUITE_ECO_ROOT=$PWD nvim --headless -u NONE -l straps-suite/tests/integration.lua
nix build --no-link --no-write-lock-file path:./straps-suite
nix flake check --no-write-lock-file path:./straps-suite
```

These commands describe verification; they do not record test outcomes.

## License

MIT. See [LICENSE](LICENSE).
