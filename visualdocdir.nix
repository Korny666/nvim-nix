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
      -- lässt u. a. nix, sh, lua und tsx/jsx aus. Dazu Vue (// und <!-- -->).
      code_filetypes = {
        'c', 'cpp', 'rust', 'python', 'java', 'kotlin', 'go', 'cs', 'swift', 'scala',
        'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'vue',
        'nix', 'sh', 'bash', 'lua', 'ruby', 'sql', 'ps1', 'jq', 'xslt',
      },
      -- Endungen für den Server: seine Standardliste plus vue
      init_options = {
        codeExtensions = {
          'rs', 'ts', 'tsx', 'js', 'jsx', 'mjs', 'cjs', 'py', 'java', 'kt', 'c', 'h', 'cc', 'cpp', 'hpp',
          'cs', 'go', 'nix', 'sh', 'bash', 'ps1', 'jq', 'xsl', 'xslt', 'lua', 'rb', 'swift', 'scala', 'sql',
          'vue',
        },
      },
    })
  '';
}
