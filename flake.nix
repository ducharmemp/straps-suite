{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/3ec636362e1816bc2f0888fa0fa2c69f1bc9e504";
    nixvim.url = "github:nix-community/nixvim/453dc9c5037e6d1bec81d2a51ddacd58a2f44e9c";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/f63c20a8d4681cbdce310fab79f96fae6c0690c6"; flake = false; };
    straps-tables = { url = "github:ducharmemp/straps-tables/7bf1ba8acc5d0f73b0445f1e5925eac2bfcdaddb"; flake = false; };
    straps-eyecandy = { url = "github:ducharmemp/straps-eyecandy/54bc8d719b454ed77e0bfb1d0a568dac18130ea1"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/ad9b72ce8c409821135614f8c5acc34cbe6d8cd0"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/dfd4201fdb88686749fe37ca7a3fd40801198ce0"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/4972fdb2238e6177926c6f279b18079bd771e656"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/bbe608bb007c03488c93c7c72de1890098381865"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/26202bfa59db7bad7ffabfad5c318956b78b6bf6"; flake = false; };
    straps-render = { url = "github:ducharmemp/straps-render.nvim/9b92af970038fb52dde7d091ed0fd9eb3eafd465"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/6231cff7f9c37642fd4b9fecb6db27ef37037890"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/24a21b10a56b73aa55d13c1ca346778cef1bfc1a"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/91493d468ad1e9562ffcc8f801e8f57d0bede51f"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/e7891de77c91105a035ceb0657421fcda94010ff"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/6c6531353fe0e2036417e25b38b2953407c90345"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/a5ad7262511847659d417a307b4ca1bb5ae47899"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/511567c86b7637f6fe4cca396d9ded95111a0e1d"; flake = false; };
    buff = { url = "github:ducharmemp/buff.nvim/f1bdd8eb5930eade7de888ae3431eafd0ad126b7"; flake = false; };
  };

  outputs = inputs@{ self, nixpkgs, straps, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      names = [ "straps" "straps-buff" "straps-chartifier" "straps-classifier" "straps-diagrams" "straps-tables" "straps-divergent" "straps-exoskeleton" "straps-kagi" "straps-renamer" "straps-messaging" "straps-management" "straps-render" "straps-eyecandy" "straps-recipes" "straps-related" "buff" ];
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
