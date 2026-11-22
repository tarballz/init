-- Neovim configuration
-- ===================

-- Leader key (must be set before lazy.nvim loads plugins)
vim.g.mapleader = " "

-- Space is the leader, but normal mode binds <Space> to `l` (cursor right) by
-- default, so a bare or held press scoots the cursor. Map it to <Nop> so it
-- only ever acts as a mapping prefix. NOTE: normal mode only -- mapping it in
-- visual mode would break using space to extend a selection.
vim.keymap.set("n", "<Space>", "<Nop>", { silent = true, desc = "Leader key" })

-- PowerShell Editor Services needs a PowerShell host; only install/enable it when
-- one exists, otherwise every .ps1 buffer produces an LSP startup error.
local powershell_shell = vim.fn.executable("pwsh") == 1 and "pwsh"
  or (vim.fn.executable("powershell.exe") == 1 and "powershell.exe" or nil)

local lsp_servers = {
  "pyright", "ruff",
  "ts_ls",
  "rust_analyzer",
  "lua_ls",
  "bashls",
}
if powershell_shell then
  table.insert(lsp_servers, "powershell_es")
end

-- Plugin manager (lazy.nvim)
-- --------------------------

-- Bootstrap lazy.nvim if it isn't installed yet
local LAZY_PATH = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(LAZY_PATH) then
  vim.fn.system({
    "git", "clone", "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    LAZY_PATH,
  })
end
vim.opt.rtp:prepend(LAZY_PATH)

local function install_treesitter_parsers()
  local parsers = {
    "python", "markdown", "markdown_inline", "rust", "typescript",
    "tsx", "javascript", "powershell", "lua", "bash", "json", "yaml", "toml",
  }
  local installed = require("nvim-treesitter").install(parsers):wait(300000)
  assert(installed, "Failed to install the configured Tree-sitter parsers")
end

vim.api.nvim_create_user_command("InitInstallParsers", install_treesitter_parsers, {})

-- Plugin declarations
require("lazy").setup({
  -- Seamless Ctrl+h/j/k/l navigation between Neovim splits and Zellij panes
  {
    "fresh2dev/zellij.vim",
    lazy = false,
  },

  -- Color scheme
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = {
      flavour = "mocha",
      transparent_background = true,
    },
  },

  -- Treesitter: language-aware syntax highlighting and text objects
  {
    "nvim-treesitter/nvim-treesitter",
    lazy = false,
    build = install_treesitter_parsers,
    config = function()
      -- Enable treesitter highlighting for all filetypes that have a parser
      vim.api.nvim_create_autocmd("FileType", {
        callback = function(args)
          pcall(vim.treesitter.start, args.buf)
        end,
        desc = "Enable treesitter highlighting",
      })
    end,
  },

  -- Git change markers in the sign column (loads when a file is opened)
  {
    "lewis6991/gitsigns.nvim",
    event = "BufReadPost",
    config = function()
      require("gitsigns").setup({
        on_attach = function(bufnr)
          local gs = require("gitsigns")
          local function map(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
          end
          map("n", "]c", function() gs.nav_hunk("next") end, "Next git hunk")
          map("n", "[c", function() gs.nav_hunk("prev") end, "Previous git hunk")
          map("n", "<leader>hs", gs.stage_hunk, "Stage hunk")
          map("v", "<leader>hs", function()
            gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
          end, "Stage selection")
          map("n", "<leader>hr", gs.reset_hunk, "Reset hunk")
          map("v", "<leader>hr", function()
            gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
          end, "Reset selection")
          map("n", "<leader>hS", gs.stage_buffer, "Stage buffer")
          map("n", "<leader>hR", gs.reset_buffer, "Reset buffer")
          map("n", "<leader>hu", gs.undo_stage_hunk, "Undo stage hunk")
          map("n", "<leader>hp", gs.preview_hunk, "Preview hunk")
          map("n", "<leader>hb", function() gs.blame_line({ full = true }) end, "Blame line")
          map("n", "<leader>hd", gs.diffthis, "Diff this")
        end,
      })
    end,
  },

  -- Git status/commit UI
  {
    "NeogitOrg/neogit",
    cmd = "Neogit",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>gg", "<cmd>Neogit<CR>", desc = "Git status" },
      { "<leader>gc", "<cmd>Neogit commit<CR>", desc = "Git commit" },
    },
    opts = {
      kind = "tab",
    },
  },

  -- Informative status line (loads after initial render so it doesn't block startup)
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    dependencies = { "catppuccin" },
    config = function()
      require("lualine").setup({
        options = { theme = "catppuccin-nvim" },
      })
    end,
  },

  -- LSP server definitions (provides configs for vim.lsp.config)
  {
    "neovim/nvim-lspconfig",
    lazy = false,
  },

  -- Language servers (Mason installs missing binaries and adds them to PATH).
  -- Mason's npm-backed servers/tools (pyright, ts_ls, bashls, prettier) need
  -- Node/npm, and rustfmt comes from rustup; the dotfiles installers do not
  -- provide those toolchains, so install them first on a fresh machine.
  {
    "mason-org/mason.nvim",
    lazy = false,
    opts = {},
  },
  {
    "mason-org/mason-lspconfig.nvim",
    lazy = false,
    dependencies = { "mason-org/mason.nvim", "neovim/nvim-lspconfig" },
    opts = {
      ensure_installed = lsp_servers,
      -- Only the intended servers auto-enable; formatter tools such as stylua also
      -- ship LSPs and should not start as extra language servers.
      automatic_enable = lsp_servers,
    },
  },
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    event = "VeryLazy",
    dependencies = { "mason-org/mason.nvim" },
    opts = {
      ensure_installed = { "stylua", "prettier", "shfmt", "shellcheck" },
      auto_update = false,
      run_on_start = true,
    },
  },

  -- Format-on-save and manual formatting
  {
    "stevearc/conform.nvim",
    event = { "BufWritePre" },
    cmd = { "ConformInfo" },
    keys = {
      {
        "<leader>cf",
        function()
          require("conform").format({ async = true, lsp_format = "fallback" })
        end,
        desc = "Format buffer",
      },
      {
        "<leader>uf",
        function()
          vim.g.disable_autoformat = not vim.g.disable_autoformat
          vim.notify("Format on save " .. (vim.g.disable_autoformat and "disabled" or "enabled"))
        end,
        desc = "Toggle format on save",
      },
    },
    opts = {
      formatters_by_ft = {
        python = { "ruff_organize_imports", "ruff_format" },
        lua = { "stylua" },
        rust = { "rustfmt" },
        javascript = { "prettier" },
        javascriptreact = { "prettier" },
        typescript = { "prettier" },
        typescriptreact = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        yaml = { "prettier" },
        sh = { "shfmt" },
        bash = { "shfmt" },
      },
      -- Match the 2-space style used in this repo. append_args keeps conform's
      -- stdin flags and project-file lookup intact; CRLF is preserved by
      -- Neovim's fileformat, not by the formatter.
      formatters = {
        stylua = {
          append_args = { "--indent-type", "Spaces", "--indent-width", "2" },
        },
      },
      format_on_save = function(bufnr)
        if
          vim.g.disable_autoformat
          or vim.b[bufnr].disable_autoformat
          or vim.bo[bufnr].filetype:match("^markdown")
        then
          return nil
        end
        return { timeout_ms = 1000, lsp_format = "fallback" }
      end,
    },
  },

  -- Markdown rendering: pretty headings, tables, checkboxes in the buffer
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown", "markdown.mdx" },
    dependencies = {
      "nvim-treesitter/nvim-treesitter",
    },
    keys = {
      { "<leader>md", "<cmd>RenderMarkdown toggle<CR>", desc = "Toggle markdown rendering" },
    },
    opts = {},
  },

  -- Fuzzy finder for files, grep, buffers, and more
  {
    "nvim-telescope/telescope.nvim",
    branch = "master",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>ff", "<cmd>Telescope find_files<CR>", desc = "Find files" },
      { "<leader>fg", "<cmd>Telescope live_grep<CR>", desc = "Live grep" },
      { "<leader>fb", "<cmd>Telescope buffers<CR>", desc = "Find buffers" },
      { "<leader>fh", "<cmd>Telescope help_tags<CR>", desc = "Search help" },
      { "<leader>fd", "<cmd>Telescope diagnostics<CR>", desc = "Find diagnostics" },
      { "<leader>ft", "<cmd>TodoTelescope<CR>", desc = "Find TODOs" },
      { "<leader>fs", "<cmd>Telescope lsp_document_symbols<CR>", desc = "Document symbols" },
      { "<leader>fS", "<cmd>Telescope lsp_workspace_symbols<CR>", desc = "Workspace symbols" },
      { "<leader>/", "<cmd>Telescope current_buffer_fuzzy_find<CR>", desc = "Fuzzy search buffer" },
    },
    opts = {
      defaults = {
        -- Use fd for file finding (faster than the default find)
        find_command = { "fd", "--type", "f", "--strip-cwd-prefix" },
      },
    },
  },

  -- File tree sidebar
  {
    "nvim-neo-tree/neo-tree.nvim",
    branch = "v3.x",
    cmd = "Neotree",
    dependencies = {
      "nvim-lua/plenary.nvim",
      "nvim-tree/nvim-web-devicons",
      "MunifTanjim/nui.nvim",
    },
    keys = {
      { "<leader>e", "<cmd>Neotree toggle<CR>", desc = "Toggle file tree" },
      { "<leader>o", "<cmd>Neotree reveal<CR>", desc = "Reveal current file" },
    },
    opts = {
      close_if_last_window = true,
      filesystem = {
        follow_current_file = { enabled = true },
        use_libuv_file_watcher = true,
      },
      window = { width = 30 },
    },
  },

  -- Fast cursor movement: press s + 2 chars to jump anywhere on screen
  {
    "folke/flash.nvim",
    opts = {},
    keys = {
      { "s", mode = { "n", "x", "o" }, function() require("flash").jump() end, desc = "Flash jump" },
      { "S", mode = { "n", "x", "o" }, function() require("flash").treesitter() end, desc = "Flash treesitter select" },
    },
  },

  -- Highlight and search TODO/FIXME/HACK comments in code
  {
    "folke/todo-comments.nvim",
    event = "BufReadPost",
    dependencies = { "nvim-lua/plenary.nvim" },
    opts = {},
  },

  -- Popup keybinding cheat sheet: pause after <leader> to see available keys
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    config = function()
      local wk = require("which-key")
      wk.setup()
      -- Register group labels so the popup shows descriptive names
      wk.add({
        { "<leader>f", group = "find" },
        { "<leader>m", group = "markdown" },
        { "<leader>c", group = "code" },
        { "<leader>g", group = "git" },
        { "<leader>h", group = "git hunks" },
        { "<leader>u", group = "toggles" },
      })
    end,
  },

  -- Autocomplete engine (loads when entering insert mode)
  {
    "hrsh7th/nvim-cmp",
    event = "InsertEnter",
    dependencies = {
      "hrsh7th/cmp-nvim-lsp",
      "hrsh7th/cmp-buffer",
      "hrsh7th/cmp-path",
    },
    config = function()
      local cmp = require("cmp")
      cmp.setup({
        sources = cmp.config.sources({
          { name = "nvim_lsp" },
          { name = "buffer" },
          { name = "path" },
        }),
        -- preset.insert includes C-n/C-p to cycle, C-y to confirm, C-e to dismiss
        mapping = cmp.mapping.preset.insert({
          ["<C-Space>"] = cmp.mapping.complete(),
          ["<CR>"] = cmp.mapping.confirm({ select = false }),
        }),
      })
    end,
  },
})

-- LSP
-- ---

-- Wildcard capabilities: apply to every language server. Load cmp-nvim-lsp's
-- capabilities eagerly so clients attach with completion support; fall back to
-- base capabilities if plugins are still installing on first launch.
local capabilities = vim.lsp.protocol.make_client_capabilities()
local cmp_lsp_ok, cmp_lsp = pcall(require, "cmp_nvim_lsp")
if cmp_lsp_ok then
  capabilities = cmp_lsp.default_capabilities()
end
vim.lsp.config("*", { capabilities = capabilities })

-- Lua: treat this config as LuaJIT and expose the Neovim runtime.
vim.lsp.config("lua_ls", {
  on_init = function(client)
    -- Respect an existing .luarc.json instead of overriding its settings.
    if client.workspace_folders then
      local path = client.workspace_folders[1].name
      if
        path ~= vim.fn.stdpath("config")
        and (vim.uv.fs_stat(path .. "/.luarc.json") or vim.uv.fs_stat(path .. "/.luarc.jsonc"))
      then
        return
      end
    end
    client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua, {
      runtime = {
        version = "LuaJIT",
        path = { "lua/?.lua", "lua/?/init.lua" },
      },
      workspace = {
        checkThirdParty = false,
        -- VIMRUNTIME is enough for `vim.*` types; pulling all of rtp is slow.
        library = { vim.env.VIMRUNTIME },
      },
      diagnostics = { globals = { "vim" } },
      telemetry = { enable = false },
    })
  end,
  settings = { Lua = {} },
})

-- bash-language-server also covers zsh buffers (best-effort; shellcheck still applies)
vim.lsp.config("bashls", {
  filetypes = { "bash", "sh", "zsh" },
})

-- lspconfig defaults to pwsh; use Windows PowerShell too when that is what exists.
if powershell_shell then
  vim.lsp.config("powershell_es", { shell = powershell_shell })
end

-- Enable servers with plain executable commands. vim.lsp.enable silently skips
-- commands Mason has not installed yet, and mason-lspconfig re-enables them as
-- each install completes.
vim.lsp.enable({ "pyright", "ruff", "rust_analyzer", "lua_ls", "bashls" })

-- ts_ls has a function cmd, which vim.lsp.enable cannot validate; wait for Mason
-- to install typescript-language-server instead of spawning a failing client.
if vim.fn.executable("typescript-language-server") == 1 then
  vim.lsp.enable("ts_ls")
end

-- powershell_es is intentionally left to mason-lspconfig: its cmd is a function,
-- so it cannot be validated as missing and must wait for Mason's bundle install.

-- Buffer-local LSP keymaps; Neovim itself sets K (hover), grn/gra/grr/gri/grt/gO,
-- and [d/]d on attach.
vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = args.buf, desc = desc })
    end
    map("n", "gd", vim.lsp.buf.definition, "LSP go to definition")
    map("n", "gD", vim.lsp.buf.declaration, "LSP go to declaration")
    map("n", "gl", vim.diagnostic.open_float, "Show diagnostic")
  end,
  desc = "Set LSP keymaps on attach",
})

-- Fallback for a first launch where cmp-nvim-lsp was not yet requireable above.
-- Clients that already attached keep their original capabilities until restarted.
vim.api.nvim_create_autocmd("User", {
  pattern = "LazyLoad",
  callback = function(args)
    if args.data == "cmp-nvim-lsp" then
      vim.lsp.config("*", {
        capabilities = require("cmp_nvim_lsp").default_capabilities(),
      })
    end
  end,
  desc = "Update LSP capabilities when cmp loads",
})

-- Display
-- -------

-- Enable 24-bit RGB color in the terminal
vim.opt.termguicolors = true

-- Use Catppuccin Mocha color scheme (transparency handled by plugin opts above)
vim.cmd.colorscheme("catppuccin")

-- Show line numbers
vim.opt.number = true
vim.opt.relativenumber = false

-- Highlight the line the cursor is on
vim.opt.cursorline = true

-- Always show the sign column so the editor doesn't shift when diagnostics appear
vim.opt.signcolumn = "yes"

-- Keep some lines visible above/below the cursor when scrolling
local SCROLL_MARGIN = 8
vim.opt.scrolloff = SCROLL_MARGIN
vim.opt.sidescrolloff = SCROLL_MARGIN

-- Scroll horizontally a column at a time instead of jumping half a screen
vim.opt.sidescroll = 1

-- Diagnostics appearance
vim.diagnostic.config({
  severity_sort = true,
  virtual_text = { spacing = 2, prefix = "●" },
  float = { border = "rounded", source = true },
})

-- Indentation
-- -----------

local INDENT_WIDTH = 4
vim.opt.tabstop = INDENT_WIDTH
vim.opt.shiftwidth = INDENT_WIDTH
vim.opt.softtabstop = INDENT_WIDTH
vim.opt.expandtab = true
vim.opt.smartindent = true

-- Search
-- ------

-- Case-insensitive search unless the query contains uppercase letters
vim.opt.ignorecase = true
vim.opt.smartcase = true

-- Highlight all matches while searching, clear with :noh
vim.opt.hlsearch = true
vim.opt.incsearch = true

-- Splits
-- ------

-- New splits open to the right and below (more natural)
vim.opt.splitright = true
vim.opt.splitbelow = true

-- Files and undo
-- --------------

-- Persist undo history across sessions
vim.opt.undofile = true

-- Disable swap files (saves are frequent enough, and swap causes nuisances)
vim.opt.swapfile = false

-- Faster update time for CursorHold events and swap writes
local UPDATE_DELAY_MS = 250
vim.opt.updatetime = UPDATE_DELAY_MS

-- Interaction
-- -----------

-- Enable mouse only for scroll wheel support
vim.opt.mouse = "a"

-- Disable all mouse actions except the scroll wheel
local mouse_events = {
  "<LeftMouse>", "<LeftDrag>", "<LeftRelease>",
  "<2-LeftMouse>", "<3-LeftMouse>", "<4-LeftMouse>",
  "<RightMouse>", "<RightDrag>", "<RightRelease>",
  "<2-RightMouse>",
  "<MiddleMouse>", "<MiddleDrag>", "<MiddleRelease>",
  "<2-MiddleMouse>",
}
for _, event in ipairs(mouse_events) do
  vim.keymap.set({"n", "v", "i", "c"}, event, "", { noremap = true })
end

-- Remove the right-click popup menu entirely
vim.cmd([[aunmenu PopUp]])
vim.cmd([[autocmd! nvim.popupmenu]])

-- VS Code-like scrolling: scroll wheel moves the viewport, hjkl moves the cursor
local SCROLL_SPEED = 3
vim.keymap.set({"n", "v", "i"}, "<ScrollWheelUp>",   SCROLL_SPEED .. "<C-y>", { noremap = true, desc = "Scroll viewport up" })
vim.keymap.set({"n", "v", "i"}, "<ScrollWheelDown>", SCROLL_SPEED .. "<C-e>", { noremap = true, desc = "Scroll viewport down" })
vim.keymap.set({"n", "v", "i"}, "<ScrollWheelLeft>",  SCROLL_SPEED .. "zh", { noremap = true, desc = "Scroll viewport left" })
vim.keymap.set({"n", "v", "i"}, "<ScrollWheelRight>", SCROLL_SPEED .. "zl", { noremap = true, desc = "Scroll viewport right" })

-- Smooth sub-line scrolling on wrapped lines (Neovim 0.10+)
vim.opt.smoothscroll = true

-- Use the system clipboard for yank/paste
vim.opt.clipboard = "unnamedplus"

-- Show matching bracket briefly when inserting one
vim.opt.showmatch = true

-- Ignore Shift+F15 (external keep-alive script sends this periodically)
vim.keymap.set({"n", "v", "i", "c", "t"}, "<S-F15>", "", { noremap = true })

-- Wrapping and formatting
-- -----------------------

-- Don't wrap long lines by default
vim.opt.wrap = false

-- When wrap is enabled (e.g. for prose), break at word boundaries
vim.opt.linebreak = true

-- Whitespace visibility: show tabs and trailing spaces
vim.opt.list = true
vim.opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

-- Treesitter / Markdown
-- ---------------------

-- nvim-treesitter handles syntax highlighting for all configured languages.
-- This autocmd just enables soft wrap for markdown since that's a display
-- preference, not something treesitter manages.
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "markdown", "markdown.mdx" },
  callback = function(args)
    vim.schedule(function()
      for _, win in ipairs(vim.fn.win_findbuf(args.buf)) do
        vim.api.nvim_set_option_value("wrap", true, { win = win })
      end
    end)
  end,
  desc = "Enable soft wrap for markdown files",
})

-- Match the 2-space style used by the repo's shell scripts. Conform's shfmt
-- formatter reads shiftwidth for these filetypes.
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "sh", "bash", "zsh" },
  callback = function()
    vim.opt_local.shiftwidth = 2
    vim.opt_local.softtabstop = 2
    vim.opt_local.expandtab = true
  end,
  desc = "Use 2-space indentation for shell files",
})

-- Quality-of-life autocommands
-- ----------------------------

-- Briefly flash yanked text so you can see what was copied
local YANK_HIGHLIGHT_MS = 200
vim.api.nvim_create_autocmd("TextYankPost", {
  callback = function()
    vim.highlight.on_yank({ timeout = YANK_HIGHLIGHT_MS })
  end,
  desc = "Highlight yanked text",
})

-- Restore cursor position when reopening a file
vim.api.nvim_create_autocmd("BufReadPost", {
  callback = function(args)
    local mark = vim.api.nvim_buf_get_mark(args.buf, '"')
    local line_count = vim.api.nvim_buf_line_count(args.buf)
    if mark[1] > 0 and mark[1] <= line_count then
      vim.api.nvim_win_set_cursor(0, mark)
    end
  end,
  desc = "Jump to last cursor position on file open",
})

-- Strip trailing whitespace before saving
vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function()
    local view = vim.fn.winsaveview()
    vim.cmd([[silent! %s/\s\+$//e]])
    vim.fn.winrestview(view)
  end,
  desc = "Remove trailing whitespace on save",
})
