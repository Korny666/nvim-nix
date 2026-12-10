# VisualDocDir in Neovim: Plugin laden und den Language Server aus dem
# Nix-Store starten. Strukturbefehle :VddSection, :VddUp, :VddDelete … und
# dieselben Operationen als Code-Aktionen (<Leader>ca).
{ vdd-lsp, plugin }:
{ lib, ... }:
{
  extraPlugins = [ plugin ];
  extraConfigLua = ''
    require('visualdocdir').setup({
      cmd = { '${lib.getExe vdd-lsp}' },
      -- dd:-Links in Kommentaren für alle Dateitypen, die vdd-lsp kennt
      -- (vdd_core::code_links::DEFAULT_EXTENSIONS); der Standard des Plugins
      -- lässt u. a. nix, sh, lua und tsx/jsx aus.
      code_filetypes = {
        'c', 'cpp', 'rust', 'python', 'java', 'kotlin', 'go', 'cs', 'swift', 'scala',
        'javascript', 'javascriptreact', 'typescript', 'typescriptreact',
        'nix', 'sh', 'bash', 'lua', 'ruby', 'sql', 'ps1', 'jq', 'xslt',
      },
    })
  '';
}
