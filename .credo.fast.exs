%{
  configs: [
    %{
      name: "fast",
      strict: true,
      parse_timeout: 5000,
      color: true,
      # Enable parallel execution for speed
      files: %{
        included: ["lib/", "src/", "test/", "web/", "apps/"],
        excluded: [~r"/_build/", ~r"/deps/", ~r"/node_modules/"]
      },
      # Reduced check set - only P0/P1 checks for development speed
      checks: %{
        enabled: [
          ## ============================================================
          ## P0 - CRITICAL CHECKS ONLY (Fast Development Mode)
          ## Target: <5 second execution time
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

          ## P1 - High Priority (Essential for development)
          {Credo.Check.Regression.MissingLoggerRequire,
           [priority: :high]},
          {Credo.Check.Regression.TestFileNaming,
           [priority: :high]},
          {Credo.Check.Regression.MissingErrorHandling,
           [priority: :normal]},

          ## Critical Warning Checks (Fast execution)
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

          ## Fast Consistency Checks
          {Credo.Check.Consistency.LineEndings, []},
          {Credo.Check.Consistency.SpaceAroundOperators, []},
          {Credo.Check.Consistency.TabsOrSpaces, []}
        ],
        disabled: []
      }
    }
  ]
}
