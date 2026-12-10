# VisualDocDir in Neovim: Plugin laden und den Language Server aus dem
# Nix-Store starten. Strukturbefehle :VddSection, :VddUp, :VddDelete … und
# dieselben Operationen als Code-Aktionen (<Leader>ca).
{ vdd-lsp, plugin }:
{ lib, ... }:
{
  extraPlugins = [ plugin ];

  # Link-Ziele (dd:) in Code-Dateien nur über die Telescope-Suche, nicht
  # zusätzlich im Completion-Menü; in Fragmenten (text.md …) bleiben sie.
  plugins.blink-cmp.settings.sources.providers.lsp.transform_items.__raw = ''
    function(_, items)
      if not VddLinkSearch.code_filetypes[vim.bo.filetype] then return items end
      return vim.tbl_filter(function(item) return item.client_name ~= 'visualdocdir' end, items)
    end
  '';

  extraConfigLua = ''
    VddLinkSearch = {
      -- Dateitypen mit dd:-Links in Kommentaren: Standard des Plugins
      -- (= vdd_core::code_links::DEFAULT_EXTENSIONS, inkl. Vue); hier
      -- ausgeschrieben, weil der blink-Filter oben sie braucht.
      code_filetypes = {},
    }
    local code_filetypes = {
      'c', 'cpp', 'rust', 'python', 'java', 'kotlin', 'go', 'cs', 'swift', 'scala',
      'javascript', 'javascriptreact', 'typescript', 'typescriptreact', 'vue',
      'nix', 'sh', 'bash', 'lua', 'ruby', 'sql', 'ps1', 'jq', 'xslt',
    }
    for _, ft in ipairs(code_filetypes) do VddLinkSearch.code_filetypes[ft] = true end

    require('visualdocdir').setup({
      cmd = { '${lib.getExe vdd-lsp}' },
      code_filetypes = code_filetypes,
    })

    -- Suche nach dem Link-Ziel: Telescope mit Vorschau (Baum, Art, Pfad,
    -- Ausschnitt aus dem Server und Inhalt des Fragments).
    do
      -- Inhaltsdatei des Ziels (data.file vom Server), nur Text
      local function content(item)
        local uri = type(item.data) == 'table' and item.data.file
        if type(uri) ~= 'string' or not uri:match('^file:') then return nil end
        local file = vim.uri_to_fname(uri)
        local ext = file:match('%.(%w+)$') or ""
        if not ({ md = true, csv = true, txt = true, dot = true, puml = true, plantuml = true })[ext:lower()] then return nil end
        return vim.uv.fs_stat(file) and vim.fn.readfile(file, "", 200) or nil
      end

      local function preview_lines(item)
        local lines = {}
        -- Baum aus dem Namen (Doc › Kapitel › Abschnitt)
        local parts = vim.split(item.label or "", ' › ', { plain = true })
        for i, p in ipairs(parts) do
          table.insert(lines, (i == 1 and "" or string.rep('  ', i - 2) .. '└─ ') .. p)
        end
        table.insert(lines, "")
        -- Beschreibung des Servers ohne die Überschrift (steht schon im Baum)
        local doc = item.documentation
        doc = type(doc) == 'table' and doc.value or doc or ""
        local desc = vim.split(doc, '\n')
        if desc[1] and desc[1]:match('^%*%*') then table.remove(desc, 1) end
        while desc[1] == "" do table.remove(desc, 1) end
        vim.list_extend(lines, desc)
        -- Inhalt des Fragments
        local text = content(item)
        if text and #text > 0 then
          -- Ausschnitt des Servers (> …) entfällt, der ganze Text folgt
          local kept = {}
          for _, l in ipairs(lines) do
            if not l:match('^> ') and not (l == "" and kept[#kept] == "") then
              table.insert(kept, l)
            end
          end
          lines = kept
          if lines[#lines] == "" then table.remove(lines) end
          vim.list_extend(lines, { "", '---', "" })
          vim.list_extend(lines, text)
        end
        return lines
      end

      local function pick(items, opts, on_choice)
        local pickers = require('telescope.pickers')
        local finders = require('telescope.finders')
        local previewers = require('telescope.previewers')
        local actions = require('telescope.actions')
        local state = require('telescope.actions.state')
        local conf = require('telescope.config').values
        local chosen = false
        pickers.new({}, {
          prompt_title = opts.prompt or 'DocDir-Link',
          layout_strategy = 'horizontal',
          layout_config = { preview_width = 0.55 },
          finder = finders.new_table({
            results = items,
            entry_maker = function(item)
              local display = opts.format_item and opts.format_item(item) or item.label
              return { value = item, display = display, ordinal = display .. ' ' .. (item.filterText or "") }
            end,
          }),
          sorter = conf.generic_sorter({}),
          previewer = previewers.new_buffer_previewer({
            title = 'Fragment',
            define_preview = function(self, entry)
              vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, preview_lines(entry.value))
              vim.bo[self.state.bufnr].filetype = 'markdown'
              vim.wo[self.state.winid].wrap = true
            end,
          }),
          attach_mappings = function(prompt_bufnr)
            actions.select_default:replace(function()
              local entry = state.get_selected_entry()
              chosen = true
              actions.close(prompt_bufnr)
              on_choice(entry and entry.value, entry and entry.index)
            end)
            actions.close:enhance({
              post = function()
                if not chosen then
                  chosen = true
                  on_choice(nil)
                end
              end,
            })
            return true
          end,
        }):find()
      end

      local select = vim.ui.select
      vim.ui.select = function(items, opts, on_choice)
        if opts and opts.kind == 'visualdocdir.link' then
          return pick(items, opts, on_choice)
        end
        return select(items, opts, on_choice)
      end
    end
  '';
}
