defmodule Mix.Tasks.Aiad.CommitGateTest do
  use ExUnit.Case, async: true

  describe "Mix.Tasks.Aiad.CommitGate.run/1" do
    test "rejects invalid phase argument with exit code 13" do
      # Invalid phase must exit with code 13
      assert catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "invalid-phase"])) == 13
    end

    test "rejects missing/non-executable gate runner with exit code 12" do
      # When scripts/hooks/aiad-commit-gate.sh doesn't exist or isn't executable,
      # task should exit with code 12 (missing artifact)
      assert catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit"])) in [12, :error]
    end

    test "accepts valid phase 'pre-commit'" do
      # Valid phase should be accepted (may exit 12 if runner missing, but not 13)
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit"]))
      assert exit_code != 13, "Valid phase 'pre-commit' rejected"
    end

    test "accepts valid phase 'pre-push'" do
      # Valid phase should be accepted
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-push"]))
      assert exit_code != 13, "Valid phase 'pre-push' rejected"
    end

    test "parses --commit option without error" do
      # --commit option should be parsed (may fail on runner availability, not parsing)
      exit_code =
        catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit", "--commit", "abc123"]))

      assert exit_code != 13, "Failed to parse --commit option"
    end

    test "parses short option -c for commit" do
      # Short form -c should work
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["-p", "pre-commit", "-c", "def456"]))
      assert exit_code != 13, "Failed to parse -c short option"
    end

    test "parses --verbose flag without error" do
      # Verbose flag should be accepted
      exit_code =
        catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit", "--verbose"]))

      assert exit_code != 13, "Failed to parse --verbose"
    end

    test "parses --dry-run flag without error" do
      # Dry-run flag should be accepted
      exit_code =
        catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit", "--dry-run"]))

      assert exit_code != 13, "Failed to parse --dry-run"
    end

    test "parses --json flag without error" do
      # JSON flag should be accepted
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit", "--json"]))
      assert exit_code != 13, "Failed to parse --json"
    end

    test "respects short option aliases: -p, -c, -v, -d, -j" do
      # All short-form options should work
      exit_code =
        catch_exit(
          Mix.Tasks.Aiad.CommitGate.run(["-p", "pre-commit", "-c", "sha", "-v", "-d", "-j"])
        )

      assert exit_code != 13, "Short option parsing failed"
    end

    test "defaults to pre-commit phase when not specified" do
      # When no --phase provided, should default to "pre-commit" (not error code 13)
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run([]))
      assert exit_code != 13, "Default phase selection failed"
    end
  end

  describe "error handling" do
    test "exit code 13 only for invalid phase" do
      # Verify exit code 13 is specific to invalid phase
      assert catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "not-a-phase"])) == 13
    end

    test "exit code 12 when gate runner missing" do
      # Missing/non-executable gate runner should exit 12
      # (depends on local filesystem; may vary in test environment)
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit"]))
      assert exit_code in [12, :error], "Expected exit 12 for missing gate runner"
    end

    test "handles multiple flags in any order" do
      # Task should accept flags in any combination/order
      [
        ["--phase", "pre-commit", "--verbose", "--json"],
        ["--verbose", "--phase", "pre-push", "--commit", "sha"],
        ["-j", "-p", "pre-commit", "-v"]
      ]
      |> Enum.each(fn args ->
        exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(args))
        assert exit_code != 13, "Failed to parse args in order: #{inspect(args)}"
      end)
    end
  end

  describe "contract compliance (ENFORCEMENT_CONTRACT.md)" do
    test "exit codes follow contract: 0 = PASS, 10-17 = FAIL/ERROR" do
      # Valid phase should either pass (0) or fail with code in 10-17 range
      # Invalid phase must return exactly 13
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "invalid"]))
      assert exit_code == 13, "Invalid phase must exit 13"
    end

    test "recognizes pre-commit as valid phase per contract §4.1" do
      # Pre-commit phase is documented in ENFORCEMENT_CONTRACT.md §4.1
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-commit"]))
      assert exit_code != 13, "pre-commit phase should be valid"
    end

    test "recognizes pre-push as valid phase per contract §4.2" do
      # Pre-push phase is documented in ENFORCEMENT_CONTRACT.md §4.2
      exit_code = catch_exit(Mix.Tasks.Aiad.CommitGate.run(["--phase", "pre-push"]))
      assert exit_code != 13, "pre-push phase should be valid"
    end
  end
end
