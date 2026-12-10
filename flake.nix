{
  description = "Standalone neovim";

  inputs = {
    nixvim = {
      url = "github:nix-community/nixvim/nixos-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs.url = "github:nixos/nixpkgs?ref=nixos-26.11";
    # VisualDocDir (privat): Git braucht Zugangsdaten für github.com,
    # z. B. `gh auth setup-git` oder ein Credential Helper.
    # Flake in tools/nix; davon wird nur der Quellbaum genutzt (vdd-lsp und
    # Neovim-Plugin baut pkgs/visualdocdir.nix), nixpkgs ist unseres.
    visualdocdir = {
      url = "git+https://github.com/Korny666/VisualDocDir?ref=claude/vim_improvements&dir=tools/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      nixvim,
      visualdocdir,
    }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
      vimconfig = import ./nix-nvim-config.nix;
      pkgsFor = system: import nixpkgs { inherit system; };
      # Repository-Wurzel (der Input selbst zeigt auf tools/nix)
      vddFor = system: (pkgsFor system).callPackage ./pkgs/visualdocdir.nix {
        src = visualdocdir.sourceInfo.outPath;
      };
    in
    {
      nixosModules.default = { pkgs, lib, ... }:
        let
          sys = pkgs.stdenv.hostPlatform.system;
        in {
          environment.systemPackages = [
            (self.packages.${sys}.default or (throw "nvim-nix: unsupported system ${sys}"))
          ];
        };

      packages = forAllSystems (system:
        let
          pkgs = pkgsFor system;
          vdd = vddFor system;
        in {
          nix-nvim = nixvim.legacyPackages.${system}.makeNixvimWithModule {
            inherit pkgs;
            module = {
              imports = [
                vimconfig
                # nixd liest daraus nixvim-Optionen, wenn das Projekt kein nixvim hat
                { _module.args.nvimFlakePath = "${self}"; }
                (import ./visualdocdir.nix { inherit (vdd) vdd-lsp plugin; })
              ];
            };
          };
          nix-nvim-offline = pkgs.writeShellApplication {
            name = "nvim";
            runtimeInputs = [
              pkgs.bubblewrap
              self.packages.${system}.nix-nvim
              pkgs.bash
            ];
            text = ''
              bwrap --dev-bind / / --unshare-net ${nixpkgs.lib.getExe self.packages.${system}.nix-nvim} "$@"
            '';
          };
          default = self.packages.${system}.nix-nvim;
          fonts = pkgs.nerd-fonts.inconsolata-go;
          vdd-lsp = vdd.vdd-lsp;
          visualdocdir-nvim = vdd.plugin;
        }
      );

      # Headless-Test: Plugin, Server aus dem Store, Strukturbefehle, kein
      # Umformatieren von Fragmenten. Läuft in der Nix-Sandbox ohne Netz.
      checks = forAllSystems (system: {
        visualdocdir = (pkgsFor system).callPackage ./tests/visualdocdir.nix {
          nvim = self.packages.${system}.nix-nvim;
        };
      });
    };
}
