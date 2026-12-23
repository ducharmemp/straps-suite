{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/ab099c96daef4e8da02084d45a13f89c5cd65d4b";
    nixvim.url = "github:nix-community/nixvim/7a670a66c735f4d27b61975625582d535ae85644";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/0661ca84d55e30cc49cc1b3edf868ccc88cd671e"; flake = false; };
    straps-tables = { url = "github:ducharmemp/straps-tables/9b0526f16f8f6fd8e9ce9d2be3089a4dbadcff0e"; flake = false; };
    straps-eyecandy = { url = "github:ducharmemp/straps-eyecandy/c7a320d31b2c9a26af84601fe5a710e9d9b1b4de"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/1f3d9e70487436a59938701270492ff80f771e87"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/6d3546a9ce87593f94c151fd533e8f68c653e0bf"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/76f4ffbecfc25d266bfb200856a5d8cd2098fa59"; flake = false; };
    straps-everything = { url = "github:ducharmemp/straps-everything/565cda591d17712f48cbfc9a8d6d619213c409b1"; flake = false; };
    straps-precedent = { url = "github:ducharmemp/straps-precedent/d1f5a0d9b18aed7a3346797d5c8ebadd07f32e50"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/db0f8c28771c4f6a7116a0d9fc841c1f35377d98"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/b78436865f610e85e19bba037ef8bdd4a1a32122"; flake = false; };
    straps-render = { url = "github:ducharmemp/straps-render.nvim/a305789e4613dcf01f418106e8b40e9101bd4ff7"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/924ea8fc079d4a1f57bad7c8e9d046db16fa98b5"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/57c4f4d377badda083a6c463bcb002c62ef6b6cf"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/292f82dd0954eac641c264c9e25659a49d0216ff"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/198e68b797154582a79a35cc65d6caa1e0429f46"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/6b0e9750f3ff8e49afaacb56d5d9140c7e71af9b"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/45a7f33c4eee59abba1fbc4a322ab91c25e9beb2"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/5d97724969a4257b42ad9eb4984b406d955ca007"; flake = false; };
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
