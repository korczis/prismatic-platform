# Simplified Credo config for sparkline quality checks
%{
  configs: [
    %{
      name: "default",
      strict: false,
      parse_timeout: 10000,
      color: true,
      files: %{
        included: [
          "lib/",
          "src/",
          "test/",
          "apps/*/lib/",
          "apps/*/src/",
          "apps/*/test/",
          "sparkline/lib/",
          "sparkline/test/"
        ],
        excluded: [
          ~r"/_build/",
          ~r"/deps/",
          ~r"/node_modules/",
          ~r"/priv/static/",
          # Test fixtures intentionally contain placeholder/mock/stub comments and
          # sample secrets that are not real credentials. Globally excluding keeps
          # them out of every check since lint hygiene is irrelevant for fixture data.
          ~r"/test/fixtures/",
          ~r"/test/support/fixtures/"
        ]
      },
      checks: %{
        enabled: [
          # Basic Credo checks only (no custom checks for now)
          {Credo.Check.Consistency.ExceptionNames, []},
          {Credo.Check.Consistency.LineEndings, []},
          {Credo.Check.Consistency.ParameterPatternMatching, []},
          {Credo.Check.Consistency.SpaceAroundOperators, []},
          {Credo.Check.Consistency.SpaceInParentheses, []},
          {Credo.Check.Consistency.TabsOrSpaces, []},

          # Readability checks
          {Credo.Check.Readability.AliasOrder, []},
          {Credo.Check.Readability.FunctionNames, []},
          {Credo.Check.Readability.LargeNumbers, []},
          {Credo.Check.Readability.MaxLineLength, [max_length: 120]},
          {Credo.Check.Readability.ModuleAttributeNames, []},
          {Credo.Check.Readability.ModuleDoc, []},
          {Credo.Check.Readability.ModuleNames, []},
          {Credo.Check.Readability.ParenthesesInCondition, []},
          {Credo.Check.Readability.ParenthesesOnZeroArityDefs, []},
          {Credo.Check.Readability.PredicateFunctionNames, []},
          {Credo.Check.Readability.PreferImplicitTry, []},
          {Credo.Check.Readability.RedundantBlankLines, []},
          {Credo.Check.Readability.Semicolons, []},
          {Credo.Check.Readability.SpaceAfterCommas, []},
          {Credo.Check.Readability.StringSigils, []},
          {Credo.Check.Readability.TrailingBlankLine, []},
          {Credo.Check.Readability.TrailingWhiteSpace, []},
          {Credo.Check.Readability.UnnecessaryAliasExpansion, []},
          {Credo.Check.Readability.VariableNames, []},

          # Refactor checks
          {Credo.Check.Refactor.CondStatements, []},
          {Credo.Check.Refactor.CyclomaticComplexity, []},
          {Credo.Check.Refactor.FunctionArity, []},
          {Credo.Check.Refactor.LongQuoteBlocks, []},
          {Credo.Check.Refactor.MapInto, []},
          {Credo.Check.Refactor.MatchInCondition, []},
          {Credo.Check.Refactor.NegatedConditionsInUnless, []},
          {Credo.Check.Refactor.NegatedConditionsWithElse, []},
          {Credo.Check.Refactor.Nesting, []},
          {Credo.Check.Refactor.UnlessWithElse, []},
          {Credo.Check.Refactor.WithClauses, []},

          # Warning checks
          {Credo.Check.Warning.BoolOperationOnSameValues, []},
          {Credo.Check.Warning.ExpensiveEmptyEnumCheck, []},
          {Credo.Check.Warning.IExPry, []},
          {Credo.Check.Warning.IoInspect, []},
          {Credo.Check.Warning.OperationOnSameValues, []},
          {Credo.Check.Warning.OperationWithConstantResult, []},
          {Credo.Check.Warning.RaiseInsideRescue, []},
          {Credo.Check.Warning.UnusedEnumOperation, []},
          {Credo.Check.Warning.UnusedFileOperation, []},
          {Credo.Check.Warning.UnusedKeywordOperation, []},
          {Credo.Check.Warning.UnusedListOperation, []},
          {Credo.Check.Warning.UnusedPathOperation, []},
          {Credo.Check.Warning.UnusedRegexOperation, []},
          {Credo.Check.Warning.UnusedStringOperation, []},
          {Credo.Check.Warning.UnusedTupleOperation, []},
          {Credo.Check.Warning.UnsafeExec, []},

          # Custom Prismatic regression checks - Forbidden Patterns
          # ForbiddenStubRaise: test/, config/, garden/ already default; extend with
          # benchmark/demo/fixture directories where stub-raise is intentional.
          {Credo.Check.Regression.ForbiddenStubRaise,
           [
             exclude_paths: [
               "test/",
               "config/",
               "garden/",
               "/benchmarks/",
               "/benchmark/",
               "/fixtures/",
               "/demo/"
             ]
           ]},
          # ForbiddenPlaceholderComment: extend default exclusions to cover test
          # fixtures, benchmarks, demos, and Credo's own detection code (which must
          # reference the forbidden markers by name).
          {Credo.Check.Regression.ForbiddenPlaceholderComment,
           [
             exclude_paths: [
               "config/",
               "garden/",
               "deps/",
               "_build/",
               "test/",
               "/fixtures/",
               "/benchmarks/",
               "/benchmark/",
               "/demo/",
               "prismatic_credo/"
             ]
           ]},

          # Session 2026-02-22: New guards from production issues
          {Credo.Check.Regression.DangerousRegexDelimiter, []},
          {Credo.Check.Regression.EmptyModuleFile, []},
          {Credo.Check.Regression.AnsiContamination, []},

          # Critical existing checks - previously dormant, now enforced
          # MergeConflictMarkers: the check module's @moduledoc and its
          # regression test use literal marker sequences as educational
          # examples / test fixtures. These are load-bearing (removing them
          # breaks the check's own tests). Exempt only the self-referential
          # files. NEVER exempt production lib/ code.
          {Credo.Check.Regression.MergeConflictMarkers,
           [
             files: %{
               excluded: [
                 ~r"/prismatic_credo/lib/credo/check/regression/merge_conflict_markers\.ex$",
                 ~r"/prismatic_credo/test/credo/check/regression/merge_conflict_markers_test\.exs$"
               ]
             }
           ]},
          # IoInspectInProduction: extend defaults (test/, seeds, .iex.exs) with
          # Mix tasks, scripts, benchmarks and demos where IO.inspect is legitimate.
          {Credo.Check.Regression.IoInspectInProduction,
           [
             exclude_test_files: true,
             exclude_paths: [
               "test/",
               "priv/repo/seeds.exs",
               ".iex.exs",
               "/mix/tasks/",
               "/scripts/",
               "/benchmarks/",
               "/benchmark/",
               "/demo/",
               "/cli/"
             ]
           ]},
          # HardcodedSecrets: test files use synthetic JWT/api-key values for
          # auth testing; prismatic_credo itself references secret patterns in
          # its detection regexes. Exempt these false-positive paths. NEVER
          # exempt production lib/ code.
          {Credo.Check.Regression.HardcodedSecrets,
           [
             files: %{
               excluded: [
                 ~r"/test/",
                 ~r"_test\.exs$",
                 ~r"/test/support/",
                 ~r"/test/fixtures/",
                 ~r"/prismatic_credo/lib/credo/check/regression/hardcoded_secrets\.ex$",
                 ~r"/prismatic_credo/"
               ]
             }
           ]},
          {Credo.Check.Regression.ProcessSleepInLib, []},
          {Credo.Check.Regression.SpawnWithoutLink, []},
          {Credo.Check.Regression.StringToAtomMemoryLeak, []},
          {Credo.Check.Regression.GenServerCallWithoutTimeout, []},
          {Credo.Check.Regression.SuggestUnusedVariablePrefix, []},

          # Security enforcement
          {Credo.Check.Security.NoVerifyProhibition, []},
          {Credo.Check.Security.QualityBypassInCode, []},

          # NMND-style production quality checks
          # EnumRandomInProduction/RandInProduction: exempt known false-positive
          # paths — test support generators, benchmarks, genetic/Monte Carlo
          # algorithms, Mix tasks and demos where pseudo-randomness is intentional.
          # Check source has default substring exclusions for test/seed/config;
          # we extend via Credo's per-check `files: %{excluded: ...}` mechanism.
          {Credo.Check.Warning.EnumRandomInProduction,
           [
             files: %{
               excluded: [
                 ~r"/test/",
                 ~r"_test\.exs$",
                 ~r"/test/support/",
                 ~r"/benchmarks/",
                 ~r"/benchmark/",
                 ~r"_bench\.exs$",
                 ~r"/lib/mix/tasks/",
                 ~r"/mix/tasks/",
                 ~r"/demo/",
                 ~r"/fixtures/",
                 ~r"/seeds/",
                 ~r"/factory",
                 ~r"/genetic",
                 ~r"/mutation",
                 ~r"/crossover",
                 ~r"/monte_carlo/",
                 ~r"/darwinization/",
                 ~r"/mendel/"
               ]
             }
           ]},
          {Credo.Check.Warning.RandInProduction,
           [
             files: %{
               excluded: [
                 ~r"/test/",
                 ~r"_test\.exs$",
                 ~r"/test/support/",
                 ~r"/benchmarks/",
                 ~r"/benchmark/",
                 ~r"_bench\.exs$",
                 ~r"/lib/mix/tasks/",
                 ~r"/mix/tasks/",
                 ~r"/demo/",
                 ~r"/fixtures/",
                 ~r"/seeds/",
                 ~r"/factory",
                 ~r"/genetic",
                 ~r"/mutation",
                 ~r"/crossover",
                 ~r"/monte_carlo/",
                 ~r"/darwinization/",
                 ~r"/mendel/"
               ]
             }
           ]},
          # IoPutsInProduction: defaults already exempt test/, mix/tasks/, scripts/.
          # Extend with benchmarks, demos and CLI directories where IO.puts is the
          # legitimate output mechanism.
          {Credo.Check.Warning.IoPutsInProduction,
           [
             files: %{
               excluded: [
                 ~r"/test/",
                 ~r"_test\.exs$",
                 ~r"/benchmarks/",
                 ~r"/benchmark/",
                 ~r"_bench\.exs$",
                 ~r"/lib/mix/tasks/",
                 ~r"/mix/tasks/",
                 ~r"/scripts/",
                 ~r"/demo/",
                 ~r"/cli/",
                 ~r"/release\.ex$",
                 ~r"/runner\.ex$",
                 ~r"/installer\.ex$"
               ]
             }
           ]},
          {Credo.Check.Design.ModuleNaming, []}
          # TODO: Fix and re-enable HardcodedLocalhost check
          # {Credo.Check.Warning.HardcodedLocalhost, []}
        ],
        disabled: []
      }
    }
  ]
}