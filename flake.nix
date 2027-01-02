{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/ab099c96daef4e8da02084d45a13f89c5cd65d4b";
    nixvim.url = "github:nix-community/nixvim/7a670a66c735f4d27b61975625582d535ae85644";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    llm-agents.url = "github:numtide/llm-agents.nix/9b1e1feb8395e17f4e0acedb60d4ace7e5db21ca";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/1c9a147381621205de00dbc14760b6099bac2de7"; flake = false; };
    straps-tables = { url = "github:ducharmemp/straps-tables/a6f6529c21cfed9b0b904a6f36d45e1cdd728428"; flake = false; };
    straps-eyecandy = { url = "github:ducharmemp/straps-eyecandy/f1cc9aaaf88a95237688186a62436d9467c48ea7"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/d0b53765cded3fb31f584983499784f4189d4fc5"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/8985796f6a09705e34441d53e98c55df12576e54"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/6ee7dcb0a31b8d8a8395479fcda2d22a1225baff"; flake = false; };
    straps-everything = { url = "github:ducharmemp/straps-everything/97c715deec121c66fd0dab4e68496019fe382e9d"; flake = false; };
    straps-precedent = { url = "github:ducharmemp/straps-precedent/1576d25f5ac7fef0d95f82a9b5d252dcbf088225"; flake = false; };
    straps-brief = { url = "github:ducharmemp/straps-brief/35e13a37f24b8fa81695c6d57717dc0e23face0e"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/b4f26e320cc9d722c1000f83fab0a39aa0e7a3cd"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/c0c59a6bed31cc0ccf624ecafbb7747ab0179912"; flake = false; };
    straps-render = { url = "github:ducharmemp/straps-render.nvim/2352bb52adde2980b8ad807ecca69ac8a1f87cd8"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/a5d25534ebc26e6cb507852c0fc97f10043ba41d"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/e2c3bd07afa833235e81b7308e28f9988dec5e8a"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/24e353988d51f4965bfb71e8c3b0d12559eceeb3"; flake = false; };
    straps-org = { url = "github:ducharmemp/straps-org/1511b7fa4bb6ff8e52fbf7b3377f94d9dbb53e21"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/c3879db48bc1bd25fb90890f51f8d667986b9e5c"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/0165214f05913ce8492dd2ea858ad00650e053ef"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/3c5e87d4c3ceb3d4ab4d167da7ad69f05d1376f2"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/c24778f602046840b40f46054945e1434ac6a66e"; flake = false; };
    buff = { url = "github:ducharmemp/buff.nvim/f1bdd8eb5930eade7de888ae3431eafd0ad126b7"; flake = false; };
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay/28cce910aab26a7b01f25205c1407b577f724acc";
  };

  outputs = inputs@{ self, nixpkgs, straps, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      nightlyPackages = system: inputs.neovim-nightly-overlay.inputs.nixpkgs.legacyPackages.${system}.extend (_: _: {
        neovim-unwrapped = inputs.neovim-nightly-overlay.packages.${system}.default;
      });
      names = [ "straps" "straps-buff" "straps-chartifier" "straps-classifier" "straps-diagrams" "straps-tables" "straps-divergent" "straps-org" "straps-exoskeleton" "straps-kagi" "straps-renamer" "straps-messaging" "straps-management" "straps-render" "straps-eyecandy" "straps-everything" "straps-precedent" "straps-brief" "straps-recipes" "straps-related" "buff" ];
      mkMessageClient = pkgs: pkgs.rustPlatform.buildRustPackage rec {
        pname = "straps-message-client";
        src = inputs.straps-messaging + "/rust";
        version = (builtins.fromTOML (builtins.readFile (src + "/Cargo.toml"))).package.version;
        cargoLock.lockFile = src + "/Cargo.lock";
        nativeBuildInputs = [ pkgs.pkg-config ];
        buildInputs = [ pkgs.openssl ];
        preCheck = "unset SSL_CERT_FILE";
      };
      claudePackages = pkgs: [ pkgs.python3 inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code ];
      runtimePackages = pkgs: [ pkgs.curl pkgs.ripgrep pkgs.gzip (mkMessageClient pkgs) ]
        ++ claudePackages pkgs
        ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.libnotify;
      sqlitePlugins = [ "straps-related" "straps-recipes" ];
      mkSqlitePlugin = pkgs: name: pkgs.vimUtils.buildVimPlugin {
        pname = name;
        version = inputs.${name}.shortRev or "pinned";
        src = inputs.${name};
        dependencies = [ core.packages.${pkgs.stdenv.hostPlatform.system}.default ];
        postInstall = ''
          substituteInPlace "$out/lua/${lib.replaceStrings [ "-" ] [ "_" ] name}/store.lua" --replace-fail "or 'sqlite3'" \
            "or '${lib.getLib pkgs.sqlite}/lib/libsqlite3${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}'"
        '';
      };
      sourceJSON = pkgs: builtins.toJSON (lib.genAttrs names (name:
        toString (if lib.elem name sqlitePlugins then mkSqlitePlugin pkgs name else inputs.${name})));
      core = (import "${straps}/flake.nix").outputs { self = straps // core; inherit nixpkgs; };
      mkDependencies = pkgs:
        let
          corePlugin = core.packages.${pkgs.stdenv.hostPlatform.system}.default;
          buffPlugin = pkgs.vimUtils.buildVimPlugin {
            pname = "buff-nvim";
            version = inputs.buff.shortRev or "pinned";
            src = inputs.buff;
          };
          extensions = map (name: pkgs.vimUtils.buildVimPlugin {
            pname = name;
            version = inputs.${name}.shortRev or "pinned";
            src = inputs.${name};
            dependencies = [ corePlugin buffPlugin ];
            nvimSkipModules = lib.optionals (name == "straps-org") [ "straps-org.search_process" "straps-org.pandoc_filter" ];
          }) (lib.subtractLists ([ "straps" "buff" ] ++ sqlitePlugins) names);
        in [ corePlugin buffPlugin ] ++ map (mkSqlitePlugin pkgs) sqlitePlugins ++ extensions;
      semantic = pkgs: let
        helper = pkgs.writeShellScript "straps-semantic" ''
          export PATH=${lib.makeBinPath [ pkgs.ripgrep ]}
          exec ${pkgs.python3.withPackages (p: [ p.onnxruntime p.tokenizers p.numpy ])}/bin/python -I ${inputs.straps-related}/semantic.py "$@"
        '';
        model = pkgs.fetchurl {
          url = "https://huggingface.co/lprevelige/coderankembed-onnx-q8/resolve/7c302e61252ffabafa18da5f21e092b989835c34/onnx/model.onnx";
          hash = "sha256-gAYX2veRU+xSXL5wKeqeUjeSNpWqJ7aOYf97uZenkEw=";
        };
        tokenizer = pkgs.fetchurl {
          url = "https://huggingface.co/nomic-ai/CodeRankEmbed/resolve/3c4b60807d71f79b43f3c4363786d9493691f8b1/tokenizer.json";
          hash = "sha256-kfHe+bk5H9q+AozT8/zE79NOXR8Iw78t5RPrtZEaGFQ=";
        };
      in pkgs.linkFarm "straps-semantic" {
        straps-semantic = helper;
        "model.onnx" = model;
        "tokenizer.json" = tokenizer;
      };
      mkSuite = pkgs: pkgs.vimUtils.buildVimPlugin {
        pname = "straps-suite";
        version = "dev";
        src = self;
        dependencies = mkDependencies pkgs;
        postInstall = ''
          substituteInPlace "$out/lua/straps_suite/config.lua" --replace-fail "vim.fn.stdpath('data') .. '/straps-related'" "'${semantic pkgs}'"
        '';
        meta.license = lib.licenses.mit;
      };
      lock = builtins.fromJSON (builtins.readFile ./flake.lock);
      dependencyRevisions = sources: lib.filterAttrs (name: rev:
        let
          node = lock.nodes.${lock.root}.inputs.${name} or null;
          pin = if builtins.isString node then lock.nodes.${node}.locked or { } else { };
          repo = if name == "straps-render" then "straps-render.nvim" else name;
        in builtins.isString rev && builtins.match "[0-9a-f]{40}" rev != null && (pin.rev or null) == rev
          && (pin.type or null) == "github" && (pin.owner or null) == "ducharmemp" && (pin.repo or null) == repo
      ) (lib.genAttrs (lib.remove "buff" names) (name: sources.${name}.rev or null));
      suiteModule = mkModule (self.rev or null);
      mkModule = revision: { config, lib, pkgs, ... }:
        let
          cfg = config.plugins.straps-suite;
          management = cfg.settings.extensions.management or { };
          supplyRevision = revision != null && cfg.package == mkSuite pkgs && builtins.isAttrs management && !(management ? revisions);
          settings = if !supplyRevision then lib.generators.toLua { } cfg.settings else ''
            (function(settings)
              local revisions = settings.extensions.management.revisions
              local validate = require('straps_management.discovery').validate
              for name, rev in pairs(${lib.generators.toLua { } (dependencyRevisions inputs)}) do
                if pcall(validate, { [name] = rev }) then revisions[name] = rev end
              end
              return settings
            end)(${lib.generators.toLua { } (lib.recursiveUpdate cfg.settings {
              extensions.management.revisions.straps-suite = revision;
            })})
          '';
        in {
          options.plugins.straps-suite = {
            enable = lib.mkEnableOption "the coordinated Straps plugin suite";
            package = lib.mkOption {
              type = lib.types.package;
              default = mkSuite pkgs;
              description = "The suite plugin package, including its plugin dependencies.";
            };
            settings = lib.mkOption {
              type = lib.types.attrsOf lib.types.anything;
              default = { };
              description = "Options passed to straps_suite.prepare and straps_suite.setup. Chromium remains user-managed.";
            };
          };
          config = lib.mkIf cfg.enable {
            extraPlugins = [ cfg.package ];
            extraPackages = runtimePackages pkgs;
            extraConfigLuaPre = lib.mkBefore ''
              require("straps_suite").prepare(${settings})
            '';
            extraConfigLua = lib.mkAfter ''
              require("straps_suite").setup(${settings})
            '';
          };
        };
      mkTest = pkgs: name: script: pkgs.runCommand "straps-suite-${name}" {
        nativeBuildInputs = [ pkgs.neovim pkgs.curl pkgs.ripgrep pkgs.gzip pkgs.git ];
        STRAPS_SUITE_MANAGER = name;
        STRAPS_SUITE_SOURCES = sourceJSON pkgs;
        STRAPS_SUITE_LAZY = inputs.lazy;
      } ''
        export HOME="$TMPDIR/home"
        export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share"
        export XDG_STATE_HOME="$HOME/.local/state" XDG_CACHE_HOME="$HOME/.cache"
        mkdir -p "$HOME"
        cd ${self}
        nvim --headless -u NONE -l ${script}
        touch "$out"
      '';
      mkTrynix = pkgs: pkgs.wrapNeovimUnstable pkgs.neovim-unwrapped {
        plugins = [ (mkSuite pkgs) ];
        waylandSupport = false;
        luaRcContent = ''require("straps_suite").prepare({}) require("straps_suite").setup({})'';
        wrapperArgs = [ "--prefix" "PATH" ":" (lib.makeBinPath (runtimePackages pkgs)) ];
      };
    in {
      packages = forAllSystems (pkgs: rec {
        straps-suite = mkSuite pkgs;
        straps-message-client = mkMessageClient pkgs;
        trynix = mkTrynix pkgs;
        default = straps-suite;
      });
      nixvimModules = { default = suiteModule; straps-suite = suiteModule; };
      checks = lib.genAttrs systems (system: let pkgs = nixpkgs.legacyPackages.${system}; in {
        unit = mkTest pkgs "unit" "tests/run.lua";
        integration = mkTest pkgs "integration" "tests/integration.lua";
        lazy = mkTest pkgs "lazy" "tests/lazy.lua";
        pack = mkTest pkgs "pack" "tests/lazy.lua";
        nixvim = import ./tests/nixvim.nix { inherit pkgs mkModule dependencyRevisions inputs; inherit (inputs) nixvim; module = suiteModule; package = mkSuite pkgs; inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) straps-message-client trynix; };
      } // lib.optionalAttrs (inputs.neovim-nightly-overlay.packages ? ${system}) {
        unit-nightly = mkTest (nightlyPackages system) "unit" "tests/run.lua";
        integration-nightly = mkTest (nightlyPackages system) "integration" "tests/integration.lua";
      });
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [ pkgs.neovim pkgs.curl pkgs.ripgrep pkgs.gzip ] ++ claudePackages pkgs;
          STRAPS_SUITE_SOURCES = sourceJSON pkgs;
        };
      });
    };
}
