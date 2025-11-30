%{
  configs: [
    %{
      name: "default",
      strict: false,
      parse_timeout: 5000,
      color: true,
      # Exclude test fixtures and files containing intentional violations for testing
      files: %{
        included: ["lib/", "src/", "web/", "apps/"],
        excluded: [
          ~r"/_build/",
          ~r"/deps/",
          ~r"/node_modules/",
          # Exclude merge conflict test fixtures (contain intentional markers)
          "apps/prismatic_credo/test/credo/check/regression/merge_conflict_markers_test.exs",
          # Exclude merge conflict check file (contains markers in @moduledoc examples)
          "apps/prismatic_credo/lib/credo/check/regression/merge_conflict_markers.ex",
          # Exclude sync engine (legitimately generates merge conflict markers)
          "apps/prismatic_claude/lib/prismatic_claude/session_context/sync_engine.ex",
          # Exclude societies live test (contains test fixtures for merge conflict detection)
          "apps/prismatic_web/test/prismatic_web/live/societies_live_test.exs",
          # Exclude TODO test file (contains intentional TODO comments as test fixtures)
          "apps/prismatic_credo/test/credo/check/regression/todo_without_ticket_test.exs",
          # Exclude MissingLoggerRequire test (contains TODO comment as test fixture)
          "apps/prismatic_credo/test/credo/check/regression/missing_logger_require_test.exs",
          # Exclude test fixtures that contain intentional test data
          ~r"/test/fixtures/",
          # Exclude generated/compiled files
          ~r"/priv/static/"
        ]
      },
      checks: %{
        enabled: [
          ## Consistency Checks
          {Credo.Check.Consistency.ExceptionNames, []},
          {Credo.Check.Consistency.LineEndings, []},
          {Credo.Check.Consistency.ParameterPatternMatching, []},
          {Credo.Check.Consistency.SpaceAroundOperators, []},
          {Credo.Check.Consistency.SpaceInParentheses, []},
          {Credo.Check.Consistency.TabsOrSpaces, []},

          ## Design Checks
          {Credo.Check.Design.AliasUsage,
           [priority: :low, if_nested_deeper_than: 4, if_called_more_often_than: 2]},
          {Credo.Check.Design.TagFIXME, false},  # Disabled - FIXME tags are acceptable documentation
          {Credo.Check.Design.TagTODO, false},   # Disabled - TODO tags are acceptable documentation

          ## Custom P0 Checks - Enterprise Quality Gates
          {Prismatic.LLM.Credo.Check.LLMAdapterEnforcement,
           [
             priority: :high,
             exclude_paths: ["test/", "priv/", ".iex.exs"],
             whitelist_modules: []
           ]},

          ## P0 Memory Safety - Atom Table Protection
          ## DISABLED: Custom check incompatible with current Credo version
          ## Using mix quality.memory_safety fallback detection
          ## {Prismatic.Credo.Check.MemorySafety,
          ##  [
          ##    priority: :high,
          ##    exclude_paths: ["config/", "test/support/", "priv/repo/migrations/", "lib/mix/tasks/"],
          ##    whitelist_modules: ["Phoenix.Socket.Transport", "Ecto.Migration", "Mix.Task"],
          ##    max_violations: 0
          ##  ]},

          ## P0 Timing Patterns - Concurrency Protection
          ## DISABLED: Custom check incompatible with current Credo version
          ## Using mix quality.timing_patterns fallback detection
          ## {Prismatic.Credo.Check.TimingPatterns,
          ##  [
          ##    priority: :high,
          ##    exclude_paths: ["test/", "config/", "priv/repo/migrations/"],
          ##    whitelist_modules: [],
          ##    max_violations: 0
          ##  ]},

          ## ============================================================
          ## CUSTOM REGRESSION PREVENTION CHECKS (30 Total)
          ## Based on Git History Analysis (700+ historical violations)
          ## Extended 2025-11-28: 5 NEW checks from session context analysis
          ## ============================================================

          ## P0 - Critical Regression Prevention (History: 700+ violations)
          {Credo.Check.Regression.ProcessSleepInLib,
           [priority: :high, allow_in_tests: true]},
          {Credo.Check.Regression.StringToAtomMemoryLeak,
           [priority: :high, whitelist_files: ~w(config/ test/support/ priv/repo/migrations/)]},
          {Credo.Check.Regression.DateTimeTruncateMissing,
           [priority: :high]},
          {Credo.Check.Regression.MergeConflictMarkers,
           [priority: :high]},
          {Credo.Check.Regression.UndefinedModuleReference,
           [priority: :high, known_undefined: ["AIAD.JSON"]]},
          {Credo.Check.Regression.HardcodedSecrets,
           [priority: :high]},

          ## P1 - High Priority (History: 100+ violations)
          {Credo.Check.Regression.MissingLoggerRequire,
           [priority: :high]},
          {Credo.Check.Regression.TodoWithoutTicket,
           [priority: :normal, ticket_pattern: ~r/TODO\([A-Z]+-\d+\)/]},
          {Credo.Check.Regression.TestFileNaming,
           [priority: :high]},
          {Credo.Check.Regression.UnusedAlias,
           [priority: :low]},
          {Credo.Check.Regression.MissingErrorHandling,
           [priority: :normal]},

          ## P2 - Medium Priority (Code Quality)
          {Credo.Check.Regression.PidInGenServerState,
           [priority: :normal]},
          {Credo.Check.Regression.MissingSpec,
           [priority: :low, ignore_private: true, ignore_test_files: true]},
          {Credo.Check.Regression.MissingModuledoc,
           [priority: :low, ignore_test_files: true]},
          ## NOTE: Increased from 50 to 60 lines - many legitimate functions slightly exceed 50
          {Credo.Check.Regression.LargeFunction,
           [priority: :low, max_lines: 60, ignore_test_files: true]},
          {Credo.Check.Regression.IgnoredReturnValue,
           [priority: :normal, dangerous_functions: ~w(Repo.insert Repo.update Repo.delete File.write File.read HTTPoison.get HTTPoison.post)]},
          {Credo.Check.Regression.EtsWithoutNamedTable,
           [priority: :normal]},
          {Credo.Check.Regression.GenServerWithoutImpl,
           [priority: :low]},

          ## P3 - Low Priority (Style & Readability)
          {Credo.Check.Regression.ConsecutiveBlankLines,
           [priority: :low]},
          {Credo.Check.Regression.OperatorSpacing,
           [priority: :low]},
          ## DISABLED: Too many false positives (single-pipe expressions intentionally used for readability)
          {Credo.Check.Regression.UnusedPipe, false},
          {Credo.Check.Regression.UnsafeMapAccess,
           [priority: :low]},

          ## P3 - Design Quality
          {Credo.Check.Regression.CircularDependency,
           [priority: :normal, known_circular: [{"Prismatic", "PrismaticWeb"}]]},
          ## DISABLED: Too many false positives (check doesn't properly detect pattern-matched results)
          {Credo.Check.Regression.EnumUnusedReturn, false},
          {Credo.Check.Regression.UnreachableCode,
           [priority: :normal]},

          ## ============================================================
          ## NEW CHECKS (2025-11-28) - Session Context Analysis
          ## Based on analysis of 679 session files and 80+ quality reports
          ## ============================================================

          ## P1 - High Priority (Session Analysis: Debug Artifacts)
          {Credo.Check.Regression.IoInspectInProduction,
           [priority: :high, exclude_test_files: true]},
          {Credo.Check.Regression.GenServerCallWithoutTimeout,
           [priority: :normal, exclude_test_files: true]},

          ## P2 - Medium Priority (Session Analysis: Concurrency Safety)
          {Credo.Check.Regression.SpawnWithoutLink,
           [priority: :normal, exclude_test_files: true]},
          {Credo.Check.Regression.TaskAsyncWithoutAwait,
           [priority: :low, exclude_test_files: false]},

          ## P3 - Low Priority (Session Analysis: Error Handling)
          {Credo.Check.Regression.WithClauseWithoutElse,
           [priority: :low, exclude_test_files: false, min_clauses: 2]},

          ## ============================================================

          ## Readability Checks
          {Credo.Check.Readability.AliasOrder, false},
          {Credo.Check.Readability.FunctionNames, []},
          {Credo.Check.Readability.LargeNumbers, [only_greater_than: 99_999]},
          {Credo.Check.Readability.MaxLineLength, [priority: :low, max_length: 120]},
          {Credo.Check.Readability.ModuleAttributeNames, []},
          {Credo.Check.Readability.ModuleDoc, []},
          {Credo.Check.Readability.ModuleNames, []},
          {Credo.Check.Readability.ParenthesesInCondition, []},
          {Credo.Check.Readability.ParenthesesOnZeroArityDefs, []},
          {Credo.Check.Readability.PipeIntoAnonymousFunctions, []},
          {Credo.Check.Readability.PredicateFunctionNames, false},
          {Credo.Check.Readability.PreferImplicitTry, false},
          {Credo.Check.Readability.RedundantBlankLines, []},
          {Credo.Check.Readability.Semicolons, []},
          {Credo.Check.Readability.SpaceAfterCommas, []},
          {Credo.Check.Readability.StringSigils, false},
          {Credo.Check.Readability.TrailingBlankLine, []},
          {Credo.Check.Readability.TrailingWhiteSpace, []},
          {Credo.Check.Readability.UnnecessaryAliasExpansion, []},
          {Credo.Check.Readability.VariableNames, []},
          {Credo.Check.Readability.WithSingleClause, []},

          ## Refactoring Opportunities
          {Credo.Check.Refactor.Apply, false},
          {Credo.Check.Refactor.CondStatements, false},
          {Credo.Check.Refactor.CyclomaticComplexity, [max_complexity: 25]},
          {Credo.Check.Refactor.FilterCount, []},
          {Credo.Check.Refactor.FilterFilter, false},
          {Credo.Check.Refactor.FunctionArity, false},
          {Credo.Check.Refactor.LongQuoteBlocks, false},
          {Credo.Check.Refactor.MapJoin, false},
          {Credo.Check.Refactor.MapMap, false},
          {Credo.Check.Refactor.MatchInCondition, []},
          {Credo.Check.Refactor.NegatedConditionsInUnless, false},
          {Credo.Check.Refactor.NegatedConditionsWithElse, false},
          {Credo.Check.Refactor.Nesting, [max_nesting: 5]},
          {Credo.Check.Refactor.RedundantWithClauseResult, false},
          {Credo.Check.Refactor.RejectReject, []},
          {Credo.Check.Refactor.UnlessWithElse, false},
          {Credo.Check.Refactor.WithClauses, false},

          ## Warning Checks
          {Credo.Check.Warning.ApplicationConfigInModuleAttribute, []},
          {Credo.Check.Warning.BoolOperationOnSameValues, []},
          {Credo.Check.Warning.Dbg, []},
          {Credo.Check.Warning.ExpensiveEmptyEnumCheck, []},
          {Credo.Check.Warning.IExPry, []},
          {Credo.Check.Warning.IoInspect, []},
          {Credo.Check.Warning.MissedMetadataKeyInLoggerConfig, false},  # Disabled due to Elixir 1.18 compatibility
          {Credo.Check.Warning.OperationOnSameValues, []},
          {Credo.Check.Warning.OperationWithConstantResult, []},
          {Credo.Check.Warning.RaiseInsideRescue, []},
          {Credo.Check.Warning.SpecWithStruct, []},
          {Credo.Check.Warning.UnsafeExec, []},
          {Credo.Check.Warning.UnusedEnumOperation, []},
          {Credo.Check.Warning.UnusedFileOperation, []},
          {Credo.Check.Warning.UnusedKeywordOperation, []},
          {Credo.Check.Warning.UnusedListOperation, []},
          {Credo.Check.Warning.UnusedPathOperation, []},
          {Credo.Check.Warning.UnusedRegexOperation, []},
          {Credo.Check.Warning.UnusedStringOperation, []},
          {Credo.Check.Warning.UnusedTupleOperation, []}
        ],
        disabled: []
      }
    }
  ]
}
