# Java tooling for vim, wired to the Wikimedia JVM build conventions.
#
# Two upstream repos define those conventions:
#
#   repos/maven/wmf-maven-tool-configs
#     src/main/resources/org/wikimedia/build/tools/checkstyle/{checkstyle,suppressions}.xml
#     -> vendored next to this file, byte-identical to upstream so updates
#        are a plain diff.
#
#   repos/maven/wmf-jvm-parent-pom (pom.xml)
#     -> says *how* those configs are applied: which checkstyle version, and
#        the spotless pipeline that actually formats Java. Everything below
#        that looks like a magic number comes from there.
#
# Both live at https://gitlab.wikimedia.org/repos/maven/.
#
# Note: `lib` is deliberately not taken as a module argument here. The only
# `lib` in this file is nvf's extended one, bound by the settings module
# function below.
{pkgs, ...}: let
  # wmf-jvm-parent-pom pins maven-checkstyle-plugin to checkstyle 10.16.0.
  # Matching that matters: nixpkgs ships 14.0.0, which removed modules the
  # WMF config still uses (JavadocStyle), so the shipped checkstyle refuses
  # to even load it. nixpkgs' checkstyle builds from source via Maven and
  # carries a version-specific patch, so fetch the release fat jar instead
  # of trying to override it.
  checkstyle = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "checkstyle";
    version = "10.16.0";

    src = pkgs.fetchurl {
      url = "https://github.com/checkstyle/checkstyle/releases/download/checkstyle-${finalAttrs.version}/checkstyle-${finalAttrs.version}-all.jar";
      hash = "sha256-0Hmg7WnLAGy9YOipW7Oe6KQDxRiRqZ5eI3bKQGU0aQQ=";
    };

    dontUnpack = true;
    nativeBuildInputs = [pkgs.makeBinaryWrapper];

    installPhase = ''
      runHook preInstall

      install -Dm644 $src $out/share/checkstyle/checkstyle-all.jar
      makeWrapper ${pkgs.jre}/bin/java $out/bin/checkstyle \
        --add-flags "-jar $out/share/checkstyle/checkstyle-all.jar"

      runHook postInstall
    '';

    meta = {
      description = "Checks Java source against a coding standard (WMF-pinned release jar)";
      mainProgram = "checkstyle";
      inherit (pkgs.jre.meta) platforms;
    };
  });

  # CI hands suppressions.xml to checkstyle through maven-checkstyle-plugin's
  # <suppressionsLocation>. The checkstyle CLI has no equivalent flag, so
  # splice a SuppressionFilter into a copy of the upstream config. Without
  # this, every JUnit test method would be flagged for MethodName.
  checkstyleConfig = pkgs.runCommand "wmf-checkstyle.xml" {} ''
    substitute ${./checkstyle.xml} $out \
      --replace-fail \
        '<module name="Checker">' \
        '<module name="Checker"><module name="SuppressionFilter"><property name="file" value="${./suppressions.xml}"/></module>'
  '';

  # wmf-jvm-parent-pom's spotless <java> block is the real formatter:
  #
  #   googleJavaFormat 1.33.0, style GOOGLE
  #   indent -> tabs, 2 spaces/tab
  #   indent -> spaces, 4 spaces/tab
  #   importOrder java,javax,org,com,
  #   removeUnusedImports
  #
  # The two indent steps are a trick to get 4-space indentation out of
  # google-java-format, which only emits 2: round-trip through tabs at 2
  # spaces/tab and back out at 4. reindent.awk does that half.
  #
  # Known drift: the pom pins google-java-format 1.33.0 and nixpkgs ships
  # 1.35.0. Minor releases do occasionally change wrapping, so a file
  # formatted here can in principle still come back dirty from
  # `mvn spotless:check`. Pinning 1.33.0 would mean hand-rolling the
  # derivation; the checkstyle linter is the real gate, so this is left
  # tracking nixpkgs. Revisit if a diff ever actually shows up.
  #
  # Note this is *not* the same as `google-java-format --aosp`. AOSP wraps
  # lines knowing the indent is 4; the WMF pipeline wraps at 100 columns
  # with 2-space indentation and only then doubles it, so wrap points differ
  # on deeply nested code.
  #
  # Imports are deliberately left alone (--skip-sorting-imports). spotless
  # re-groups them with its importOrder step, and silently getting that
  # wrong on every save would churn imports into checkstyle ImportOrder
  # violations. Grouping is instead an explicit action — jdtls
  # organize-imports, configured below with the same group order — and the
  # checkstyle linter verifies the result. google-java-format still drops
  # unused imports, which matches both spotless's removeUnusedImports and
  # checkstyle's UnusedImports.
  wmf-java-format = pkgs.writeShellApplication {
    name = "wmf-java-format";
    runtimeInputs = [pkgs.google-java-format pkgs.gawk];
    text = ''
      google-java-format --skip-sorting-imports - | awk -f ${./reindent.awk}
    '';
  };
in {
  # Written as a module function rather than a plain attrset because
  # `programs.nvf.settings` is an nvf submodule: nvf passes its own extended
  # lib in as a specialArg, and `generators.mkLuaInline` (needed below) only
  # exists there, not in the surrounding NixOS lib.
  programs.nvf.settings = {lib, ...}: {
    vim = {
      # nvf defaults Java formatting to astyle, which knows nothing about
      # google-java-format or the WMF style. Turn the language preset's
      # formatting off so it stops registering astyle for the java filetype,
      # and drive conform directly instead.
      languages.java.format.enable = false;

      formatter.conform-nvim = {
        enable = true;
        setupOpts = {
          formatters.wmf-java = {
            command = lib.getExe wmf-java-format;
            stdin = true;
          };
          formatters_by_ft.java = ["wmf-java"];

          # Java is formatted on demand (<leader>lf), never on save.
          #
          # Both of these have to be overridden, not just one: conform
          # installs a synchronous BufWritePre hook from format_on_save *and*
          # an asynchronous BufWritePost hook from format_after_save, and nvf
          # populates both by default. Gating only the first still leaves
          # every save reformatting the buffer a moment later.
          #
          # Other filetypes keep nvf's behaviour, so the leading branches
          # reproduce it verbatim -- vim.lsp.formatOnSave still seeds
          # vim.g.nvf_format_save and <leader>ltf still toggles it. To stop
          # formatting on save everywhere instead, set
          # `vim.lsp.formatOnSave = false` in ../vim.nix; nothing here needs
          # to change.
          format_on_save = lib.generators.mkLuaInline ''
            function(bufnr)
              if vim.b.nvf_format_save == nil and not vim.g.nvf_format_save then
                return
              elseif vim.b.nvf_format_save then
                return
              end

              -- Java never formats synchronously, even with the toggle on:
              -- google-java-format pays ~1s of JVM startup, which would
              -- freeze the editor on every write. format_after_save below
              -- does it asynchronously instead.
              if vim.bo[bufnr].filetype == "java" then
                return
              end

              return {lsp_format = "fallback", timeout_ms = 500}
            end
          '';

          format_after_save = lib.generators.mkLuaInline ''
            function(bufnr)
              if vim.b.nvf_format_save == nil and not vim.g.nvf_format_save then
                return
              elseif vim.b.nvf_format_save then
                return
              end

              -- Opt-in per session, flipped by <leader>ltj below. nil on
              -- startup, so Java is explicit-format-only until asked
              -- otherwise.
              if vim.bo[bufnr].filetype == "java" and not vim.g.wmf_java_format_on_save then
                return
              end

              return {lsp_format = "fallback"}
            end
          '';
        };
      };

      # Formatting can only enforce layout. The naming, import, complexity
      # and correctness rules in checkstyle.xml need checkstyle itself, so
      # run it as a linter and surface the results as buffer diagnostics.
      #
      # nvim-lint ships a checkstyle builtin and nvf shallow-merges these
      # keys over it, so its SARIF parser and ignore_exitcode survive.
      # Replacing args wholesale also sidesteps the builtin's config_file
      # global, which otherwise points at the bundled Google style.
      #
      # checkstyle reads the file from disk, so diagnostics follow :w (nvf's
      # lint_after_save) rather than every keystroke.
      diagnostics.nvim-lint = {
        enable = true;
        linters_by_ft.java = ["checkstyle"];
        linters.checkstyle = {
          cmd = lib.getExe checkstyle;
          args = ["-f" "sarif" "-c" "${checkstyleConfig}"];

          # Works around an nvim-lint bug that otherwise swallows every
          # checkstyle diagnostic. nvim-lint appends the buffer's absolute
          # path to the command, and checkstyle echoes it back in SARIF as a
          # bare path rather than a file:// URI. for_sarif only treats
          # file://-prefixed uris as absolute, so it joins this one onto the
          # linter's cwd -- "/proj" + "/proj/src/Foo.java" -- and the
          # resulting bufnr never matches the buffer being linted, leaving
          # the diagnostic list empty. Re-running it with "/" as the base
          # makes the join a no-op, since joinpath collapses the double
          # slash. Safe because append_fname always hands over an absolute
          # path, so the uri is never genuinely relative.
          parser = lib.generators.mkLuaInline ''
            (function()
              local for_sarif = require("lint.parser").for_sarif({})
              return function(output, bufnr, _)
                return for_sarif(output, bufnr, "/")
              end
            end)()
          '';
        };
      };

      lsp.servers.jdt-language-server.settings = {
        java = {
          # conform owns Java formatting (see above). jdtls would otherwise
          # format with the Eclipse built-in profile -- tabs, 120 columns --
          # which fights the real style both on an explicit
          # vim.lsp.buf.format() and, through format.onType, while typing.
          format.enabled = false;
          format.onType.enabled = false;

          # Group order shared by spotless's importOrder step and
          # checkstyle's ImportOrder check: static first (checkstyle sets
          # option=top), then java, javax, org, com, then everything else.
          # "#" is jdtls' static group and "" its catch-all.
          completion.importOrder = ["#" "java" "javax" "org" "com" ""];

          # checkstyle AvoidStarImport: never collapse imports to a wildcard.
          sources.organizeImports = {
            starThreshold = 999;
            staticStarThreshold = 999;
          };
        };
      };

      # nvf binds <leader>lf straight to vim.lsp.buf.format, which formats
      # nothing for Java now that jdtls' formatter is off -- it would just
      # report that no language server can format the buffer. Drop that
      # binding and re-add it below going through conform first, falling back
      # to the LSP. That is the right order for every filetype conform knows
      # about, not just Java.
      #
      # It has to be a global keymap rather than a buffer-local one for java:
      # nvf sets its version on LspAttach, which fires after FileType, so a
      # buffer-local override would lose to it.
      lsp.mappings.format = null;

      keymaps = [
        {
          key = "<leader>lf";
          mode = "n";
          lua = true;
          desc = "Format buffer (conform, falling back to LSP)";
          # 5s rather than conform's 1s default: google-java-format pays for
          # JVM startup on every call.
          action = ''
            function()
              require("conform").format({lsp_format = "fallback", timeout_ms = 5000})
            end
          '';
        }
        {
          key = "<leader>ltj";
          mode = "n";
          lua = true;
          desc = "Toggle format-on-save for Java";
          # Sits in nvf's <leader>lt* toggle namespace, next to <leader>ltf.
          # Session-global rather than buffer-local, so it applies to every
          # Java buffer at once; nil until first pressed, which is what keeps
          # format-on-save off by default.
          action = ''
            function()
              vim.g.wmf_java_format_on_save = not vim.g.wmf_java_format_on_save
              vim.notify(
                "Java format on save: " .. (vim.g.wmf_java_format_on_save and "on" or "off"),
                vim.log.levels.INFO
              )
            end
          '';
        }
      ];

      augroups = [{name = "java_wmf";}];
      autocmds = [
        {
          group = "java_wmf";
          event = ["FileType"];
          pattern = ["java"];
          desc = "Java indentation and line-length guides per the WMF conventions";
          # expandtab/tabstop/softtabstop/shiftwidth: the indentation the
          #   spotless pipeline produces is 4 spaces, never tabs.
          # textwidth=0: do not hard-wrap code, the formatter decides where
          #   lines break.
          # colorcolumn: 101 is google-java-format's 100-column wrap target,
          #   161 is where checkstyle LineLength (max=160) starts erroring.
          command = "setlocal expandtab tabstop=4 softtabstop=4 shiftwidth=4 textwidth=0 colorcolumn=101,161";
        }
      ];
    };
  };
}
