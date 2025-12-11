Code.require_file("lib/prismatic/credo/check/unsafe_map_access.ex")
Code.require_file("lib/prismatic/credo/check/genserver_timeout.ex")
Code.require_file("lib/prismatic/credo/check/process_sleep_in_lib.ex")
Code.require_file("lib/prismatic/credo/check/impl_missing.ex")
Code.require_file("lib/prismatic/credo/check/undefined_module_attribute.ex")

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

          # Unsafe Map Access - 163+ violations, 326 QDP impact
          # CASCADE pattern: map[:key] → Map.get(map, :key)
          {Prismatic.Credo.Check.UnsafeMapAccess,
           [
             priority: :high,
             safe_variable_patterns: ~w(assigns params opts options socket conn context meta config keyword attrs),
             exclude_paths: ["test/", "priv/"]
           ]},

          # GenServer Timeout - Deadlock prevention (96% improvement)
          # Pattern: Always specify explicit timeouts
          {Prismatic.Credo.Check.GenServerTimeout,
           [
             priority: :high,
             exclude_paths: ["test/"]
           ]},

          # Process.sleep in lib/ - 95+ instances, causes deadlocks
          # Pattern: Replace with Process.send_after or schedulers
          {Prismatic.Credo.Check.ProcessSleepInLib,
           [
             priority: :high,
             allow_in_tests: true,
             exclude_paths: ["test/", "priv/", "config/"]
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
          {Credo.Check.Readability.LargeNumbers, [only_greater_than: 99_999]},
          {Credo.Check.Readability.MaxLineLength, [priority: :low, max_length: 120]},
          {Credo.Check.Readability.ModuleAttributeNames, []},
          {Credo.Check.Readability.ModuleDoc, false},  # Disabled - too many false positives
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
          # Increased to 25 for complex modules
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
          # Increased to 5 for complex nested structures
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
          # Disabled - Elixir 1.18+ compatibility
          {Credo.Check.Warning.MissedMetadataKeyInLoggerConfig, false},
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
        disabled: [
          ## Disabled checks with rationale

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
