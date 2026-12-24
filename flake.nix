{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/ab099c96daef4e8da02084d45a13f89c5cd65d4b";
    nixvim.url = "github:nix-community/nixvim/7a670a66c735f4d27b61975625582d535ae85644";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/19aff53a2b00d717cd2e75e9700b573401f7eb6e"; flake = false; };
    straps-tables = { url = "github:ducharmemp/straps-tables/b96104293135ee0542d6814af69405068b5f8d2b"; flake = false; };
    straps-eyecandy = { url = "github:ducharmemp/straps-eyecandy/c2e7fafb4e3aa092f02224f568cd678c878be44c"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/d9b2367ae8575e32fb064a0e5d9bacfccc241799"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/03e720dc8f9addf882954c737b12d12e96f8c61f"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/42b9396003421b3ee0c73165af168db91ee4f4dc"; flake = false; };
    straps-everything = { url = "github:ducharmemp/straps-everything/5d46d977645b1312dafd52bda4a9bcb80a165fe2"; flake = false; };
    straps-precedent = { url = "github:ducharmemp/straps-precedent/b34faf925802157c67a305a1b6b6ba3de1703dca"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/844c4871d01c725976786cb0395755bfdfb047b3"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/085d4705aeb4c29522e416820ecf2ec99ae6868a"; flake = false; };
    straps-render = { url = "github:ducharmemp/straps-render.nvim/9cc70c902d59dc77f081224ce83e5af65fee2bdb"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/0352e1d204d67403c5a76f41432308376f910166"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/7524a11bad3c89c424b8e9387a38b4545580b734"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/e17097b49224eea76dcc88d1871d367f22c240eb"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/ec2fb31f4396fb3c148a86c835756071b51ee96f"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/716ff90484566163867af1cb0cb5a08c8f767ff7"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/e79f2f9a297aab479ff4c22ccc9c9746a36c0762"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/ea3bb3c48c815e984f97953b65321613b384e1ca"; flake = false; };
    buff = { url = "github:ducharmemp/buff.nvim/f1bdd8eb5930eade7de888ae3431eafd0ad126b7"; flake = false; };
  };

  outputs = inputs@{ self, nixpkgs, straps, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      names = [ "straps" "straps-buff" "straps-chartifier" "straps-classifier" "straps-diagrams" "straps-tables" "straps-divergent" "straps-exoskeleton" "straps-kagi" "straps-renamer" "straps-messaging" "straps-management" "straps-render" "straps-eyecandy" "straps-everything" "straps-precedent" "straps-recipes" "straps-related" "buff" ];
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
