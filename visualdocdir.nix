# VisualDocDir in Neovim: Plugin laden und den Language Server aus dem
# Nix-Store starten. Strukturbefehle :VddSection, :VddUp, :VddDelete … und
# dieselben Operationen als Code-Aktionen (<Leader>ca).
{ vdd-lsp, plugin }:
{ lib, ... }:
{
  extraPlugins = [ plugin ];
  extraConfigLua = ''
    require('visualdocdir').setup({ cmd = { '${lib.getExe vdd-lsp}' } })
  '';
}
