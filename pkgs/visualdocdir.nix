# VisualDocDir für Neovim: Language Server (vdd-lsp) und Lua-Plugin, gebaut aus
# dem Quellbaum von VisualDocDir (Flake-Input `visualdocdir`, flake = false).
# Zur Laufzeit braucht beides kein Netz.
{
  lib,
  rustPlatform,
  vimUtils,
  runCommand,
  git,
  src,
}:
let
  version = (builtins.fromTOML (builtins.readFile "${src}/Cargo.toml")).workspace.package.version;

  vdd-lsp = rustPlatform.buildRustPackage {
    pname = "vdd-lsp";
    inherit version src;
    # Lock-Datei des ganzen Workspaces (auch vdd-app); gebaut wird nur der Server.
    cargoLock.lockFile = "${src}/Cargo.lock";
    cargoBuildFlags = [
      "-p"
      "vdd-lsp"
    ];
    cargoTestFlags = [
      "-p"
      "vdd-lsp"
    ];
    nativeCheckInputs = [ git ];
    # Vergleicht mit HEAD des VisualDocDir-Repos; der Nix-Quellbaum hat kein .git.
    checkFlags = [ "--skip=edit_export_and_diff_requests" ];
    meta = {
      description = "Language Server für DocDir-WorkingDirs (VisualDocDir)";
      license = lib.licenses.gpl3Plus;
      mainProgram = "vdd-lsp";
      platforms = lib.platforms.linux;
    };
  };

  # Das Plugin ist eine einzelne Datei; Neovim findet es als lua/visualdocdir.lua.
  plugin = vimUtils.buildVimPlugin {
    pname = "visualdocdir-nvim";
    inherit version;
    src = runCommand "visualdocdir-nvim-src" { } ''
      mkdir -p $out/lua
      cp ${src}/editors/vim/nvim/visualdocdir.lua $out/lua/visualdocdir.lua
    '';
    meta.license = lib.licenses.gpl3Plus;
  };
in
{
  inherit vdd-lsp plugin;
}
