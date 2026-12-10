{ pkgs, lib, nvimFlakePath, ... }:
let
  prettierFirst = {
    __unkeyed-1 = "prettierd";
    __unkeyed-2 = "prettier";
    stop_after_first = true;
  };
in
{
  globals = {
    mapleader = " ";
    maplocalleader = " ";
  };
  clipboard.register = "unnamed,unnamedplus";
  # Zeigt im Diagnose-Fenster, welcher Server den Fehler meldet
  diagnostic.settings.float.source = true;
  # Neovim 0.12 hat einen eigenen `:lsp`-Befehl; nvim-lspconfig legt :LspInfo
  # dann nicht mehr an. Alias wie früher in lspconfig.
  userCommands.LspInfo = {
    command = "checkhealth vim.lsp";
    desc = "Alias für :checkhealth vim.lsp";
  };
  userCommands.LspLog = {
    command.__raw = "function() vim.cmd.tabnew(vim.lsp.log.get_filename()) end";
    desc = "Öffnet das LSP-Log";
  };
  # Hilfsfunktionen für LSP-Konfigurationen, die vom Projekt abhängen.
  extraConfigLuaPre = ''
    NvimNix = {}

    -- tsgo/tsc des Projekts, falls es TypeScript 7+ ist (sonst nil)
    local tsgo_cache = {}
    function NvimNix.tsgo_bin(root)
      if tsgo_cache[root] ~= nil then return tsgo_cache[root] or nil end
      tsgo_cache[root] = false
      for _, name in ipairs({ "tsc", "tsgo" }) do
        local bin = vim.fs.joinpath(root, "node_modules/.bin", name)
        if vim.fn.executable(bin) == 1 then
          local out = vim.system({ bin, "--version" }, { text = true }):wait()
          local v = vim.version.parse(out.stdout or "")
          if out.code == 0 and v and v.major >= 7 then
            tsgo_cache[root] = bin
            break
          end
        end
      end
      return tsgo_cache[root] or nil
    end

    local ts_filetypes = { javascript = true, javascriptreact = true, typescript = true, typescriptreact = true }
    local ts_root_markers = {
      { "package-lock.json", "yarn.lock", "pnpm-lock.yaml", "bun.lockb", "bun.lock" },
      { ".git" },
    }
    function NvimNix.ts_root(bufnr) return vim.fs.root(bufnr, ts_root_markers) end
    -- .ts/.js-Puffer in einem Projekt mit TypeScript 7: Fehler kommen von tsgo
    function NvimNix.ts7_buffer(bufnr)
      if not ts_filetypes[vim.bo[bufnr].filetype] then return false end
      local root = NvimNix.ts_root(bufnr)
      return root ~= nil and NvimNix.tsgo_bin(root) ~= nil
    end

    -- nixd: nixpkgs und Optionen aus dem Flake des Projekts, sonst aus
    -- /etc/nixos bzw. dem nixpkgs/nixvim dieser Konfiguration.
    local function read(path)
      local f = io.open(path)
      if not f then return nil end
      local s = f:read("*a")
      f:close()
      return s
    end

    local function flake_inputs(root)
      local ok, lock = pcall(vim.json.decode, read(root .. "/flake.lock") or "")
      if not ok or type(lock) ~= "table" or not lock.nodes then return {} end
      local node = lock.nodes[lock.root or "root"] or {}
      return node.inputs or {}
    end

    function NvimNix.nixd_settings(root)
      local self_flake = "${nvimFlakePath}"
      local flake = function(p) return string.format("(builtins.getFlake %q)", p) end
      local inputs = root and flake_inputs(root) or {}

      local nixpkgs = inputs.nixpkgs and (flake(root) .. ".inputs.nixpkgs") or "${pkgs.path}"
      local settings = {
        nixpkgs = { expr = string.format("import %s { }", nixpkgs) },
        options = {},
      }

      local nixos
      if root and (read(root .. "/flake.nix") or ""):find("nixosConfigurations", 1, true) then
        nixos = root
      elseif vim.uv.fs_stat("/etc/nixos/flake.nix") then
        nixos = "/etc/nixos"
      end
      if nixos then
        local host = vim.uv.os_gethostname()
        local opts = string.format(
          "(let c = %s.nixosConfigurations; h = if c ? %q then %q else builtins.head (builtins.attrNames c); in (builtins.getAttr h c).options)",
          flake(nixos), host, host
        )
        settings.options.nixos = { expr = opts }
        settings.options.home_manager = {
          expr = string.format(
            "(let o = %s; in if o ? home-manager then o.home-manager.users.type.getSubOptions [ ] else { })",
            opts
          ),
        }
      end

      local nixvim = inputs.nixvim and flake(root) or flake(self_flake)
      settings.options.nixvim = {
        expr = nixvim .. ".inputs.nixvim.legacyPackages.''${builtins.currentSystem}.nixvimConfiguration.options",
      }
      return settings
    end
  '';
  opts = {
    number = true;
    mouse = "a";
    cursorline = true;
    undofile = true;
    winwidth = 80;
  };
  colorschemes.onedark.enable = true;
  extraPackages = with pkgs; [
    prettierd
    prettier
    nixfmt
    util-linux # uuidgen für <Leader>id
    gcc
  ];
  extraConfigVim = ''
    set expandtab
    set shiftwidth=2
    set tabstop=2
    set softtabstop=2
    function! ToggleListChars()
      if &l:list
        setlocal nolist
      else
        setlocal list
      endif
    endfunction
    command! ToggleList call ToggleListChars()
    set listchars=eol:↴,trail:·,tab:→\ ,extends:>,precedes:<,space:·
  '';
  plugins = {
    colorizer = {
      enable = true;
      settings = {
        filetypes = {
          __unkeyed-1 = "*";
          __unkeyed-2 = "!vim";
          css = {
            rgb_fn = true;
          };
          html = {
            names = false;
          };
        };
        user_commands = [
          "ColorizerToggle"
          "ColorizerReloadAllBuffers"
        ];

      };
    };
    which-key.enable = true;
    bufferline.enable = true;
    markview.enable = true;
    dashboard.enable = true;
    dashboard.settings = {
      config = {
        footer = [ "The only winning move is not to play" ];
        header = [
          "███    ██ ██    ██ ██ ███    ███"
          "████   ██ ██    ██ ██ ████  ████"
          "██ ██  ██ ██    ██ ██ ██ ████ ██"
          "██  ██ ██  ██  ██  ██ ██  ██  ██"
          "██   ████   ████   ██ ██      ██"
        ];
        mru = {
          limit = 20;
        };
        project = {
          enable = false;
        };
        week_header = {
          enable = false;
        };
      };
      theme = "hyper";
    };
    undotree.enable = true;
    # Grep
    telescope = {
      enable = true;
      extensions = {
        file-browser.enable = true;
        fzf-native.enable = true;
        live-grep-args.enable = true;
        ui-select.enable = true;
        undo.enable = true;
        media-files.enable = true;
        #Nix fuzzy search
        manix.enable = true;
      };
      keymaps = {

        "<Leader>fg" = {
          action = "live_grep";
          options.desc = "Find w grep";
        };

        "<Leader>ff" = {
          action = "find_files";
          options.desc = "Find files";
        };
        "<Leader>fn" = {
          action = "manix";
          options.desc = "Find in nix doc";
        };
      };
    };
    # Filebrowser
    nvim-tree = {
      enable = true;
      settings = {
        update_focused_file.enable = true;
        git = {
          enable = true;
          ignore = false;
        };
      };
    };
    web-devicons.enable = true; # Warning wants this explicitly

    # Floating definitions, etc.:
    treesitter-textobjects = {
      enable = true;
      settings = {
        lspInterop.enable = true;
        move.enable = true;
      };
    };

    # Language Higlighting etc.
    treesitter = {
      enable = true;
      grammarPackages = pkgs.vimPlugins.nvim-treesitter.allGrammars;
      nixvimInjections = true;

      highlight.enable = true;
      # Indent Code
      indent.enable = true;
    };

    # Show Head of current function on top
    treesitter-context = {
      enable = true;
      settings = {
        line_numbers = true;
        max_lines = 2;
        min_window_height = 2;
        mode = "topline";
        multiline_threshold = 2;
        trim_scope = "outer";
        zindex = 2;
      };
    };

    ts-comments.enable = true;
    conform-nvim = {
      enable = true;
      settings = {
        # DocDir-Fragmente (VisualDocDir) nicht umformatieren: prettier würde
        # text.md, meta.yaml usw. bei jedem Speichern anders schreiben.
        format_on_save.__raw = ''
          function(bufnr)
            local name = vim.api.nvim_buf_get_name(bufnr)
            local dir = name ~= "" and vim.fs.root(name, "name.txt")
            if dir then
              local f = io.open(dir .. "/name.txt")
              local first = f and f:read("*l") or ""
              if f then f:close() end
              if first:match("^urn:uuid:") then return end
            end
            -- wir wollen hier bewusst nicht auf LSP zurückfallen; 3 s, damit
            -- der Kaltstart von prettierd beim ersten Speichern reicht
            return { timeout_ms = 3000, lsp_format = "never" }
          end
        '';
        # prettierd, nur falls es fehlt prettier (nicht beide nacheinander)
        formatters_by_ft = {
          vue = prettierFirst;
          javascript = prettierFirst;
          typescript = prettierFirst;
          javascriptreact = prettierFirst;
          typescriptreact = prettierFirst;
          json = prettierFirst;
          yaml = prettierFirst;
          markdown = prettierFirst;
          nix = [ "nixfmt" ];
        };
      };
    };

    # Language Server:
    lsp = {
      enable = true;
      inlayHints = true;
      servers = {
        cssls.enable = true;
        tailwindcss.enable = true;
        # TypeScript: vtsls (Completion, Refactorings, Code-Actions, Vue).
        # Hat das Projekt TypeScript 7, kommen die Fehler von dessen tsgo (s. tsc),
        # damit der Editor dasselbe meldet wie der Build.
        vtsls = {
          enable = true;
          settings.vtsls.autoUseWorkspaceTsdk = true;
          extraOptions.handlers."textDocument/publishDiagnostics".__raw = ''
            function(err, result, ctx)
              local bufnr = result and vim.uri_to_bufnr(result.uri)
              if bufnr and NvimNix.ts7_buffer(bufnr) then result.diagnostics = {} end
              return vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
            end
          '';
        };
        # TypeScript 7 (tsgo) nur, wenn das Projekt es in node_modules hat;
        # dann liefert es ausschließlich Diagnosen (Rest macht vtsls).
        tsc = {
          enable = true;
          package = null;
          extraOptions = {
            root_dir.__raw = ''
              function(bufnr, on_dir)
                local root = NvimNix.ts_root(bufnr)
                if root and NvimNix.tsgo_bin(root) then on_dir(root) end
              end
            '';
            cmd.__raw = ''
              function(dispatchers, config)
                return vim.lsp.rpc.start({ NvimNix.tsgo_bin(config.root_dir), "--lsp", "--stdio" }, dispatchers)
              end
            '';
            on_init.__raw = ''
              function(client)
                local keep = { textDocumentSync = true, diagnosticProvider = true, positionEncoding = true, workspace = true }
                for k in pairs(client.server_capabilities) do
                  if not keep[k] then client.server_capabilities[k] = nil end
                end
              end
            '';
          };
        };
        eslint = {
          enable = true;
          filetypes = [
            "javascript"
            "javascriptreact"
            "javascript.jsx"
            "typescript"
            "typescriptreact"
            "typescript.tsx"
            "vue"
            "svelte"
            "astro"
          ];
        };
        vue_ls = {
          enable = true;
          tslsIntegration = false;
          vtslsIntegration = true;
        };
        bashls.enable = true;
        postgres_lsp.enable = true;
        lemminx.enable = true;
        jsonls.enable = true;
        yamlls.enable = true;
        html.enable = true;
        nixd = {
          enable = true;
          filetypes = [ "nix" ];
          settings.formatting.command = [ "${lib.getExe pkgs.nixfmt}" ];
          # nixpkgs und Optionen passend zum Projekt (s. NvimNix.nixd_settings)
          extraOptions.before_init.__raw = ''
            function(_, config)
              config.settings = config.settings or {}
              config.settings.nixd = vim.tbl_deep_extend(
                "force",
                config.settings.nixd or {},
                NvimNix.nixd_settings(config.root_dir)
              )
            end
          '';
        };
      };
    };

    lspsaga = {
      enable = true;
      settings = {
        implement.enable = false;
        outline = {
          auto_close = true;
          auto_preview = true;
          close_after_jump = true;
          layout = "normal"; # normal or float
          win_position = "right"; # left or right
          keys = {
            toggle_or_jump = "<CR>";
            quit = "<Esc>";
          };
        };
        symbol_in_winbar.enable = true; # Breadcrumbs
        rename = {
          auto_save = false;
          keys = {
            exec = "<CR>";
            quit = [
              "<C-k>"
              "<Esc>"
            ];
            select = "x";
          };
        };
        ui = {
          border = "rounded"; # One of none, single, double, rounded, solid, shadow
          code_action = "󰴺";
        };
        hover = {
          open_cmd = "!xdg-open";
          open_link = "gx";
        };
        diagnostic = {
          diagnostic_only_current = false;
          extend_relatedInformation = true;
        };
        code_action = {
          extend_gitsigns = false;
          show_server_name = true;
          only_in_cursor = true;
          num_shortcut = true;
          keys = {
            exec = "<CR>";
            quit = [
              "<Esc>"
              "q"
            ];
          };
        };
        lightbulb = {
          enable = false;
          sign = false;
          virtual_text = true;
        };
        finder = {
          keys = {
            shuttle = "<Tab>";
            toggle_or_open = "<CR>";
            tabnew = "<CR>";
            quit = "<Esc>";
          };
        };
        scroll_preview = {
          scroll_down = "<C-f>";
          scroll_up = "<C-b>";
        };
      };
    };

    # Statuszeile: Modus, Git, Diagnosen, Datei, aktive LSP-Server, Position
    lualine = {
      enable = true;
      settings = {
        options.theme = "onedark";
        sections.lualine_x = [
          {
            __unkeyed-1.__raw = ''
              function()
                local names = {}
                for _, c in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
                  table.insert(names, c.name)
                end
                return table.concat(names, " ")
              end
            '';
            icon = "";
          }
          "encoding"
          "fileformat"
          "filetype"
        ];
      };
    };

    # Completion
    blink-cmp = {
      enable = true;
      settings = {
        keymap.preset = "super-tab";
        snippets.preset = "luasnip";
        signature.enabled = true;
        completion.documentation.auto_show = true;
        sources = {
          default = [
            "lsp"
            "path"
            "snippets"
            "buffer"
            "emoji"
            "zsh"
            "ripgrep"
          ];
          providers = {
            emoji = {
              module = "blink-emoji";
              name = "Emoji";
            };
            # cmp-zsh über blink.compat, nur in zsh-Dateien (von sich aus
            # startet es bei jedem Tastendruck zsh, in jedem Dateityp)
            zsh = {
              module = "blink.compat.source";
              name = "zsh";
              enabled.__raw = "function() return vim.bo.filetype == 'zsh' end";
            };
            # Wörter aus dem ganzen Projekt, erst ab 3 Zeichen und ganz unten
            ripgrep = {
              module = "blink-ripgrep";
              name = "Ripgrep";
              async = true;
              score_offset = -10;
              opts.prefix_min_len = 3;
            };
          };
        };
      };
    };
    blink-emoji.enable = true;
    blink-ripgrep.enable = true;
    blink-compat.enable = true;
    cmp-zsh.enable = true;

    luasnip = {
      enable = true;
      settings.enable_autosnippets = true;
    };
    friendly-snippets.enable = true;

    gitsigns = {
      enable = true;
      settings = {
        current_line_blame = true;
        current_line_blame_opts = {
          ignore_whitespace = true;
        };
      };
    };
  };

  keymaps = [
    {
      key = "<Space>";
      action = "<Nop>";
      options.desc = "Disable space in normal mode";
      mode = "n";
    }
    {
      key = "<F1>";
      action = "<Nop>";
      options.desc = "Disable Helpfile";
      mode = [
        "n"
        "v"
        "i"
        "c"
        "o"
        "t"
      ];
    }
    {
      key = "<c-n>";
      action = "<cmd>NvimTreeToggle NvimTreeFindFile<CR>";
      options.desc = "Toggle File browser";
    }
    {
      key = "<Leader>F";
      action = "<cmd>lua vim.lsp.buf.format()<CR>";
      options.desc = "Format Code";
    }
    {
      key = "<Leader>fs";
      action = "<cmd>Lspsaga finder<CR>";
      options.desc = "Find symbol";
    }
    {
      key = "<c-t>";
      action = "<cmd>Lspsaga term_toggle<CR>";
      options.desc = "Open Terminal";
    }
    {
      key = "<F2>";
      action = "<cmd>lua vim.lsp.buf.rename()<CR>";
      options.desc = "Rename Symbol";
    }
    {
      key = "<F3>";
      action = ":%s#F#T#g";
      options.desc = "Search and replace in current file";
    }
    {
      key = "<Leader>id";
      action = "<cmd>lua vim.api.nvim_put({io.popen('uuidgen'):read()}, 'c', true, true)<CR>";
      options.desc = "Insert UUID";
    }
    {
      key = "<Leader>e";
      action = "<cmd>lua vim.diagnostic.open_float()<CR>";
      options.desc = "Open full error/warning";
    }
    {
      key = "<Leader>fp";
      action = "<cmd>Telescope grep_string<CR>";
      mode = [
        "n"
        "v"
      ];
    }
    {
      key = "<Leader><Leader><Tab>";
      action = "<cmd>lua require'telescope.builtin'.resume()<CR>";
      options.desc = "Resume telescope";
      mode = [ "n" ];
    }
    {
      key = "<Leader><Tab>";
      action = "<cmd>lua require'telescope.builtin'.buffers({sort_lastused=true, sort_mru=true})<CR>";
      options.desc = "Find buffers (sorted)";
      mode = [ "n" ];
    }
    {
      key = "<Leader>l";
      action = "<cmd>:ToggleList<CR>";
      options = {
        desc = "Toggle invisible chars";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "gd";
      action = "<cmd>Lspsaga finder def<CR>";
      options = {
        desc = "Goto Definition";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "gr";
      action = "<cmd>Lspsaga finder ref<CR>";
      options = {
        desc = "Goto References";
        silent = true;
      };
    }

    # {
    #   mode = "n";
    #   key = "gD";
    #   action = "<cmd>Lspsaga show_line_diagnostics<CR>";
    #   options = {
    #     desc = "Goto Declaration";
    #     silent = true;
    #   };
    # }

    {
      mode = "n";
      key = "gI";
      action = "<cmd>Lspsaga finder imp<CR>";
      options = {
        desc = "Goto Implementation";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "gT";
      action = "<cmd>Lspsaga peek_type_definition<CR>";
      options = {
        desc = "Type Definition";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "K";
      action = "<cmd>Lspsaga hover_doc<CR>";
      options = {
        desc = "Hover";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "<leader>cw";
      action = "<cmd>Lspsaga outline<CR>";
      options = {
        desc = "Outline";
        silent = true;
      };
    }

    {
      mode = "n";
      key = "<leader>cr";
      action = "<cmd>Lspsaga rename<CR>";
      options = {
        desc = "Rename";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "<leader>ca";
      action = "<cmd>Lspsaga code_action<CR>";
      options = {
        desc = "Code Action";
        silent = true;
      };
    }

    {
      mode = "n";
      key = "<leader>cd";
      action = "<cmd>Lspsaga show_line_diagnostics<CR>";
      options = {
        desc = "Line Diagnostics";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "]d";
      action = "<cmd>Lspsaga diagnostic_jump_next<CR>";
      options = {
        desc = "Next Diagnostic";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "[d";
      action = "<cmd>Lspsaga diagnostic_jump_prev<CR>";
      options = {
        desc = "Previous Diagnostic";
        silent = true;
      };
    }
  ];
}
