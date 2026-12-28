{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/ab099c96daef4e8da02084d45a13f89c5cd65d4b";
    nixvim.url = "github:nix-community/nixvim/7a670a66c735f4d27b61975625582d535ae85644";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/976f95e682266befc24e300ae546b6de42044653"; flake = false; };
    straps-tables = { url = "github:ducharmemp/straps-tables/5a39cf2b79c14d9502f266a0bc6ed39fb22939c8"; flake = false; };
    straps-eyecandy = { url = "github:ducharmemp/straps-eyecandy/5e7a026c05e5863d98e4ac0af8b4721417cf0bb2"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/b15421b2d4386744703d1369e16f13df48dffa34"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/e284962d93d236a8fa3aa812faea34bd2cfcca4a"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/ed6a10a8b6f645dd7617f0e537e65fcc52f6f438"; flake = false; };
    straps-everything = { url = "github:ducharmemp/straps-everything/a6b7ab856fac3edccfadd7f6a51c6ad206c61a14"; flake = false; };
    straps-precedent = { url = "github:ducharmemp/straps-precedent/0836b065b9b088bf9cd09714fb1b1d10b37f8ad0"; flake = false; };
    straps-brief = { url = "github:ducharmemp/straps-brief/ce0648f9921c7a4bbf7d959a122ee07b18bc5553"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/91e52ae38369e0ee180897e479dee2df1a51156a"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/4f82d15064df348d0c4bd47f09cbd18660f2eefe"; flake = false; };
    straps-render = { url = "github:ducharmemp/straps-render.nvim/96a4f3ca3c8e22bd2988766e6722016e77c03c8b"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/42e4a9f80c73ae678a6c9d562226e140e96bdb8f"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/fa1cdc179d4681305bdf40116e6ec4b008cbd3cd"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/52dce99fbcd81304ce8f6a7053edb4f9beb87433"; flake = false; };
    straps-org = { url = "github:ducharmemp/straps-org/fd36964f2efb6faabe116f78beeb64658b541a36"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/3e62a2c7ec6ee2e81ead9c3bae2641825464a372"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/889cf1dd8bfa5181eae61a0b5d7f437a983d6c91"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/a88f79ccd8b1c438433044528b776eff3cf90ba5"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/1510abf4d89399c282fe0c8ffabd76c296e47589"; flake = false; };
    buff = { url = "github:ducharmemp/buff.nvim/f1bdd8eb5930eade7de888ae3431eafd0ad126b7"; flake = false; };
  };

  outputs = inputs@{ self, nixpkgs, straps, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      names = [ "straps" "straps-buff" "straps-chartifier" "straps-classifier" "straps-diagrams" "straps-tables" "straps-divergent" "straps-org" "straps-exoskeleton" "straps-kagi" "straps-renamer" "straps-messaging" "straps-management" "straps-render" "straps-eyecandy" "straps-everything" "straps-precedent" "straps-brief" "straps-recipes" "straps-related" "buff" ];
      mkMessageClient = pkgs: pkgs.rustPlatform.buildRustPackage rec {
        pname = "straps-message-client";
        src = inputs.straps-messaging + "/rust";
        version = (builtins.fromTOML (builtins.readFile (src + "/Cargo.toml"))).package.version;
        cargoLock.lockFile = src + "/Cargo.lock";
        nativeBuildInputs = [ pkgs.pkg-config ];
        buildInputs = [ pkgs.openssl ];
      };
      runtimePackages = pkgs: [ pkgs.curl pkgs.ripgrep pkgs.gzip (mkMessageClient pkgs) ];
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
      suiteModule = mkModule (self.rev or null);
      mkModule = revision: { config, lib, pkgs, ... }:
        let
          cfg = config.plugins.straps-suite;
          management = cfg.settings.extensions.management or { };
          supplyRevision = revision != null && cfg.package == mkSuite pkgs && builtins.isAttrs management && !(management ? revisions);
          settings = lib.generators.toLua { } (lib.recursiveUpdate cfg.settings (lib.optionalAttrs supplyRevision {
            extensions.management.revisions.straps-suite = revision;
          }));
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
      checks = forAllSystems (pkgs: {
        unit = mkTest pkgs "unit" "tests/run.lua";
        integration = mkTest pkgs "integration" "tests/integration.lua";
        lazy = mkTest pkgs "lazy" "tests/lazy.lua";
        pack = mkTest pkgs "pack" "tests/lazy.lua";
        nixvim = import ./tests/nixvim.nix { inherit pkgs mkModule; inherit (inputs) nixvim; module = suiteModule; package = mkSuite pkgs; inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) straps-message-client trynix; };
      });
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [ pkgs.neovim pkgs.curl pkgs.ripgrep pkgs.gzip ];
          STRAPS_SUITE_SOURCES = sourceJSON pkgs;
        };
      });
    };
}
