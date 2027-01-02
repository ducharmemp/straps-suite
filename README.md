# straps-suite

[Straps](https://github.com/ducharmemp/straps) runs a coding agent inside Neovim. The session is an editable buffer, and you or the agent can redefine any tool. With straps-suite, you install Straps and nineteen extensions and configure them from one options table.

![The straps-eyecandy home screen, with a menu to "Start a new chat", take the tour, sign in or quit](https://raw.githubusercontent.com/ducharmemp/straps-eyecandy/main/doc/images/home.png)

## What you get

- Session forks, and shared notebooks that you and the agent both edit.
- GitHub issues and other remote lists as buffers you edit; `:w` shows the commands and `Y` runs them.
- Charts, diagrams and sortable tables beside the transcript; `gf` opens the files they reference.
- An agent that operates a Chromium or Chrome browser and searches the web through Kagi.
- A classifier that rates each agent tool call before it runs and stops or asks about risky ones.
- Read conversations, answer questions and approve or deny permission requests in the paired Android app through your own relay. Send messages to open sessions. By default the app checks for new messages about every 15 minutes in the background and, when its notifications are enabled, alerts you while it is closed or in the background; tap `↻` (Refresh inbox) to fetch them sooner.
- A home screen, a menu, statusline buttons, mouse support and formatted Markdown, for people new to Vim.

## Try it

The suite's `trynix` flake package starts Neovim with Straps and every extension configured. It needs an API key for [TypeSafe](https://typesafe.ai), a third-party rating service. The suite's classifier sends agent tool calls to TypeSafe, and some that TypeSafe scores as possibly risky to Anthropic or OpenAI under your login ([Data and costs](#data-and-costs), `:help straps-classifier-terms`). Without the key, it denies every such call, file reads included, without asking you. With Nix and flakes enabled, run these commands. The first reads the key without showing it or saving it in shell history.

```sh
read -rs TYPESAFE_API_KEY && export TYPESAFE_API_KEY
nix run github:ducharmemp/straps-suite#trynix
```

The suite's `trynix` opens Neovim on the home screen. Choose "Sign in" and a provider to give the agent a model. Run `:checkhealth straps_suite` to check the setup.

To try Straps without a TypeSafe key, run `nix run github:ducharmemp/straps#trynix`. That `trynix` opens plain Straps, with no classifier, no extensions and no home screen; run `:StrapsLogin`, then `:Straps`.

## Data and costs

**By default, the suite accepts the classifier's risk and data-sharing terms for you, and Straps and these extensions send data off your machine, some at a cost.** The suite accepts both terms by setting the classifier's `acknowledge_risk` and `disclosure_approved` to true; [Configuration](#configuration) explains both settings and how to turn them off. [doc/straps-suite.txt](doc/straps-suite.txt), which is `:help straps-suite-privacy` once installed, lists each recipient and links the full field lists; read it before you enable the suite.

| From | Sends | To | When | Cost |
| --- | --- | --- | --- | --- |
| Straps | Your API key or login token and the full session transcript, including file contents and command output that tools return | Your session's provider; `chatgpt.com` for a Codex login | Every request | Usage charges may apply to API-key requests; see your provider's pricing. A ChatGPT or Codex login draws on that account's quota |
| Straps | The URL and request of each `fetch_url` call; whatever a shell command sends; for a ChatGPT or Codex login, the authorization code and refresh token (`:help straps-privacy`) | The hosts the agent names; `auth.openai.com` for a ChatGPT or Codex login | After you approve the call or grant `net` or `exec`; at login and each token refresh | None from Straps |
| classifier | The tool call and its source, your messages, instruction-file sentences, related calls, files the agent wrote, link targets and file labels, browser tab details, environment entries; your TypeSafe key, to TypeSafe; your Anthropic or OpenAI login from Straps, to the second judge or to a first judge you set to Anthropic or OpenAI; full list: `:help straps-suite-privacy-classifier` | TypeSafe; also Anthropic or OpenAI (the second judge; at `chatgpt.com` with a Codex login) for calls TypeSafe allows but scores as possibly risky, other than reads, and `write_file`, `edit_file` or `patch_file` calls, or an undo of the session's own last edit, inside the project or a temporary directory, and calls TypeSafe blocks with low confidence | Before each assessed call; every agent tool call except Straps' stock `spawn`, `spawn_wait` and `send_message` is assessed | Usage charges may apply; see TypeSafe's, Anthropic's or OpenAI's pricing |
| kagi | Search queries with their filters, page URLs and your Kagi API key | Kagi | Each search or page fetch | Usage charges may apply; see Kagi's pricing |
| messenger | Your messages, agent replies, questions, permission requests with tool inputs, session titles, thread IDs, run status and open request IDs, the machine's host name, operating system, kernel, architecture, processor, core count, memory size and boot time, and each Neovim's working directory, encrypted. While the app's Machines tab is open, also processor, memory, swap, load and network use, and the process IDs, names, processor use and memory use of the commands that sessions started. The relay sees message sizes, timing, route and message IDs. The HTTPS proxy receives your devices' IP addresses, which the relay program discards. | Your relay, then your paired phone. Anyone with access to the app can answer questions, approve or deny requests and send session input. The session's provider receives your answers and messages. | Once paired, `session_sync` sends new conversations and prompts as they occur. `inbound_sessions` requests messages about every 8 seconds, sends the session list when it changes and repeats the machine description every 60 seconds. While the app's Machines tab is open, it sends live machine data every 2 seconds. Both default to on. `:MessengerSend`, `:MessengerReceive`, `:MessengerRetry` and the optional `watch` setting also contact the relay. | Relay hosting |
| renamer | A transcript excerpt | Your session's provider | By default, when a saved session's first run starts and after every third run; also when you run `:StrapsRenameAuto`. Set `extensions.renamer.auto.enabled = false` to stop automatic requests | Usage charges may apply; see your provider's pricing |
| divergent | The whole copied transcript, with every request the fork makes | The fork's provider: the source session's, unless a Lua caller of `fn.fork` sets `provider` | When you or the agent fork a session | Usage charges may apply; the copied transcript counts as input tokens on every request |
| org | Notebook diffs, and the Org files and notebooks the agent reads | Your session's provider, with the session | When the agent reads a notebook or you save one it subscribes to; each save starts a run in every idle subscribed session, up to five times until you write to it | Usage charges may apply; each started run uses the session's provider tokens |
| exoskeleton | Goal title, scope, requirement and check, plus the command, exit code, guarded output and any project path for an assessment, or the claim for a challenge. A goal completion review sends the project path, the whole specification, its revisions, the agent's final answer and the output of each command you approve | Your configured reviewer, which can use a different provider from the session | After you approve the request from `collab_goal_assess` or `collab_goal_challenge`. The assessment runs the command before asking. A goal that `:StrapsGoal`, `:StrapsGoalAttach` or the `collab_goal_start` tool started asks before each completion review request | Usage charges may apply |
| precedent | The question, project-relative paths, line ranges and excerpts from live buffers, including unsaved edits | Your configured provider, by default the session's | When you choose `Send once` after reviewing the request | Usage charges may apply |
| brief | Child task and all candidate excerpts with citations, including paths and command output | Your configured provider, by default the session's | In model mode when you choose `Send once` | Usage charges may apply |
| buff | Ordinary web requests from your browser; page text goes to your provider as tool results | Sites the agent opens; Google services, from the browser itself (measured with Chromium); your session's provider | Browser tool calls | Usage charges may apply; page text counts as input tokens on your provider's requests |
| everything | The requests its adapter's commands make; for GitHub issues, the repository name and the titles and states you change, under your `gh` login. The buffer text, including edits you have not written, goes to your provider when the agent opens or edits the list | The service the adapter uses, GitHub for the included one; your session's provider | When you or the agent open or reload a list, and when you approve a write with `Y`; tool calls | Usage charges may apply; rows count as input tokens on your provider's requests |
| management | Repository names and installed commit hashes, including the suite and eligible Straps dependencies on Nixvim (`:help straps-suite-management`) | GitHub | When you run `:StrapsUpdates` or enable automatic checks | None |

The classifier sends each assessed call to its judges before you approve or reject the call. Tool inputs can include a Brief task and block numbers, a Precedent question, search terms and file paths, or an Exoskeleton claim. Brief, Precedent and Exoskeleton then ask for separate approval before sending a model request. Declining the model request cannot recall the classifier's disclosures. Your session's provider receives tool results, which can include citations and command output.

The classifier saves each prompt with your answer, objections that went back to the agent or that you had allowed, and denials because a judge gave no answer, in `stdpath('state')/straps-classifier/prompts.jsonl` and, for older lines, `prompts.jsonl.1`. A provider's error text in this file can quote part of a request. Set `extensions.classifier.prompt_log = false` to turn the file off. The recipes and related extensions keep history in SQLite under Neovim's state directory, and related keeps its semantic index there too. At the first agent run in a project, related starts a background process that reads the project's files and builds this index on your CPU. Set `extensions.related.semantic.preload = false` to index only after a search or `:StrapsRelatedIndex`. The suite's Nix package downloads the semantic search model and tokenizer from huggingface.co once, at build time; with lazy.nvim or vim.pack you download them yourself (`:help straps-related-semantic-setup`).

## Requirements

To start the suite:

- Neovim 0.12 for the default configuration. On Neovim 0.11, set `render`, `eyecandy`, `org` and `exoskeleton` to `false` in `extensions` and do not use vim.pack; the suite is untested in this configuration.
- Nix, or for lazy.nvim and vim.pack: a C compiler, curl, ripgrep, gzip and the SQLite 3.24 or later shared library.
- For the Claude Code provider, the Nixvim module supplies `python3` and `claude` on Neovim’s `PATH`. With lazy.nvim or vim.pack, install both commands yourself.
- A provider for Straps: an Anthropic or OpenAI API key, a ChatGPT subscription, or a llama.cpp `llama-server` (`:StrapsLogin`; `:help straps-providers`).
- A TypeSafe API key in `TYPESAFE_API_KEY`, and an Anthropic or OpenAI login (an API key or a ChatGPT subscription) for the classifier's second judge.

For one extension each (to skip an extension, set its key to `false` in `extensions`):

- Neovim built with LuaJIT, for `buff`, `recipes` and `related`. On such a build, `:lua print(jit ~= nil)` prints `true`.
- Chromium or Chrome with its sandbox enabled, for `buff`. The suite does not install one.
- A Kagi API key (`:StrapsKagiLogin`), for `kagi`.
- The [Android app](https://github.com/ducharmemp/straps-messaging-android), [a relay](https://github.com/ducharmemp/straps-messaging#get-started) and the `straps-message-client` helper, for `messenger`. The suite installs neither the app nor the relay; Nix provides the helper.
- The semantic search helper, model and tokenizer, for `related`. Nix provides them. For lazy.nvim and vim.pack, follow [straps-related's semantic search setup](https://github.com/ducharmemp/straps-related#optional-semantic-search).
- `notify-send` from libnotify, for desktop notifications of `org` on Linux; optional. Nix provides it.
- The GitHub CLI, `gh`, with a login, for GitHub issues in `everything`. The suite does not install it.
- Git, for `management` update checks of plugins installed as Git checkouts.

`:help straps-suite-requirements` lists each item with the extension that needs it, what the classifier does without the second judge's login, and how to turn the second judge off.

## Install

Pick one method, remove any separate Straps, extension and buff.nvim setup, then restart Neovim and run `:checkhealth straps_suite`. With another plugin manager, call the suite's two setup functions at the points `:help straps-suite-lifecycle` names.

### lazy.nvim

The suite's `lazy.lua` file declares its dependencies and setup order. Leave `init` and `config` unset in the spec. After lazy.nvim installs the plugins, [build the parser](#build-the-parser-lazynvim-and-vimpack).

```lua
return {
  'ducharmemp/straps-suite',
  opts = { keymaps = '<leader>t' },
}
```

### vim.pack (requires Neovim 0.12)

Add both calls to `init.lua`, before plugin scripts run:

```lua
vim.pack.add({ 'https://github.com/ducharmemp/straps-suite' })
require('straps_suite.pack').setup({ keymaps = '<leader>t' })
```

Confirm the installations when Neovim prompts, then [build the parser](#build-the-parser-lazynvim-and-vimpack).

### Nixvim

Flake input:

```nix
{
  inputs.straps-suite.url = "github:ducharmemp/straps-suite";
}
```

Nixvim configuration:

```nix
{
  imports = [ inputs.straps-suite.nixvimModules.default ];
  plugins.straps-suite = {
    enable = true;
    settings = {
      keymaps = "<leader>t";
    };
  };
}
```

The module installs Straps, all nineteen extensions, buff.nvim and the runtime tools. Install Chromium or Chrome through your system configuration.

### Build the parser (lazy.nvim and vim.pack)

1. Print the Straps plugin directory with `:echo stdpath('data') .. '/lazy/straps'` (lazy.nvim) or `:echo globpath(&packpath, 'pack/*/*/straps')` (vim.pack).
2. Run these commands in that directory:
   ```sh
   mkdir -p parser
   cc -shared -fPIC -O2 -I tree-sitter-straps/src tree-sitter-straps/src/parser.c -o parser/straps.so
   ```
3. Restart Neovim and run `:checkhealth straps`, which reports the parser as available. For JSON highlighting in tool blocks, also install a `json` parser (`:help straps-parser`).
4. Repeat steps 2 and 3 after each Straps update, because the grammar can change.

## Quick start

1. Start Neovim without a file name. On the home screen, choose "Sign in" and a provider the first time to give the agent a model, then choose "Start a new chat". A session opens with the cursor in the composer, the draft area at the end of the buffer.
2. Type a request, then click `Send` in the statusline or press Ctrl-S. The agent's replies appear under `Cinch`, the name Straps gives the agent.
3. Press F2 for the menu. `:StrapsTour` teaches the basics in a practice buffer that sends nothing.

From the keyboard, `<leader>tn` opens a session and `<leader>tr` resumes the latest one; `<leader>` is backslash unless your configuration sets `mapleader`. In Normal mode, `<CR>` sends. `:help straps-suite-keymaps` lists all 18 mappings, and `:help straps-quickstart` covers the session buffer.

## Configuration

The options table has five keys:

| Key | Default | Effect |
| --- | --- | --- |
| `core` | see `:help straps-suite-core` | Passed to `require('straps').setup()` |
| `extensions` | all enabled | Each key below takes `false` or a settings table for that extension |
| `browser` | `{}` | Passed to `require('buff').setup()` |
| `keymaps` | `'<leader>t'` | Mapping prefix; `false` installs no mappings |
| `attention` | `true` | Counts running and finished sessions for your statusline |

The suite turns on the classifier's auto mode, in which the classifier judges each call against your own messages in the session and asks you when it objects. Auto mode requires two settings: `acknowledge_risk`, which accepts that the classifier cannot prove a call's effects, and `disclosure_approved`, which approves the data the classifier sends. A standalone classifier install leaves auto mode off, and the classifier's documentation makes no recommendation to turn it on.

To turn auto mode off:

- Set `extensions = { classifier = { best_effort = false } }` for strict mode, which rates calls with TypeSafe against fixed hazard questions and blocks dangerous ones.
- Set `extensions = { classifier = false }` to remove the classifier.

`:help straps-suite-config` covers every option and the settings the suite changes for each extension.

### Extension models

The suite sets model IDs in `lua/straps_suite/config.lua`. Override one provider without changing the others. For example, set `extensions.renamer.openai_model = 'session'` to use the session model for OpenAI API titles. Codex uses `extensions.renamer.codex_model`.

See `:help straps-suite-models` for each default. Upgrade the suite and its plugins together. Older plugins can send `session` as a literal model ID or reject the classifier's `models` option.

## Included extensions

| Key | Extension | What it does |
| --- | --- | --- |
| `divergent` | [straps-divergent](https://github.com/ducharmemp/straps-divergent) | Fork a session into a new one that keeps the full transcript, from `:StrapsFork` or the agent's `fork` tool. |
| `org` | [straps-org](https://github.com/ducharmemp/straps-org) | Edit Org files and shared notebooks, for you and the agent. Remove orgmode.nvim before you use it. |
| `exoskeleton` | [straps-exoskeleton](https://github.com/ducharmemp/straps-exoskeleton) | Work on a goal in a shared notebook, with evidence and review. It requires `org`. |
| `chartifier` | [straps-chartifier](https://github.com/ducharmemp/straps-chartifier) | The agent draws numeric results as text charts in a split beside the transcript. |
| `diagrams` | [straps-diagrams](https://github.com/ducharmemp/straps-diagrams) | The agent draws flow and sequence diagrams as text; press `gf` on a node to open the file it references. |
| `tables` | [straps-tables](https://github.com/ducharmemp/straps-tables) | The agent shows results as sortable, filterable tables and foldable trees; `gf` opens referenced files. |
| `buff` | [straps-buff](https://github.com/ducharmemp/straps-buff) | The agent opens and operates web pages in a Chromium or Chrome browser through buff.nvim. |
| `kagi` | [straps-kagi](https://github.com/ducharmemp/straps-kagi) | The agent searches the web and reads pages through your Kagi account. |
| `renamer` | [straps-renamer](https://github.com/ducharmemp/straps-renamer) | A model titles your sessions, so the resume picker and agent dashboard show what each one is about. |
| `messenger` | [straps-messaging](https://github.com/ducharmemp/straps-messaging) | Read conversations, answer questions and approve or deny permission requests on your paired phone (`session_sync`). Send input to open sessions (`inbound_sessions`). The suite turns both options on. |
| `management` | [straps-management](https://github.com/ducharmemp/straps-management) | Checks GitHub for newer commits of Straps and the extensions it knows about, and tells you which to update. |
| `render` | [straps-render.nvim](https://github.com/ducharmemp/straps-render.nvim) | Shows headings, bold text, tables and code blocks as formatted Markdown in transcripts, without changing the text you edit. |
| `eyecandy` | [straps-eyecandy](https://github.com/ducharmemp/straps-eyecandy) | Adds a home screen, menus, statusline buttons and mouse support, so you need less Vim knowledge to use Straps. |
| `everything` | [straps-everything](https://github.com/ducharmemp/straps-everything) | Opens a remote list, such as GitHub issues, as a text buffer that you or the agent edit. `:w` shows the commands, and they run after you press `Y`. The agent can write adapters for other services. |
| `precedent` | [straps-precedent](https://github.com/ducharmemp/straps-precedent) | Ask the agent to compare implementations and tests for project conventions and exceptions. Check the cited lines before applying a finding. |
| `brief` | [straps-brief](https://github.com/ducharmemp/straps-brief) | Preview a child task with cited transcript excerpts. Select evidence in input order or ask a model to rank it. |
| `recipes` | [straps-recipes](https://github.com/ducharmemp/straps-recipes) | Adds a note asking the agent to propose a project tool or skill when it uses the same sequence of three different search or read tools across runs. |
| `related` | [straps-related](https://github.com/ducharmemp/straps-related) | Lists, under each file the agent reads, the files it read or saved together with that file in earlier turns; optional semantic search finds project files by description. |
| `classifier` | [straps-classifier](https://github.com/ducharmemp/straps-classifier) | Rates agent tool calls with TypeSafe before they run and blocks the ones it rates dangerous; an opt-in mode asks you instead and can add Anthropic or OpenAI as judges (straps-suite turns it on). |

## Upgrading

Read `:help straps-suite-upgrade` before you update; phone messaging requires updating the relay, the helper, the plugin and the phone apps together.

## Documentation

- `:help straps-suite` for installation, every option, privacy, troubleshooting and the Lua API.
- `:help straps` for Straps itself. Each extension has its own page, such as `:help straps-tables`.
- `:checkhealth straps_suite` to check the installation.

## Development

See [CONTRIBUTING.md](CONTRIBUTING.md) for the test commands.

## License

MIT. See [LICENSE](LICENSE).
