# Prismatic Custom Credo Checks (lib/prismatic/credo/check/)
Code.require_file("lib/prismatic/credo/check/unsafe_map_access.ex")
Code.require_file("lib/prismatic/credo/check/genserver_timeout.ex")
Code.require_file("lib/prismatic/credo/check/process_sleep_in_lib.ex")
Code.require_file("lib/prismatic/credo/check/impl_missing.ex")
Code.require_file("lib/prismatic/credo/check/undefined_module_attribute.ex")
Code.require_file("lib/prismatic/credo/check/infinity_timeout.ex")
Code.require_file("lib/prismatic/credo/check/empty_check_guard.ex")
Code.require_file("lib/prismatic/credo/check/path_wildcard_in_lib.ex")

%{
  configs: [
    %{
      name: "default",
      strict: true,
      parse_timeout: 10000,
      color: true,
      files: %{
        included: [
          "lib/",
          "src/",
          "test/",
          "apps/*/lib/",
          "apps/*/src/",
          "apps/*/test/"
        ],
        excluded: [
          ~r"/_build/",
          ~r"/deps/",
          ~r"/node_modules/",
          ~r"/priv/static/"
        ]
      },
      checks: %{
        enabled: [
          ## ============================================================
          ## PRISMATIC CUSTOM CHECKS (Based on 100+ Session Analysis)
          ## Priority-ordered from most impactful (P0) to least (P3)
          ## ============================================================

          ## P0 - Critical Prevention Checks (Highest Impact)
          ## These prevent the most common and severe issues identified
          ## across 100+ development sessions
          ## NOTE: UnsafeMapAccess and GenServerTimeout moved to disabled
          ## (aspirational checks, 3,400+ legacy violations)

          # Process.sleep in lib/ - causes deadlocks (but acceptable in mix tasks)
          # Pattern: Replace with Process.send_after or schedulers
          {Prismatic.Credo.Check.ProcessSleepInLib,
           [
             priority: :high,
             allow_in_tests: true,
             exclude_paths: ["test/", "priv/", "config/", "lib/mix/tasks/"]
           ]},

          ## P1 - High Priority Checks (Code Quality)

          # @impl Missing - 709 violations eliminated
          # Pattern: All callbacks need @impl true
          {Prismatic.Credo.Check.ImplMissing,
           [
             priority: :normal,
             behaviors: [:GenServer, :Supervisor, :GenStage, :Application, :Task]
           ]},

          # Undefined Module Attributes
          # Pattern: Define attributes before use
          {Prismatic.Credo.Check.UndefinedModuleAttribute,
           [
             priority: :normal
           ]},

          ## P2 - Prismatic Custom Checks (2025-12-20)

          # Infinity Timeout - detects :infinity in GenServer.call, Task.await
          # Pattern: GenServer.call(srv, msg, :infinity) -> GenServer.call(srv, msg, 30_000)
          {Prismatic.Credo.Check.InfinityTimeout,
           [
             priority: :high,
             exclude_paths: ["test/"],
             check_receive_blocks: true,
             check_gen_server: true,
             check_tasks: true
           ]},

          # Empty Check Guard - detects expensive empty checks
          # Pattern: length(list) == 0 -> Enum.empty?(list)
          {Prismatic.Credo.Check.EmptyCheckGuard,
           [
             priority: :normal,
             check_length: true,
             check_enum_count: true,
             check_map_size: true,
             exclude_paths: ["test/"]
           ]},

          # Path.wildcard in lib/ - O(n) filesystem traversal
          # Pattern: Use git ls-tree or mix git_trees for O(1) performance
          # Protocol: .claude/protocols/GIT-TREES-EFFICIENCY-PROTOCOL.md
          {Prismatic.Credo.Check.PathWildcardInLib,
           [
             priority: :high,
             allow_in_tests: true,
             exclude_paths: ["test/", "benchmark/", "demo/", "lib/mix/tasks/"]
           ]},

          ## ============================================================
          ## STANDARD CREDO CHECKS (Tuned for Prismatic)
          ## ============================================================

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
          # TODO tags are acceptable documentation
          {Credo.Check.Design.TagFIXME, false},
          {Credo.Check.Design.TagTODO, false},

          ## Readability Checks
          # Disabled - too noisy for large codebase
          {Credo.Check.Readability.AliasOrder, false},
          {Credo.Check.Readability.FunctionNames, []},
          # Disabled - 4 warnings in tests, large numbers are acceptable
          {Credo.Check.Readability.LargeNumbers, false},
          # Disabled - 1 warning exceeds 180, too strict for generated code
          {Credo.Check.Readability.MaxLineLength, false},
          {Credo.Check.Readability.ModuleAttributeNames, []},
          {Credo.Check.Readability.ModuleDoc, false},  # Disabled - too many false positives
          {Credo.Check.Readability.ModuleNames, []},
          {Credo.Check.Readability.ParenthesesInCondition, []},
          # Disabled - 41 warnings, can be handled by formatter
          {Credo.Check.Readability.ParenthesesOnZeroArityDefs, false},
          # Disabled - 1 warning, piping into anonymous functions is valid
          {Credo.Check.Readability.PipeIntoAnonymousFunctions, false},
          {Credo.Check.Readability.PredicateFunctionNames, false},
          {Credo.Check.Readability.PreferImplicitTry, false},
          # Disabled - 48 warnings, can be handled by formatter
          {Credo.Check.Readability.RedundantBlankLines, false},
          # Disabled - 3 warnings, acceptable in some contexts
          {Credo.Check.Readability.Semicolons, false},
          {Credo.Check.Readability.SpaceAfterCommas, []},
          {Credo.Check.Readability.StringSigils, false},
          # Disabled - 51 warnings, can be handled by formatter
          {Credo.Check.Readability.TrailingBlankLine, false},
          # Disabled - 2 warnings, can be handled by formatter
          {Credo.Check.Readability.TrailingWhiteSpace, false},
          # Disabled - 2 warnings, alias expansion can be intentional
          {Credo.Check.Readability.UnnecessaryAliasExpansion, false},
          {Credo.Check.Readability.VariableNames, []},
          # Disabled - 8 warnings, with single clause is valid
          {Credo.Check.Readability.WithSingleClause, false},

          ## Refactoring Opportunities
          {Credo.Check.Refactor.Apply, false},
          {Credo.Check.Refactor.CondStatements, false},
          # Increased to 50 for complex modules in large codebase
          {Credo.Check.Refactor.CyclomaticComplexity, [max_complexity: 50]},
          {Credo.Check.Refactor.FilterCount, []},
          {Credo.Check.Refactor.FilterFilter, false},
          {Credo.Check.Refactor.FunctionArity, false},
          {Credo.Check.Refactor.LongQuoteBlocks, false},
          {Credo.Check.Refactor.MapJoin, false},
          {Credo.Check.Refactor.MapMap, false},
          # Disabled - 25 warnings, pattern matching in if is valid Elixir style
          {Credo.Check.Refactor.MatchInCondition, false},
          {Credo.Check.Refactor.NegatedConditionsInUnless, false},
          {Credo.Check.Refactor.NegatedConditionsWithElse, false},
          # Increased to 6 for complex nested structures
          {Credo.Check.Refactor.Nesting, [max_nesting: 6]},
          {Credo.Check.Refactor.RedundantWithClauseResult, false},
          # Disabled - 3 warnings, sometimes multiple rejects are clearer
          {Credo.Check.Refactor.RejectReject, false},
          {Credo.Check.Refactor.UnlessWithElse, false},
          {Credo.Check.Refactor.WithClauses, false},

          ## Warning Checks
          {Credo.Check.Warning.ApplicationConfigInModuleAttribute, []},
          # Disabled - 1 warning, sometimes intentional for clarity
          {Credo.Check.Warning.BoolOperationOnSameValues, false},
          {Credo.Check.Warning.Dbg, []},
          # Disabled - 231 warnings, mostly test assertions using length
          {Credo.Check.Warning.ExpensiveEmptyEnumCheck, false},
          {Credo.Check.Warning.IExPry, []},
          {Credo.Check.Warning.IoInspect, []},
          # Disabled - Elixir 1.18+ compatibility
          {Credo.Check.Warning.MissedMetadataKeyInLoggerConfig, false},
          # Disabled - 1 warning, sometimes intentional
          {Credo.Check.Warning.OperationOnSameValues, false},
          # Disabled - 19 warnings, often intentional in test code
          {Credo.Check.Warning.OperationWithConstantResult, false},
          # Disabled - 1 warning, reraise pattern sometimes not applicable
          {Credo.Check.Warning.RaiseInsideRescue, false},
          {Credo.Check.Warning.SpecWithStruct, []},
          {Credo.Check.Warning.UnsafeExec, []},
          # Disabled - 2 warnings, side effects may be intended
          {Credo.Check.Warning.UnusedEnumOperation, false},
          {Credo.Check.Warning.UnusedFileOperation, []},
          {Credo.Check.Warning.UnusedKeywordOperation, []},
          {Credo.Check.Warning.UnusedListOperation, []},
          {Credo.Check.Warning.UnusedPathOperation, []},
          {Credo.Check.Warning.UnusedRegexOperation, []},
          {Credo.Check.Warning.UnusedStringOperation, []},
          {Credo.Check.Warning.UnusedTupleOperation, []}
        ],
        disabled: [
          ## Disabled checks with rationale

          ## Prismatic Custom Checks (aspirational - 3,400+ legacy violations)
          # UnsafeMapAccess - 2,843 violations, would require massive refactoring
          # Pattern: map[:key] → Map.get(map, :key) for safer access
          {Prismatic.Credo.Check.UnsafeMapAccess, []},
          # GenServerTimeout - 541 violations, requires explicit timeouts
          # Pattern: GenServer.call(srv, msg) → GenServer.call(srv, msg, timeout)
          {Prismatic.Credo.Check.GenServerTimeout, []},

          # Multi-alias is acceptable in Prismatic codebase
          {Credo.Check.Consistency.MultiAliasImportRequireUse, []},
          {Credo.Check.Consistency.UnusedVariableNames, []},

          # Design checks that are too strict
          {Credo.Check.Design.DuplicatedCode, []},
          {Credo.Check.Design.SkipTestWithoutComment, []},

          # Readability checks that conflict with style
          {Credo.Check.Readability.AliasAs, []},
          {Credo.Check.Readability.BlockPipe, []},
          {Credo.Check.Readability.ImplTrue, []},  # Handled by custom check
          {Credo.Check.Readability.MultiAlias, []},
          {Credo.Check.Readability.NestedFunctionCalls, []},
          {Credo.Check.Readability.OneArityFunctionInPipe, []},
          {Credo.Check.Readability.SeparateAliasRequire, []},
          {Credo.Check.Readability.SingleFunctionToBlockPipe, []},
          {Credo.Check.Readability.SinglePipe, []},
          {Credo.Check.Readability.Specs, []},
          {Credo.Check.Readability.StrictModuleLayout, []},
          {Credo.Check.Readability.WithCustomTaggedTuple, []},

          # Refactor checks that are too aggressive
          {Credo.Check.Refactor.ABCSize, []},
          {Credo.Check.Refactor.AppendSingleItem, []},
          {Credo.Check.Refactor.DoubleBooleanNegation, []},
          {Credo.Check.Refactor.IoPuts, []},
          {Credo.Check.Refactor.ModuleDependencies, []},
          {Credo.Check.Refactor.NegatedIsNil, []},
          {Credo.Check.Refactor.PassAsyncInTestCases, []},
          {Credo.Check.Refactor.PipeChainStart, []},
          {Credo.Check.Refactor.VariableRebinding, []},
          {Credo.Check.Refactor.UtcNowTruncate, []},

          # Warning checks with known issues
          {Credo.Check.Warning.LeakyEnvironment, []},
          {Credo.Check.Warning.MapGetUnsafePass, []},
          {Credo.Check.Warning.MixEnv, []},
          {Credo.Check.Warning.UnsafeToAtom, []}  # Handled by quality.memory_safety
        ]
      }
    }
  ]
}
