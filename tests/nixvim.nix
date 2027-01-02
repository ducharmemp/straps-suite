{ pkgs, module, mkModule, package, nixvim, straps-message-client, trynix, dependencyRevisions, inputs, invert ? 0 }:
let
  inherit (pkgs) lib;
  claudeCode = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;
  evaluate = evaluateWith module;
  evaluateWith = selected: extra: (lib.evalModules {
    specialArgs = { inherit pkgs; };
    modules = [
      ({ lib, ... }: {
        options = {
          extraPlugins = lib.mkOption { type = lib.types.listOf lib.types.package; default = [ ]; };
          extraPackages = lib.mkOption { type = lib.types.listOf lib.types.package; default = [ ]; };
          extraConfigLuaPre = lib.mkOption { type = lib.types.lines; default = ""; };
          extraConfigLua = lib.mkOption { type = lib.types.lines; default = ""; };
        };
      })
      selected
      extra
    ];
  }).config;
  enabled = evaluate { plugins.straps-suite.enable = true; };
  disabled = evaluate { };
  custom = pkgs.vimUtils.buildVimPlugin { pname = "straps-suite-override"; version = "test"; src = package.src; };
  overridden = evaluate {
    plugins.straps-suite = { enable = true; package = custom; settings.core.model = "test-model"; };
    extraConfigLuaPre = "suite_pre_marker = true";
    extraConfigLua = "suite_setup_marker = true";
  };
  revision = "0123456789abcdef0123456789abcdef01234567";
  configured = rev: settings: evaluateWith (mkModule rev) { plugins.straps-suite = { enable = true; inherit settings; }; };
  pinned = configured revision { };
  withManagement = management: (configured revision { extensions = { inherit management; }; }).extraConfigLua;
  explicit = withManagement { revisions.straps = "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"; };
  customInstall = evaluateWith (mkModule revision) { plugins.straps-suite = { enable = true; package = custom; }; };
  candidates = dependencyRevisions inputs;
  expectedPins = lib.genAttrs [
    "straps" "straps-brief" "straps-buff" "straps-chartifier" "straps-classifier" "straps-diagrams" "straps-divergent"
    "straps-everything" "straps-exoskeleton" "straps-eyecandy" "straps-kagi" "straps-messaging" "straps-org" "straps-precedent"
    "straps-recipes" "straps-related" "straps-renamer" "straps-render" "straps-tables"
  ] (name: inputs.${name}.rev) // lib.optionalAttrs (inputs.straps-management ? rev) {
    straps-management = inputs.straps-management.rev;
  };
  altered = dependencyRevisions (inputs // { straps.rev = revision; straps-brief = { }; });
  supplied = text: lib.hasInfix revision text && lib.hasInfix (lib.generators.toLua { } candidates) text;
  managementChecks = [
    (builtins.length package.dependencies == 21)
    (!(lib.hasInfix revision customInstall.extraConfigLua))
    (supplied pinned.extraConfigLuaPre)
    (supplied pinned.extraConfigLua)
    (!(candidates ? buff))
    (candidates == expectedPins)
    (!(altered ? straps))
    (!(altered ? straps-brief))
    (altered.straps-render == inputs.straps-render.rev)
    (!(lib.hasInfix "revisions" (configured null { }).extraConfigLua))
    (!(lib.hasInfix revision (withManagement false)))
    (!(lib.hasInfix revision (withManagement { revisions = { }; })))
    (!(lib.hasInfix revision explicit))
    (lib.hasInfix "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" explicit)
  ];
  passes = values: builtins.all (value: value) values;
  inversions = lib.imap1 (i: _: !(passes (lib.imap1 (j: value: if i == j then !value else value) managementChecks))) managementChecks;
  checks = [
    (enabled.extraPlugins == [ package ])
    (enabled.extraPackages == [ pkgs.curl pkgs.ripgrep pkgs.gzip straps-message-client pkgs.python3 claudeCode ]
      ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.libnotify)
    (disabled.extraPlugins == [ ] && disabled.extraPackages == [ ])
    (disabled.extraConfigLuaPre == "" && disabled.extraConfigLua == "")
    (lib.hasInfix ''require("straps_suite").prepare'' enabled.extraConfigLuaPre)
    (lib.hasInfix ''require("straps_suite").setup'' enabled.extraConfigLua)
    (!(lib.hasInfix ".setup" enabled.extraConfigLuaPre) && !(lib.hasInfix ".prepare" enabled.extraConfigLua))
    (lib.hasInfix "test-model" overridden.extraConfigLuaPre && lib.hasInfix "test-model" overridden.extraConfigLua)
    (lib.hasPrefix ''require("straps_suite").prepare'' overridden.extraConfigLuaPre)
    (lib.hasSuffix "suite_pre_marker = true" overridden.extraConfigLuaPre)
    (lib.hasPrefix "suite_setup_marker = true" overridden.extraConfigLua)
    (lib.hasSuffix "})\n" overridden.extraConfigLua)
    (overridden.extraPlugins == [ custom ])
    (passes managementChecks && passes inversions)
    (!(enabled.plugins ? straps) && !(enabled.plugins ? buff))
  ];
  checkRevisions = mode: lib.optionalString (mode == "defaults") ''
    do
      local expected = ${lib.generators.toLua { } (expectedPins // { straps-suite = revision; })}
      if not pcall(require('straps_management.discovery').validate, { ['straps-brief'] = expected['straps-brief'] }) then
        expected['straps-brief'] = nil
      end
      local actual = require('straps_suite').status().configuration.extensions.management.revisions
      local function check(revisions)
        assert(vim.deep_equal(expected, revisions), 'unexpected suite revisions: ' .. vim.inspect(revisions))
      end
      check(actual)
      for name in pairs(expected) do
        local missing = vim.deepcopy(actual)
        missing[name] = nil
        assert(not pcall(check, missing), 'missed absent revision for ' .. name)
      end
    end
  '';
  makeStartup = mode: nixvim.legacyPackages.${pkgs.stdenv.hostPlatform.system}.makeNixvim {
    imports = [ (if mode == "defaults" then mkModule revision else module) ];
    nixpkgs.pkgs = pkgs;
    plugins.straps-suite = {
      enable = true;
      settings = lib.optionalAttrs (mode == "disabled") {
        extensions = { chartifier = false; diagrams = false; tables = false; renamer = false; recipes = false; related = false;
          management = false; everything = false; precedent = false; brief = false; render = false; };
      } // lib.optionalAttrs (mode == "eyecandy") { extensions.eyecandy = { }; };
    };
    extraConfigLuaPre = lib.mkAfter (''
      vim.g.suite_prepared_before_dependencies = require('straps_suite').status().prepared
        and not vim.g.loaded_straps and vim.fn.exists(':BuffStart') == 0
    '' + checkRevisions mode);
    extraConfigLuaPost = ''
      vim.g.suite_configured_before_dependencies = require('straps_suite').status().configured
        and not vim.g.loaded_straps and vim.fn.exists(':BuffStart') == 0
    '' + (checkRevisions mode) + builtins.readFile ./lazy.lua;
  };
  startups = map (mode: { inherit mode; package = makeStartup mode; }) [ "defaults" "disabled" "eyecandy" ];
in
assert lib.assertMsg (builtins.all (value: value) (lib.imap1 (index: value: if index == invert then !value else value) checks))
  ("straps-suite module evaluation predicates: " + builtins.toJSON checks + "; inversion=" + toString invert);
pkgs.runCommand "straps-suite-nixvim" { nativeBuildInputs = [ pkgs.neovim pkgs.curl pkgs.ripgrep pkgs.gzip ]; } ''
  export HOME="$TMPDIR/home"
  export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
  export XDG_STATE_HOME="$HOME/.local/state" XDG_CACHE_HOME="$HOME/.cache"
  mkdir -p "$HOME"
  ! command -v straps-message-client || exit 1
  for editor in ${trynix} ${(builtins.head startups).package}; do
    "$editor/bin/nvim" --headless -l ${pkgs.writeText "check-programs.lua" ''
      local python = vim.fn.exepath('python3')
      assert(python == '${pkgs.python3}/bin/python3', 'unexpected python3: ' .. python)
      local claude = vim.fn.exepath('claude')
      assert(claude == '${claudeCode}/bin/claude', 'unexpected claude: ' .. claude)
      local path = vim.fn.exepath('straps-message-client')
      assert(path == '${straps-message-client}/bin/straps-message-client', 'unexpected straps-message-client: ' .. path)
      local notifier = '${lib.optionalString pkgs.stdenv.hostPlatform.isLinux "${pkgs.libnotify}/bin/notify-send"}'
      local found = vim.fn.exepath('notify-send')
      assert(notifier == "" or found == notifier, 'unexpected notify-send: ' .. found)
    ''}
  done
  ${lib.concatMapStringsSep "\n" (startup: ''
    STRAPS_SUITE_STARTUP_NVIM=${startup.package}/bin/nvim STRAPS_SUITE_STARTUP_MODE=${startup.mode} \
      nvim --headless -u NONE -l ${./lazy.lua}
  '') startups}
  touch "$out"
''
