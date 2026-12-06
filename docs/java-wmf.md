# Java in Vim (WMF conventions)

Neovim's Java setup, wired to the Wikimedia JVM build conventions so that what
the editor shows matches what `mvn` enforces in CI.

Configured in [`modules/configuration/nixos/java-wmf/`](../modules/configuration/nixos/java-wmf),
imported by [`vim.nix`](../modules/configuration/nixos/vim.nix). The module's
`default.nix` carries the full rationale inline; this doc is the day-to-day view.

---

## 1. The short version

| Concern | Tool | When it runs |
|---------|------|--------------|
| Layout / formatting | `google-java-format` + `reindent.awk`, via conform | On demand (`<leader>lf`) |
| Naming, imports, complexity | `checkstyle` 10.16.0, via nvim-lint | On every `:w` |
| Completion, navigation, refactors | `jdtls` | Live |
| Import grouping | `jdtls` organize-imports | On demand (`<leader>la`) |

Three deliberate choices worth knowing up front:

- **Java does not format on save by default.** `google-java-format` pays ~1s of
  JVM startup, so it is explicit-format-only until you opt in with `<leader>ltj`.
- **Imports are not auto-sorted.** Formatting leaves them alone; grouping is an
  explicit action. See [§4](#4-imports).
- **checkstyle is the real gate**, not the formatter. Formatting fixes layout;
  everything else shows up as a diagnostic.

---

## 2. Keybindings

nvf puts LSP mappings under `<leader>l`.

| Keys | What it does |
|------|--------------|
| `<leader>lf` | Format buffer — conform first, falling back to the LSP |
| `<leader>ltj` | Toggle format-on-save **for Java** (off at startup, session-wide) |
| `<leader>ltf` | nvf's own format-on-save toggle (buffer-local, all filetypes) |
| `<leader>la` | Code action — this is how you organize imports |
| `<leader>le` | Open diagnostic float (read a checkstyle message in full) |
| `]d` / `[d` | Next / previous diagnostic (Neovim default) |
| `<leader>lgn` / `<leader>lgp` | Next / previous diagnostic (nvf) |
| `<leader>lh` | Hover docs |
| `<leader>ln` | Rename symbol |
| `<leader>lgd` / `<leader>lgr` | Go to definition / list references |
| `<leader>ld` / `<leader>lwd` | Document / workspace diagnostics in a Trouble panel |

`<leader>lf` is rebound by this module. nvf binds it straight to
`vim.lsp.buf.format`, which formats nothing for Java now that jdtls' formatter is
off — it would just report that no server can format the buffer. The replacement
goes through conform first and allows 5s instead of conform's 1s default, for the
JVM startup.

### Format on save

`<leader>ltj` flips `vim.g.wmf_java_format_on_save` for the session and notifies
you of the new state. It's session-global rather than buffer-local, so it applies
to every Java buffer at once.

When on, Java formats **asynchronously** after the write (`BufWritePost`), not
before it — the buffer updates a moment after `:w` returns. Synchronous
formatting is skipped for Java regardless of the toggle, since a ~1s freeze on
every write is not worth it.

To turn off format-on-save for *every* filetype instead, set
`vim.lsp.formatOnSave = false` in `vim.nix`; nothing in `java-wmf` needs to
change.

---

## 3. What the formatter actually does

`wmf-java-format` is a two-stage pipe:

```
google-java-format --skip-sorting-imports  |  awk -f reindent.awk
```

This reproduces the spotless `<java>` block in `wmf-jvm-parent-pom`:

| spotless step | Reproduced by |
|---------------|---------------|
| `googleJavaFormat`, style `GOOGLE` | `google-java-format` |
| `indent` → tabs, 2 spaces/tab | `reindent.awk` |
| `indent` → spaces, 4 spaces/tab | `reindent.awk` |
| `removeUnusedImports` | `google-java-format` (does this anyway) |
| `importOrder java,javax,org,com,` | **not** the formatter — see [§4](#4-imports) |

The two `indent` steps are a trick to get 4-space indentation out of
`google-java-format`, which only ever emits 2: fold leading whitespace into tabs
at 2 spaces/tab, then unfold back to spaces at 4. Net effect is indent 2 →
indent 4, continuation 4 → continuation 8. `reindent.awk` does that half, and
carries the odd remainder through so the single-space alignment of javadoc
continuation lines (` *`) survives.

> **This is not the same as `google-java-format --aosp`.** AOSP wraps lines
> knowing the indent is 4. The WMF pipeline wraps at 100 columns with 2-space
> indentation and *only then* doubles it, so wrap points differ on deeply nested
> code.

### Buffer settings

Set on `FileType java`:

| Setting | Value | Why |
|---------|-------|-----|
| `expandtab`, `tabstop`/`softtabstop`/`shiftwidth` | 4 | The pipeline emits 4 spaces, never tabs |
| `textwidth` | 0 | Don't hard-wrap; the formatter decides where lines break |
| `colorcolumn` | 101, 161 | 101 = google-java-format's 100-column wrap target; 161 = where checkstyle `LineLength` (max 160) starts erroring |

---

## 4. Imports

Formatting deliberately runs with `--skip-sorting-imports`. spotless re-groups
imports with its `importOrder` step, and silently getting that wrong on every
save would churn imports into checkstyle `ImportOrder` violations. So grouping is
an explicit action instead, and the checkstyle linter verifies the result.

To organize imports, use the code action:

```
<leader>la    then pick "Organize imports"
```

or bind/run it directly:

```vim
:lua vim.lsp.buf.code_action({context = {only = {"source.organizeImports"}}, apply = true})
```

jdtls is configured with the same group order that spotless and checkstyle use —
static first, then `java`, `javax`, `org`, `com`, then everything else — and with
star thresholds at 999 so it never collapses imports to a wildcard (checkstyle
`AvoidStarImport`).

Unused imports are dropped by the formatter, which matches both spotless's
`removeUnusedImports` and checkstyle's `UnusedImports`.

---

## 5. checkstyle diagnostics

checkstyle runs as an nvim-lint linter on `BufWritePost` — it reads the file from
disk, so diagnostics follow `:w` rather than every keystroke. Results land in the
buffer as ordinary diagnostics — read them with `<leader>le`, step through them
with `]d`/`[d` or `<leader>lgn`/`<leader>lgp`, or list them with `<leader>ld`.

The config is `checkstyle.xml` with a `SuppressionFilter` spliced in pointing at
`suppressions.xml`. CI passes suppressions through maven-checkstyle-plugin's
`<suppressionsLocation>`, but the checkstyle CLI has no equivalent flag — without
the splice, every JUnit test method would be flagged for `MethodName`.

What it enforces, roughly:

- **Formatting** the formatter can't guarantee — `Indentation`, paren/whitespace
  padding, curly placement, `NewlineAtEndOfFile`, no trailing whitespace
- **Naming** — the full `*Name` family; `AbbreviationAsWordInName`; type
  parameters must match `^[A-Z][A-Z0-9]*(_[A-Z0-9]+)*$`
- **Imports** — `AvoidStarImport`, `UnusedImports`, `RedundantImport`,
  `ImportOrder` (static on top, groups `java`/`javax`/`org`/`com`/rest,
  separated)
- **Correctness** — `EqualsHashCode`, `CovariantEquals`, `StringLiteralEquality`,
  `FallThrough`, `MissingSwitchDefault`, `InnerAssignment`, `IllegalCatch`,
  `IllegalThrows`
- **Complexity** — `CyclomaticComplexity`, `NPathComplexity`,
  `ClassFanOutComplexity` (max 25)
- `LineLength` max 160

Suppressed in test sources (`*Test.java`, `*Tests.java`, `*TestCase.java`,
`IT*.java`, `*IT.java`, `*ITCase.java`, `Test*.java`): `MethodName` and
`ConstantName`.

To suppress something in place, `@SuppressWarnings` works —
`SuppressWarningsFilter` and `SuppressWarningsHolder` are both enabled:

```java
@SuppressWarnings("checkstyle:classfanoutcomplexity")
```

---

## 6. Versions and upstream

Two repos under https://gitlab.wikimedia.org/repos/maven/ define the conventions:

| Upstream | Supplies |
|----------|----------|
| `wmf-maven-tool-configs` | `checkstyle.xml`, `suppressions.xml` — vendored byte-identical next to `default.nix`, so an update is a plain diff |
| `wmf-jvm-parent-pom` (`pom.xml`) | *How* those get applied: the checkstyle version and the spotless pipeline. Anything in `default.nix` that looks like a magic number comes from here |

The vendored paths upstream are:

```
src/main/resources/org/wikimedia/build/tools/checkstyle/{checkstyle,suppressions}.xml
```

### checkstyle is pinned to 10.16.0

Matching the pom matters. nixpkgs ships 14.0.0, which removed modules the WMF
config still uses (`JavadocStyle`), so the packaged checkstyle refuses to even
load the config. nixpkgs also builds checkstyle from source via Maven with a
version-specific patch, so overriding its version isn't practical — the module
fetches the upstream release fat jar instead.

To bump it, change `version` in `default.nix` and update the `hash`:

```
nix store prefetch-file --json \
  https://github.com/checkstyle/checkstyle/releases/download/checkstyle-<V>/checkstyle-<V>-all.jar
```

### Known drift: google-java-format

The pom pins **1.33.0**; nixpkgs ships **1.35.0**. Minor releases do occasionally
change wrapping, so a file formatted here can in principle still come back dirty
from `mvn spotless:check`. Pinning 1.33.0 would mean hand-rolling the derivation,
and the checkstyle linter is the real gate, so this is left tracking nixpkgs.
Worth revisiting if a diff ever actually shows up.

---

## 7. Troubleshooting

**`<leader>lf` does nothing / "no client supports formatting".**
jdtls' formatter is intentionally disabled (`format.enabled = false`), so the
LSP fallback has nothing to offer. The conform path should handle it — check
`:ConformInfo` for whether `wmf-java` is registered for the buffer.

**No checkstyle diagnostics at all.**
They only appear after a write. If a `:w` still produces nothing, run
`:lua require("lint").try_lint()` and check `:mes`. Note the module ships a
parser wrapper around a real nvim-lint bug: nvim-lint appends the buffer's
absolute path, checkstyle echoes it back in SARIF as a bare path rather than a
`file://` URI, and `for_sarif` then joins it onto the linter's cwd — producing
`/proj/proj/src/Foo.java`, a bufnr that matches nothing, and an empty diagnostic
list. The wrapper re-runs it with `/` as the base to make the join a no-op.

**Buffer reformats itself a moment after every save, and I didn't ask for that.**
`<leader>ltj` is on for this session. Press it again.

**Formatting fights jdtls while I type.**
Shouldn't happen — `format.onType.enabled = false`. If it does, something is
re-enabling jdtls' formatter; check for a project-local `.jdtls` or workspace
setting overriding it.

**Imports keep tripping `ImportOrder`.**
Run organize-imports (`<leader>la`) — formatting won't fix import grouping by
design. See [§4](#4-imports).

---

## See also

- [`vim-ai-cheatsheet.md`](vim-ai-cheatsheet.md) — motions, text objects, and the
  CodeCompanion workflow
- [`java-wmf/default.nix`](../modules/configuration/nixos/java-wmf/default.nix) —
  the authoritative rationale, commented inline
