# Vim + AI Cheatsheet

## CodeCompanion (Claude API) + Code Review Workflow

`<leader>` is **Space** in this config.

`nvf`'s defaults differ. See [§6](#6-surround-nvim-surround) and
[§3](#3-visual-selection-the-gateway-to-ai):

- **Surround is `gz`-prefixed, not `ys`/`cs`/`ds`.** nvf ships an alternative
  keybind set that avoids clashing with nvim-leap.
- **There are no `vaf`/`vif` function textobjects.**
  `vim.treesitter.textobjects` is not enabled; node-wise selection (`van`/`vin`)
  does the same job.

---

## 1. CodeCompanion Commands

| Command                      | What it does                               |
| ---------------------------- | ------------------------------------------ |
| `:CodeCompanionChat`         | Open a chat buffer with Claude             |
| `:CodeCompanion <prompt>`    | Inline AI edit on current buffer/selection |
| `:CodeCompanionActions`      | Open action palette (explain, review, ...) |
| `:CodeCompanionCmd <prompt>` | Run a command via AI                       |

### Inline mode keys (after `:CodeCompanion` on a selection)

| Key  | Action        |
| ---- | ------------- |
| `ga` | Accept change |
| `gr` | Reject change |

---

## 2. AI-Assisted Code Review Workflow

### Review a function

```
1.  van then an               Select the function node, widening as needed
    -- or --
    V then j/k                Just select the lines
2.  :CodeCompanionActions     Pick "Review" from the palette
    -- or --
    :CodeCompanion review this for bugs, edge cases, and idiomatic style
```

### Explain unfamiliar code

```
1.  vin                       Select inner node (e.g. a function body)
2.  :CodeCompanion explain this code step by step
```

### Refactor a block

```
1.  V then j/k to select lines
2.  :CodeCompanion refactor: extract a helper function
```

### Review a git diff

```
1.  :Gdiffsplit                Open side-by-side diff (fugitive)
2.  ]c / [c                    Jump between changed hunks
3.  Select changed code with V
4.  :CodeCompanion review this change for correctness
```

### Chat about architecture

```
1.  :CodeCompanionChat
2.  Type: "I'm working on a Zig allocator. How should I handle..."
3.  Use @buf to reference the current buffer in chat
4.  Use #buf to add a buffer as context
```

---

## 3. Visual Selection (the gateway to AI)

You need to select code before sending it to CodeCompanion.

| Keys     | Selects                                |
| -------- | -------------------------------------- |
| `v`      | Character-wise (start selecting)       |
| `V`      | Line-wise (whole lines)                |
| `Ctrl-v` | Block/column selection                 |
| `van`    | Parent (outer) treesitter node         |
| `vin`    | Child (inner) treesitter node          |
| `vi{`    | Inside braces                          |
| `vi(`    | Inside parentheses                     |
| `vi"`    | Inside double quotes                   |
| `vip`    | Inner paragraph (blank-line delimited) |

### Growing a selection to a whole function

There are no `vaf`/`vif` function textobjects here —
`vim.treesitter.textobjects` is off, so nvim-treesitter's node-wise selection is
what's available:

| Keys        | Action                                   |
| ----------- | ---------------------------------------- |
| `van`       | Select the node under the cursor (outer) |
| `an`        | Repeat to widen to the next parent node  |
| `in`        | Narrow to the child node                 |
| `]n` / `[n` | Next / previous node                     |
| `]N` / `[N` | Next / previous _sibling_ node           |

So "select this whole function" is `van`, then `an` a few more times until the
signature is included. `V` plus `j`/`k` is often faster and is what the
workflows below use.

To get real `vaf`/`vif`, enable the textobjects module in `vim.nix`:

```nix
vim.treesitter.textobjects = {
  enable = true;
  setupOpts.select = {
    enable = true;
    lookahead = true;
    keymaps = {
      "af" = "@function.outer";
      "if" = "@function.inner";
      "ac" = "@class.outer";
      "ic" = "@class.inner";
    };
  };
};
```

After selecting, type `:` to enter command mode (shows `:'<,'>`) then type your
CodeCompanion command.

---

## 4. Essential Motions for Code Navigation

### Moving around

| Keys       | Motion                                 |
| ---------- | -------------------------------------- |
| `w` / `b`  | Next / previous word                   |
| `e`        | End of word                            |
| `0` / `$`  | Start / end of line                    |
| `^`        | First non-blank character              |
| `gg` / `G` | Top / bottom of file                   |
| `{` / `}`  | Previous / next blank line (paragraph) |
| `%`        | Matching bracket/paren                 |
| `f<char>`  | Jump to next <char> on line            |
| `t<char>`  | Jump to just before <char> on line     |
| `;` / `,`  | Repeat / reverse last f/t              |

### Code-aware (treesitter + LSP)

LSP actions live under `<leader>l`. Neovim 0.12 also ships its own `gr`-prefixed
defaults, so most things have two bindings — both are listed.

| Keys                          | Action                            | Provided by  |
| ----------------------------- | --------------------------------- | ------------ |
| `<leader>lgd`                 | Go to definition                  | nvf          |
| `<leader>lgD`                 | Go to declaration                 | nvf          |
| `<leader>lgt` / `grt`         | Go to type definition             | nvf / Neovim |
| `<leader>lgi` / `gri`         | List implementations              | nvf / Neovim |
| `<leader>lgr` / `grr`         | List references                   | nvf / Neovim |
| `<leader>lh`                  | Hover docs                        | nvf          |
| `<leader>ls`                  | Signature help                    | nvf          |
| `<leader>ln` / `grn`          | Rename symbol                     | nvf / Neovim |
| `<leader>la` / `gra`          | Code action                       | nvf / Neovim |
| `<leader>lf`                  | Format buffer                     | nvf          |
| `<leader>lS` / `gO`           | Document symbols                  | nvf / Neovim |
| `<leader>le`                  | Open diagnostic float             | nvf          |
| `<leader>lgn` / `<leader>lgp` | Next / previous diagnostic        | nvf          |
| `]d` / `[d`                   | Next / previous diagnostic        | Neovim       |
| `]D` / `[D`                   | Last / first diagnostic in buffer | Neovim       |
| `<C-W>d`                      | Show diagnostics under the cursor | Neovim       |
| `grx`                         | Run codelens                      | Neovim       |

**`K` is not hover here** — it is unmapped and falls through to
`keywordprg=:Man`. Use `<leader>lh`.

Plain `gd`, `gD`, `gr` and `gi` are _not_ LSP bindings. `gd`/`gD` are Vim's
builtin local/global declaration search (textual, function-scoped), `gi` is
"resume insert at last position", and `gr` is only a prefix for the `gr*` maps
above. They work, they're just not what you want for navigation.

### Plain motions (builtin, no plugin involved)

| Keys        | Motion                                                      |
| ----------- | ----------------------------------------------------------- |
| `]m` / `[m` | Next / previous method start (`{}`-based, good for Java)    |
| `]]` / `[[` | Next / previous section — a `{` in column 1, not a function |
| `%`         | Matching bracket (matchit extends this to keywords)         |
| `[%` / `]%` | Start / end of the enclosing block                          |
| `Ctrl-o`    | Jump back (after a jump)                                    |
| `Ctrl-i`    | Jump forward                                                |

---

## 5. Editing Verbs + Text Objects

Vim editing = **verb** + **target**

### Verbs

| Key | Verb   | Example                      |
| --- | ------ | ---------------------------- |
| `d` | Delete | `dan` = delete node          |
| `c` | Change | `ci"` = change inside quotes |
| `y` | Yank   | `yin` = copy inner node      |
| `v` | Visual | `van` = select node          |
| `>` | Indent | `>an` = indent node          |
| `<` | Dedent | `<an` = dedent node          |

### Text objects (targets)

| Object | Meaning               | Use case                      |
| ------ | --------------------- | ----------------------------- |
| `iw`   | inner word            | rename a variable: `ciw`      |
| `aw`   | a word (with space)   | delete word + space: `daw`    |
| `i"`   | inside quotes         | change string content: `ci"`  |
| `a"`   | around quotes         | delete string + quotes: `da"` |
| `i{`   | inside braces         | change block body: `ci{`      |
| `i(`   | inside parens         | change arguments: `ci(`       |
| `ip`   | inner paragraph       | reflow a block: `vip`         |
| `an`   | outer treesitter node | select a syntax node: `van`   |
| `in`   | inner treesitter node | select its body: `vin`        |
| `gc`   | comment               | delete a comment block: `dgc` |

`if`/`af`/`ic`/`ac` are **not** available — see
[§3](#3-visual-selection-the-gateway-to-ai).

---

## 6. Surround (nvim-surround)

> **These are not upstream nvim-surround's keys.** nvf defaults to a vendored
> keybind set that avoids conflicting with nvim-leap, so the familiar
> `ys`/`cs`/`ds`/`S` do nothing. Everything is `gz`-prefixed.

| Action                     | Keys            | Example                      |
| -------------------------- | --------------- | ---------------------------- |
| Add surround               | `gz<motion><c>` | `gziw"` = wrap word in `"`   |
| Add around whole line      | `gZ<char>`      | `gZ"` = wrap line in `"`     |
| Add, line-wise             | `gzz`           | puts delimiters on own lines |
| Add around line, line-wise | `gZZ`           |                              |
| Change surround            | `gzr<old><new>` | `gzr"'` = change `"` to `'`  |
| Change, line-wise          | `gZR`           |                              |
| Delete surround            | `gzd<char>`     | `gzd(` = remove parens       |
| Visual surround            | `gz<char>`      | Select, `gz{` = wrap in `{}` |
| Visual, line-wise          | `gZ<char>`      |                              |
| Insert-mode surround       | `<C-g>z`        | and `<C-g>Z` for line-wise   |

### Common patterns

```
gziw"      word -> "word"
gziw(      word -> ( word )       (with spaces)
gziw)      word -> (word)         (no spaces)
gz$"       cursor to end of line -> wrap in "
gZ"        entire line -> wrap in "
gzr([      ( x ) -> [ x ]
gzd{       { x } -> x
```

To use the upstream keys instead, set `vim.vendoredKeymaps.enable = false` (this
also moves other plugins' binds), or override just this plugin with
`vim.utility.surround.useVendoredKeybindings = false`.

---

## 7. Git + Code Review (fugitive + gitsigns)

### Fugitive

| Command              | What it does                 |
| -------------------- | ---------------------------- |
| `:Git`               | Git status (interactive)     |
| `:Git diff`          | Show diff                    |
| `:Gdiffsplit`        | Side-by-side diff of file    |
| `:Git log --oneline` | Commit log                   |
| `:Git blame`         | Inline blame                 |
| `:Gread`             | Revert buffer to git version |

### Gitsigns (hunk navigation)

| Keys         | What it does                                  |
| ------------ | --------------------------------------------- |
| `]c` / `[c`  | Next / previous changed hunk                  |
| `<leader>hs` | Stage hunk (also works on a visual selection) |
| `<leader>hS` | Stage buffer                                  |
| `<leader>hu` | Undo stage hunk                               |
| `<leader>hr` | Reset hunk (also visual)                      |
| `<leader>hR` | Reset buffer                                  |
| `<leader>hP` | Preview hunk                                  |
| `<leader>hb` | Blame line                                    |
| `<leader>hd` | Diff this file                                |
| `<leader>hD` | Diff project                                  |
| `<leader>tb` | Toggle line blame                             |
| `<leader>td` | Toggle deleted                                |

---

## 8. Telescope (fuzzy finder)

| Keys           | What it does             | Command equivalent                 |
| -------------- | ------------------------ | ---------------------------------- |
| `<leader>ff`   | Find file by name        | `:Telescope find_files`            |
| `<leader>fg`   | Search text across files | `:Telescope live_grep`             |
| `<leader>fb`   | Open buffers             | `:Telescope buffers`               |
| `<leader>fh`   | Help tags                | `:Telescope help_tags`             |
| `<leader>fr`   | Resume previous search   | `:Telescope resume`                |
| `<leader>fs`   | Treesitter symbols       | `:Telescope treesitter`            |
| `<leader>flr`  | LSP references           | `:Telescope lsp_references`        |
| `<leader>flD`  | LSP definitions          | `:Telescope lsp_definitions`       |
| `<leader>fli`  | LSP implementations      | `:Telescope lsp_implementations`   |
| `<leader>flt`  | LSP type definitions     | `:Telescope lsp_type_definitions`  |
| `<leader>fld`  | All warnings/errors      | `:Telescope diagnostics`           |
| `<leader>flsb` | Document symbols         | `:Telescope lsp_document_symbols`  |
| `<leader>flsw` | Workspace symbols        | `:Telescope lsp_workspace_symbols` |
| `<leader>fvs`  | Changed files            | `:Telescope git_status`            |
| `<leader>fvcw` | Browse commits           | `:Telescope git_commits`           |
| `<leader>fvcb` | Commits for this buffer  | `:Telescope git_bcommits`          |
| `<leader>fvb`  | Git branches             | `:Telescope git_branches`          |
| `<leader>fvf`  | Git-tracked files        | `:Telescope git_files`             |
| `<leader>fvx`  | Git stash                | `:Telescope git_stash`             |

Inside Telescope: `Ctrl-j`/`Ctrl-k` to navigate, `Enter` to select, `Ctrl-v` for
vsplit.

---

## 9. Trouble (diagnostics panel)

| Keys          | What it does             | Command equivalent        |
| ------------- | ------------------------ | ------------------------- |
| `<leader>ld`  | Document diagnostics     | `:Trouble diagnostics`    |
| `<leader>lwd` | Workspace diagnostics    | `:Trouble diagnostics`    |
| `<leader>lr`  | LSP references panel     | `:Trouble lsp_references` |
| `<leader>xs`  | Symbols outline          | `:Trouble symbols`        |
| `<leader>xq`  | Quickfix list            | `:Trouble qflist`         |
| `<leader>xl`  | Location list            | `:Trouble loclist`        |
| `]d` / `[d`   | Jump between diagnostics | —                         |

---

## 10. Quick Reference Combos

### "Review this PR diff with AI"

```
:Git diff main             see what changed
:Gdiffsplit                side-by-side for current file
]c                         jump to next hunk
V (select hunk)
:CodeCompanion review this change
```

### "Refactor a Zig function"

```
van                        select the node under the cursor
an                         widen until the whole function is selected
:CodeCompanion refactor: simplify error handling
ga                         accept / gr reject
```

### "Understand Go interface"

```
<leader>lgd                go to definition (LSP)
van then an                widen to the whole type
:CodeCompanion explain this interface and its contracts
```

### "Fix Java boilerplate"

```
vin                        select the inner node (method body)
:CodeCompanion modernize this to use streams/records where appropriate
```

### "Wrap return value in error union (Zig)"

```
f!                         jump to ! on the line
gziw)                      wrap the error in parens
```
