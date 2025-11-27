%{
  configs: [
    %{
      name: "dev",
      strict: true,
      parse_timeout: 5000,
      color: true,
      ## CRITICAL: Disable consistency checks (they require scanning ALL files)
      ## This is the KEY optimization - consistency checks are the bottleneck
      checks: %{
        enabled: [
          ## ============================================================
          ## DEV MODE - NO CONSISTENCY CHECKS (Performance Optimized)
          ## Target: <10 second execution time
          ## Trade-off: Skip consistency checks (run in CI only)
          ## ============================================================

          ## P0 Memory Safety - Atom Table Protection
          {Credo.Check.Regression.StringToAtomMemoryLeak,
           [priority: :high, whitelist_files: ~w(config/ test/support/ priv/repo/migrations/)]},

          ## P0 Critical Regression Prevention
          {Credo.Check.Regression.ProcessSleepInLib,
           [priority: :high, allow_in_tests: true]},
          {Credo.Check.Regression.MergeConflictMarkers,
           [priority: :high]},
          {Credo.Check.Regression.HardcodedSecrets,
           [priority: :high]},
          {Credo.Check.Regression.UndefinedModuleReference,
           [priority: :high, known_undefined: ["AIAD.JSON"]]},

          ## P1 - High Priority
          {Credo.Check.Regression.MissingLoggerRequire,
           [priority: :high]},
          {Credo.Check.Regression.TestFileNaming,
           [priority: :high]},
          {Credo.Check.Regression.MissingErrorHandling,
           [priority: :normal]},

          ## Critical Warning Checks
          {Credo.Check.Warning.BoolOperationOnSameValues, []},
          {Credo.Check.Warning.Dbg, []},
          {Credo.Check.Warning.IExPry, []},
          {Credo.Check.Warning.IoInspect, []},
          {Credo.Check.Warning.OperationOnSameValues, []},
          {Credo.Check.Warning.UnusedEnumOperation, []},
          {Credo.Check.Warning.UnusedFileOperation, []},
          {Credo.Check.Warning.UnusedKeywordOperation, []},
          {Credo.Check.Warning.UnusedListOperation, []},
          {Credo.Check.Warning.UnusedPathOperation, []},
          {Credo.Check.Warning.UnusedStringOperation, []},
          {Credo.Check.Warning.UnusedTupleOperation, []},

          ## Minimal Readability (Fast execution)
          {Credo.Check.Readability.FunctionNames, []},
          {Credo.Check.Readability.ModuleNames, []},
          {Credo.Check.Readability.VariableNames, []}
        ],
        disabled: [
          ## DISABLED: All consistency checks (require full codebase scan)
          {Credo.Check.Consistency.ExceptionNames, false},
          {Credo.Check.Consistency.LineEndings, false},
          {Credo.Check.Consistency.ParameterPatternMatching, false},
          {Credo.Check.Consistency.SpaceAroundOperators, false},
          {Credo.Check.Consistency.SpaceInParentheses, false},
          {Credo.Check.Consistency.TabsOrSpaces, false}
        ]
      }
    }
  ]
}
