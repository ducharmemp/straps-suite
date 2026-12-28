{
  description = "Coordinated setup for the Straps plugin suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/ab099c96daef4e8da02084d45a13f89c5cd65d4b";
    nixvim.url = "github:nix-community/nixvim/7a670a66c735f4d27b61975625582d535ae85644";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";
    lazy = { url = "github:folke/lazy.nvim/306a05526ada86a7b30af95c5cc81ffba93fef97"; flake = false; };
    straps = { url = "github:ducharmemp/straps/15d52bf13f30d279896effe8b5a1e589455e01c0"; flake = false; };
    straps-tables = { url = "github:ducharmemp/straps-tables/66a735dec976f7f8390a57e9e7fce4bc379bbce6"; flake = false; };
    straps-eyecandy = { url = "github:ducharmemp/straps-eyecandy/e5e37cee624ff036bc212aa385037368776720a5"; flake = false; };
    straps-buff = { url = "github:ducharmemp/straps-buff/7ec01598f83475f07266a1e07fc71b3899f324ed"; flake = false; };
    straps-chartifier = { url = "github:ducharmemp/straps-chartifier/d424a19c27285a57131e1bef43f8223fb0796cea"; flake = false; };
    straps-diagrams = { url = "github:ducharmemp/straps-diagrams/f486ad8fa974f6a243e82647556390ade95ffb8e"; flake = false; };
    straps-everything = { url = "github:ducharmemp/straps-everything/a606463daf0b5b4fe9d1e2cedb1584e300671f5f"; flake = false; };
    straps-precedent = { url = "github:ducharmemp/straps-precedent/ce4904ead83451f0d3bbe6c6e114fa4cfb9bb972"; flake = false; };
    straps-brief = { url = "github:ducharmemp/straps-brief/dbb929f7760a4d9f4f2a5a85d370d4453e0acb8c"; flake = false; };
    straps-recipes = { url = "github:ducharmemp/straps-recipes/91e52ae38369e0ee180897e479dee2df1a51156a"; flake = false; };
    straps-management = { url = "github:ducharmemp/straps-management/514b99483ecac87d524df12b4df85cd50a2d21c5"; flake = false; };
    straps-render = { url = "github:ducharmemp/straps-render.nvim/6cb7192abe3c6095721bf8cfa26c60977dde3f24"; flake = false; };
    straps-related = { url = "github:ducharmemp/straps-related/9b49dd3c6ead08dc5aa8dc74e543002981e16536"; flake = false; };
    straps-classifier = { url = "github:ducharmemp/straps-classifier/9865acf2dbe13207e90e4f01b606e49c689dcae1"; flake = false; };
    straps-divergent = { url = "github:ducharmemp/straps-divergent/57acfa8ad20ec968d87faf451b7eb1ddd484c25e"; flake = false; };
    straps-org = { url = "github:ducharmemp/straps-org/e88e20cb5c55d0f647d3c631a901d5f1a6cefc24"; flake = false; };
    straps-exoskeleton = { url = "github:ducharmemp/straps-exoskeleton/90c27a19d49a08caa199d2b431a85c6f8f7e11bb"; flake = false; };
    straps-kagi = { url = "github:ducharmemp/straps-kagi/1fd0db093a099d6bc19f0b5a0cd250ecb9703778"; flake = false; };
    straps-renamer = { url = "github:ducharmemp/straps-renamer/296ebdbf529af3c35ab2f919bd9965f36c5d597b"; flake = false; };
    straps-messaging = { url = "github:ducharmemp/straps-messaging/de89a5b4c80f9f3551f15acdaea49ec1e028f610"; flake = false; };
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
      runtimePackages = pkgs: [ pkgs.curl pkgs.ripgrep pkgs.gzip (mkMessageClient pkgs) ]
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
      checks = forAllSystems (pkgs: {
        unit = mkTest pkgs "unit" "tests/run.lua";
        integration = mkTest pkgs "integration" "tests/integration.lua";
        lazy = mkTest pkgs "lazy" "tests/lazy.lua";
        pack = mkTest pkgs "pack" "tests/lazy.lua";
        nixvim = import ./tests/nixvim.nix { inherit pkgs mkModule dependencyRevisions inputs; inherit (inputs) nixvim; module = suiteModule; package = mkSuite pkgs; inherit (self.packages.${pkgs.stdenv.hostPlatform.system}) straps-message-client trynix; };
      });
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [ pkgs.neovim pkgs.curl pkgs.ripgrep pkgs.gzip ];
          STRAPS_SUITE_SOURCES = sourceJSON pkgs;
        };
      });
    };
}
