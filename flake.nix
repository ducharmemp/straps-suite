{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/3ec636362e1816bc2f0888fa0fa2c69f1bc9e504";
    nixvim.url = "github:nix-community/nixvim/453dc9c5037e6d1bec81d2a51ddacd58a2f44e9c";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/3c6712948e4674466d20d1e6f5348386452bdf6c"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/fb25421fe7db89908acc4d60ea43ceba70ff437d"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/2eccda6a8ce62ad6f48d2d6b0cf8c416b39b0272"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/c8fc81deb7180fec74769224bf15178658ce9ca5"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/fd0315bbf2e1bca50bb012f6228e068b420b9830"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/26202bfa59db7bad7ffabfad5c318956b78b6bf6"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/275210e5ffedbe4fbdc62e67ecc3b1cd9032258e"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/02538683a4f74f589d9eefb9ee25f3e2bf5171bb"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/8618c4dc53f756b07f19533a1cfffdd4bcbd0a73"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/e7891de77c91105a035ceb0657421fcda94010ff"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/c077d4e19863fefc6957aa1fdaa14aa5d76b0c8c"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/ffbaab9d755b068afc7e4d9ab388d5f8523c5b8d"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/912d3f9162f447022a9a2f7ed9bf164595fbacfa"; flake = false; };
    buff = { url = "github:ducharmemp/buff.nvim/f1bdd8eb5930eade7de888ae3431eafd0ad126b7"; flake = false; };
  };

  outputs = inputs@{ self, nixpkgs, straps, ... }:
    let
      lib = nixpkgs.lib;
      systems = [ "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin" ];
      forAllSystems = f: lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      names = [ "straps" "straps-buff" "straps-chartifier" "straps-classifier" "straps-diagrams" "straps-divergent" "straps-exoskeleton" "straps-kagi" "straps-renamer" "straps-messaging" "straps-management" "straps-recipes" "straps-related" "buff" ];
      mkMessageClient = pkgs: pkgs.rustPlatform.buildRustPackage rec {
        pname = "straps-message-client";
        src = inputs.straps-messaging + "/rust";
        version = (builtins.fromTOML (builtins.readFile (src + "/Cargo.toml"))).package.version;
        cargoLock.lockFile = src + "/Cargo.lock";
        nativeBuildInputs = [ pkgs.pkg-config ];
        buildInputs = [ pkgs.openssl ];
      };
      runtimePackages = pkgs: [ pkgs.curl pkgs.ripgrep pkgs.gzip (mkMessageClient pkgs) ];
      mkRelated = pkgs: corePlugin: pkgs.vimUtils.buildVimPlugin {
        pname = "straps-related";
        version = inputs.straps-related.shortRev or "pinned";
        src = inputs.straps-related;
        dependencies = [ corePlugin ];
        postInstall = ''
          substituteInPlace "$out/lua/straps_related/store.lua" --replace-fail "or 'sqlite3'" \
            "or '${lib.getLib pkgs.sqlite}/lib/libsqlite3${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}'"
        '';
      };
      sourceJSON = pkgs: builtins.toJSON ((lib.genAttrs names (name: toString inputs.${name})) // {
        straps-related = toString (mkRelated pkgs core.packages.${pkgs.stdenv.hostPlatform.system}.default);
      });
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
          }) (lib.remove "straps-related" (lib.remove "straps" (lib.remove "buff" names)));
        in [ corePlugin buffPlugin (mkRelated pkgs corePlugin) ] ++ extensions;
      mkSuite = pkgs: pkgs.vimUtils.buildVimPlugin {
        pname = "straps-suite";
        version = "dev";
        src = self;
        dependencies = mkDependencies pkgs;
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
        nativeBuildInputs = [ pkgs.neovim pkgs.curl pkgs.ripgrep pkgs.gzip ];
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
