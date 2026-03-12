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
          ~r"/priv/static/"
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
          {Credo.Check.Regression.ForbiddenStubRaise, []},
          {Credo.Check.Regression.ForbiddenPlaceholderComment, []},

          # Session 2026-02-22: New guards from production issues
          {Credo.Check.Regression.DangerousRegexDelimiter, []},
          {Credo.Check.Regression.EmptyModuleFile, []},
          {Credo.Check.Regression.AnsiContamination, []},

          # Critical existing checks - previously dormant, now enforced
          {Credo.Check.Regression.MergeConflictMarkers, []},
          {Credo.Check.Regression.IoInspectInProduction, []},
          {Credo.Check.Regression.HardcodedSecrets, []},
          {Credo.Check.Regression.ProcessSleepInLib, []},
          {Credo.Check.Regression.SpawnWithoutLink, []},
          {Credo.Check.Regression.StringToAtomMemoryLeak, []},
          {Credo.Check.Regression.GenServerCallWithoutTimeout, []},
          {Credo.Check.Regression.SuggestUnusedVariablePrefix, []},

          # Security enforcement
          {Credo.Check.Security.NoVerifyProhibition, []},
          {Credo.Check.Security.QualityBypassInCode, []},

          # NMND-style production quality checks
          {Credo.Check.Warning.EnumRandomInProduction, []},
          {Credo.Check.Warning.RandInProduction, []},
          {Credo.Check.Warning.IoPutsInProduction, []},
          {Credo.Check.Design.ModuleNaming, []}
          # TODO: Fix and re-enable HardcodedLocalhost check
          # {Credo.Check.Warning.HardcodedLocalhost, []}
        ],
        disabled: []
      }
    }
  ]
}