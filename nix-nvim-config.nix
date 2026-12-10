{ pkgs, lib, ... }:
let
  get_bufnrs.__raw = ''
    function()
      local buf_size_limit = 1024 * 1024 -- 1MB size limit
      local bufs = vim.api.nvim_list_bufs()
      local valid_bufs = {}
      for _, buf in ipairs(bufs) do
        if vim.api.nvim_buf_is_loaded(buf) and vim.api.nvim_buf_get_offset(buf, vim.api.nvim_buf_line_count(buf)) < buf_size_limit then
          table.insert(valid_bufs, buf)
        end
      end
      return valid_bufs
    end
  '';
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
    eslint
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
            -- wir wollen hier bewusst nicht auf LSP zurückfallen
            return { timeout_ms = 1000, lsp_fallback = false }
          end
        '';
        formatters_by_ft = {
          vue = [
            "prettierd"
            "prettier"
          ];
          javascript = [
            "prettierd"
            "prettier"
          ];
          typescript = [
            "prettierd"
            "prettier"
          ];
          javascriptreact = [
            "prettierd"
            "prettier"
          ];
          typescriptreact = [
            "prettierd"
            "prettier"
          ];
          json = [
            "prettierd"
            "prettier"
          ];
          yaml = [
            "prettierd"
            "prettier"
          ];
          markdown = [
            "prettierd"
            "prettier"
          ];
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
        ts_ls = {
          enable = true;
          # TypeScript 6 und 7 parallel: "typescript" ist dann @typescript/typescript6
          # ohne tsserver.js. Dann das TypeScript 6 des pnpm-Projekts nehmen.
          extraOptions.before_init.__raw = ''
            function(params, config)
              local lib = (config.root_dir or vim.fn.getcwd())
                .. "/node_modules/.pnpm/node_modules/@typescript/old/lib"
              if vim.uv.fs_stat(lib .. "/tsserver.js") then
                params.initializationOptions = vim.tbl_deep_extend(
                  "force",
                  params.initializationOptions or {},
                  { tsserver = { path = lib } }
                )
              end
            end
          '';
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
          tslsIntegration = true;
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
          settings =
            let
              flake = ''(builtins.getFlake "/etc/nixos")""'';
            in
            {
              nixpkgs = {
                expr = "import ${flake}.inputs.nixpkgs { }";
              };
              formatting = {
                command = [ "${lib.getExe pkgs.nixfmt}" ];
              };
            };

        };
      };
    };

    lspsaga = {
      enable = true;
      settings = {
        implement = {
          enable = false;
        };
        outline = {
          autoClose = true;
          autoPreview = true;
          closeAfterJump = true;
          layout = "normal"; # normal or float
          winPosition = "right"; # left or right
          keys = {
            jump = "<CR>";
            quit = "<Esc>";
            toggle_or_jump = "<CR>";
          };
        };
        symbolInWinbar = {
          enable = true; # Breadcrumbs
        };
        rename = {
          autoSave = false;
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
          codeAction = "󰴺";
        };
        hover = {
          openCmd = "!floorp"; # Choose your browser
          openLink = "gx";
        };
        diagnostic = {
          borderFollow = true;
          diagnosticOnlyCurrent = false;
          showCodeAction = true;
          extendRelatedInformation = true;
        };
        codeAction = {
          extendGitSigns = false;
          showServerName = true;
          onlyInCursor = true;
          numShortcut = true;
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
          virtualText = true;
        };
        finder = {
          keys = {
            shuttle = "<Tab>";
            toggle_or_open = "<CR>";
            tabnew = "<CR>";
            quit = "<Esc>";
          };
        };
        scrollPreview = {
          scrollDown = "<C-f>";
          scrollUp = "<C-b>";
        };
      };
    };
    lsp-signature.enable = true;
    lsp-status.enable = true;
    lsp-format.enable = false;
    lspkind.enable = true;

    cmp-emoji = {
      enable = true;
    };

    cmp = {
      enable = true;
      autoEnableSources = false;
      settings = {
        window = {
          documentation.maxHeight = "math.floor(40 * (40 / vim.o.lines))";
          completion = {
            colOffset = -3;
            sidePadding = 0;
          };
        };
        mapping = {
          "<C-d>" = # Lua
            "cmp.mapping.scroll_docs(-4)";
          "<C-f>" = # Lua
            "cmp.mapping.scroll_docs(4)";
          "<C-Space>" = # Lua
            "cmp.mapping.complete()";
          "<C-e>" = # Lua
            "cmp.mapping.close()";
          "<Tab>" = # Lua
            "cmp.mapping(cmp.mapping.select_next_item({behavior = cmp.SelectBehavior.Select}), {'i', 's'})";
          "<S-Tab>" = # Lua
            "cmp.mapping(cmp.mapping.select_prev_item({behavior = cmp.SelectBehavior.Select}), {'i', 's'})";
          "<Down>" = "require('cmp').mapping.select_next_item()";
          "<Up>" = "require('cmp').mapping.select_prev_item()";
          "<CR>" = # Lua
            "cmp.mapping.confirm({ select = false, behavior = cmp.ConfirmBehavior.Replace })";
        };

        preselect = # Lua
          "cmp.PreselectMode.None";

        snippet.expand = # Lua
          "function(args) require('luasnip').lsp_expand(args.body) end";

        sources = [
          {
            name = "nvim_lsp_signature_help";
            priority = 1000;
            option = {
              inherit get_bufnrs;
            };
          }
          {
            name = "nvim_lsp";
            priority = 1000;
            option = {
              inherit get_bufnrs;
            };
          }
          {
            name = "nvim_lsp_document_symbol";
            priority = 1100;
            option = {
              inherit get_bufnrs;
            };
          }
          {
            name = "treesitter";
            priority = 850;
            option = {
              inherit get_bufnrs;
            };
          }
          {
            name = "luasnip";
            priority = 750;
          }
          {
            name = "buffer";
            priority = 500;
            option = {
              inherit get_bufnrs;
            };
          }
          {
            name = "rg";
            priority = 300;
          }
          {
            name = "path";
            priority = 300;
          }
          {
            name = "spell";
            priority = 300;
          }
          {
            name = "git";
            priority = 250;
          }
          {
            name = "zsh";
            priority = 250;
          }
          {
            name = "calc";
            priority = 150;
          }
          {
            name = "emoji";
            priority = 100;
          }
        ];
      };
    };
    friendly-snippets.enable = true;

    cmp-nvim-lsp = {
      enable = true;
    }; # lsp
    cmp-buffer = {
      enable = true;
    };
    cmp-path = {
      enable = true;
    }; # file system paths
    cmp-nvim-lsp-document-symbol = {
      enable = true;
    }; # docs
    cmp-nvim-lsp-signature-help = {
      enable = true;
    }; # function signatures

    cmp_luasnip = {
      enable = true;
    }; # snippets

    luasnip = {
      enable = true;
      settings.enable_autosnippets = true;
    };

    cmp-zsh = {
      enable = true;
    };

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
      mode = [
        "i"
        "s"
      ];
      key = "<C-k>";
      action.__raw = ''
        function()
         local ls = require "luasnip" 
         if ls.expand_or_jumpable() then
           ls.expand_or_jump()
         end
        end
      '';
    }
    {
      mode = [
        "i"
        "s"
      ];
      key = "<C-j>";
      action.__raw = ''
        function()
         local ls = require "luasnip" 
         if ls.jumpable(-1) then
           ls.jump(-1)
         end
        end
      '';
    }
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
      action = "<cmd>lua vim.api.nvim_put({io.popen('uuidgen'):read():sub(1, -2)}, 'c', true, true)<CR>";
      options.desc = "Insert UUID";
    }
    {
      key = "<Leader>ca";
      action = "<cmd>lua vim.lsp.buf.code_action()<CR>";
      options.desc = "Apply Code Action";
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
      key = "[d";
      action = "<cmd>Lspsaga diagnostic_jump_next<CR>";
      options = {
        desc = "Next Diagnostic";
        silent = true;
      };
    }
    {
      mode = "n";
      key = "]d";
      action = "<cmd>Lspsaga diagnostic_jump_prev<CR>";
      options = {
        desc = "Previous Diagnostic";
        silent = true;
      };
    }
  ];
}
