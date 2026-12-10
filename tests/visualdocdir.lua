-- Headless-Test der nixvim-Konfiguration mit VisualDocDir; gestartet von
-- tests/visualdocdir.nix mit Doc/30_C/text.md der Probe-Collection ($VDD_COLL).
local coll = vim.env.VDD_COLL

local function log(...)
  io.stdout:write(table.concat(vim.tbl_map(tostring, { ... }), ' ') .. '\n')
end

local function read(p)
  local f = io.open(p, 'rb')
  if not f then
    return nil
  end
  local s = f:read('*a')
  f:close()
  return s
end

-- Fragmentordner nach letzter Ziffer der URN, z. B. "2=20_B 1=10_A".
local function order()
  local dirs = {}
  for name, t in vim.fs.dir(coll .. '/Doc') do
    if t == 'directory' then
      table.insert(dirs, name)
    end
  end
  table.sort(dirs)
  local out = {}
  for _, d in ipairs(dirs) do
    local urn = (read(coll .. '/Doc/' .. d .. '/name.txt') or ''):gsub('%s+$', '')
    table.insert(out, urn:sub(-1) .. '=' .. d)
  end
  return table.concat(out, ' ')
end

local function dir_of(n)
  for name, t in vim.fs.dir(coll .. '/Doc') do
    if t == 'directory' and (read(coll .. '/Doc/' .. name .. '/name.txt') or ''):gsub('%s+$', ''):sub(-1) == n then
      return coll .. '/Doc/' .. name
    end
  end
end

local function client()
  return vim.lsp.get_clients({ bufnr = 0, name = 'visualdocdir' })[1]
end

local function wait(pred, what)
  if not vim.wait(15000, pred, 50) then
    error('timeout: ' .. what .. ' | order: ' .. order())
  end
  vim.wait(300)
end

local function open(path)
  vim.cmd('edit ' .. vim.fn.fnameescape(path))
  wait(function()
    return client() ~= nil
  end, 'client for ' .. path)
end

local shown = 0
local show_document = vim.lsp.handlers['window/showDocument']
vim.lsp.handlers['window/showDocument'] = function(...)
  shown = shown + 1
  return show_document(...)
end

-- Führt einen :Vdd…-Befehl aus und wartet auf Änderung und Sprung.
local function command(cmd, what)
  local before, n = order(), shown
  vim.cmd(cmd)
  wait(function()
    return order() ~= before
  end, what)
  wait(function()
    return shown > n
  end, 'showDocument after ' .. what)
  log(what .. ':', order())
end

local function run()
  -- 1. Server aus dem Nix-Store hängt am Fragment.
  wait(function()
    return client() ~= nil
  end, 'client attach')
  local cmd = client().config.cmd[1]
  log('server', cmd, 'root', client().config.root_dir)
  assert(cmd:match('^/nix/store/.*/bin/vdd%-lsp$'), 'server not from the Nix store: ' .. cmd)

  -- 2. Inlay Hint zeigt den Namen des verlinkten Fragments.
  local hints
  wait(function()
    local r = client():request_sync('textDocument/inlayHint', {
      textDocument = { uri = vim.uri_from_bufnr(0) },
      range = { start = { line = 0, character = 0 }, ['end'] = { line = 9, character = 0 } },
    }, 5000, 0)
    hints = r and r.result
    return hints and #hints > 0
  end, 'inlay hints')
  log('inlay hint', vim.inspect(hints[1].label))

  -- 3. Strukturbefehle.
  open(dir_of('1') .. '/text.md')
  command('VddDown', 'VddDown')
  open(dir_of('2') .. '/text.md')
  command('VddSection Neuer Teil', 'VddSection')
  local found = false
  for name, t in vim.fs.dir(coll .. '/Doc') do
    if t == 'directory' and read(coll .. '/Doc/' .. name .. '/text.md') == '# Neuer Teil\n' then
      found = true
    end
  end
  assert(found, 'no new section with text.md "# Neuer Teil"')

  -- 4. Speichern formatiert Fragmente nicht um (conform/prettier); eine
  --    Markdown-Datei außerhalb eines Fragments schon.
  local frag = dir_of('3') .. '/text.md'
  vim.cmd('edit ' .. vim.fn.fnameescape(frag))
  vim.api.nvim_buf_set_lines(0, -1, -1, false, { '', '*kursiv*' })
  vim.cmd('write')
  assert(read(frag):match('%*kursiv%*'), 'fragment was reformatted: ' .. vim.inspect(read(frag)))
  local other = coll .. '/README.md'
  vim.cmd('edit ' .. vim.fn.fnameescape(other))
  vim.api.nvim_buf_set_lines(0, 0, -1, false, { '# Readme', '', '*kursiv*' })
  vim.cmd('write')
  log('README after write:', vim.inspect(read(other)))
  assert(read(other):match('_kursiv_'), 'control file not formatted (prettier did not run)')

  -- 5. `dd:` in einem Kommentar (Nix, Vue) öffnet die Suche über die Fragmente.
  local function link_search(file, line, keys)
    local picked
    local select = vim.ui.select
    vim.ui.select = function(items, _, on_choice)
      picked = items
      on_choice(nil)
    end
    vim.cmd('edit ' .. vim.fn.fnameescape(coll .. '/' .. file))
    wait(function()
      return client() ~= nil
    end, 'client for ' .. file)
    vim.api.nvim_win_set_cursor(0, { line, 0 })
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes('A' .. keys .. '<Esc>', true, false, true), 'x', false)
    wait(function()
      return picked ~= nil
    end, 'dd: link search in ' .. file)
    vim.ui.select = select
    log('dd: in ' .. file .. ':', #picked, 'targets')
    assert(#picked > 0, 'no link targets offered in ' .. file)
    -- Inhaltsdatei für die Vorschau (data.file des Servers)
    local with_file = vim.tbl_filter(function(i)
      return type(i.data) == 'table' and type(i.data.file) == 'string' and i.data.file:match('^file:') ~= nil
    end, picked)
    assert(#with_file > 0, 'no data.file for the preview in ' .. file)
    vim.cmd('silent edit!')
  end
  link_search('flake.nix', 1, '  # dd:')
  link_search('src/App.vue', 2, '  // dd:')

  -- 6. Nichts ungespeichert.
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    assert(not (vim.api.nvim_buf_is_loaded(b) and vim.bo[b].modified), 'unsaved buffer ' .. vim.api.nvim_buf_get_name(b))
  end
end

local ok, err = xpcall(run, debug.traceback)
if ok then
  log('OK')
  vim.cmd('qa!')
else
  log('FAIL: ' .. tostring(err))
  vim.cmd('cquit 1')
end
