%{
  configs: [
    %{
      name: "default",
      strict: true,
      parse_timeout: 5000,
      color: true,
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
