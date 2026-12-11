{
  config,
  lib,
  pkgs,
  ...
}: {
  imports = [
    # Java: jdtls plus the WMF checkstyle/spotless conventions.
    ./java-wmf
  ];

  programs.neovim.enable = true;
  programs.nvf = {
    enable = true;
    settings = {
      vim.viAlias = true;
      vim.vimAlias = true;
      vim.statusline.lualine.enable = true;
      vim.autocomplete.nvim-cmp.enable = true;

      vim.lsp = {
        enable = true;
        formatOnSave = true;
        lspkind.enable = false;
        lightbulb.enable = true;
        lspsaga.enable = false;
        trouble.enable = true;
        lspSignature.enable = true;
        # Resolve zls from PATH at runtime instead of the store path nvf's zls
        # preset bakes in, so a project's direnv devshell supplies a zls
        # matching its zig. mkForce because the preset defines cmd itself.
        # Tradeoff: no zig LSP outside a devshell.
        servers.zls.cmd = lib.mkForce ["zls"];

        # completion and validation for .gitlab-ci.yml
        presets.gitlab-ci-ls.enable = true;
      };

      vim.languages = {
        enableFormat = true;
        enableTreesitter = true;
        enableExtraDiagnostics = true;

        nix.enable = true;
        markdown.enable = true;

        bash.enable = true;
        clang.enable = true;
        cmake.enable = true;
        css.enable = true;
        html.enable = true;
        json.enable = true;
        sql.enable = true;
        # jdtls; style enforcement is configured in ./java-wmf
        java.enable = true;
        typescript.enable = true;
        go.enable = true;
        lua.enable = true;
        zig.enable = true;
        python.enable = true;
        rust = {
          enable = true;
          extensions.crates-nvim.enable = true;
        };
        toml.enable = true;
        xml.enable = true;

        assembly.enable = true;
        scala.enable = true;
        glsl.enable = true;
        ocaml.enable = true;
        just.enable = true;
        make.enable = true;
        jinja.enable = true;
        jq.enable = true;
      };

      # AI assistant: codecompanion with Claude API
      # Requires ANTHROPIC_API_KEY env var to be set
      # Usage:
      #   :CodeCompanionChat        - open chat buffer
      #   :CodeCompanion <prompt>   - inline edit on selection
      #   :CodeCompanionActions     - action palette (explain, review, refactor, etc.)
      #
      # In inline mode:
      #   ga  - accept the AI's change
      #   gr  - reject the AI's change
      vim.assistant.codecompanion-nvim = {
        enable = true;
        setupOpts = {
          strategies = {
            chat = {
              adapter = "anthropic";
            };
            inline = {
              adapter = "anthropic";
            };
          };
          display = {
            chat = {
              show_token_count = true;
              show_references = true;
            };
            diff = {
              enabled = true;
              provider = "inline";
            };
          };
        };
      };

      vim.snippets.luasnip.enable = true;

      # surround: quickly add/change/delete surrounding chars.
      # Note nvf defaults to its vendored keybinds (vim.vendoredKeymaps.enable),
      # which avoid clashing with nvim-leap, so these are gz-prefixed rather
      # than upstream's ys/cs/ds/S:
      #   gziw"  - surround inner word with "
      #   gZ"    - surround the whole line with "
      #   gzr"'  - change surrounding " to '
      #   gzd"   - delete surrounding "
      #   gz" (visual mode) - surround selection with "
      vim.utility.surround.enable = true;

      vim.autopairs.nvim-autopairs.enable = true;
      vim.comments.comment-nvim.enable = true;

      vim.filetree.nvimTree.enable = true;

      vim.tabline.nvimBufferline.enable = true;

      vim.visuals = {
        nvim-cursorline.enable = true;
        indent-blankline.enable = true;
        rainbow-delimiters.enable = true;
      };

      vim.git = {
        vim-fugitive.enable = true;
        gitsigns = {
          enable = true;
          codeActions.enable = true;
        };

        # Review GitHub PRs, issues and discussions in a buffer.
        # Shells out to the gh CLI, so gh must be on PATH.
        # Picker resolves to telescope, since it is enabled below.
        # Usage:
        #   <leader>op - list pull requests
        #   <leader>oi - list issues
        #   <leader>od - list discussions
        #   <leader>ol - list notifications
        #   <leader>os - search this repo
        #   :Octo review start / :Octo review submit - review a PR
        octo-nvim.enable = true;

        # yank or open a permalink to the current line on the remote host
        gitlinker-nvim.enable = true;
      };

      # side-by-side diff review; pairs with octo for whole-PR diffs
      #   :DiffviewOpen <rev>  - review a range
      #   :DiffviewFileHistory - history of the current file
      vim.utility.diffview-nvim.enable = true;

      vim.telescope = {
        enable = true;
      };

      vim.terminal.toggleterm = {
        enable = true;
        lazygit.enable = true;
      };
    };
  };
}
