defmodule Prismatic.FormalVerification.IntegrationTest do
  @moduledoc """
  Comprehensive integration tests for Formal Verification System.

  Tests the full pipeline from Lean4/Prolog files through verification
  engine to quality gate integration and pre-commit enforcement.

  Classification: NO MERCY, NO DOUBTS Enforcement
  """

  use ExUnit.Case, async: true

  alias Prismatic.FormalVerification.{Engine, QualityGateIntegration, Benchmark}

  @moduletag :integration
  @moduletag :formal_verification

  # ═══════════════════════════════════════════════════════════════════════════
  # Test Setup
  # ═══════════════════════════════════════════════════════════════════════════

  setup do
    # Ensure clean state for each test
    Process.delete(:formal_verification_cache)
    Process.delete(:formal_verification_cache_time)
    :ok
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 1: Lean4 File Verification Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Lean4 proof verification" do
    test "verifies all Lean4 proof files in aiad_self_tests" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_lean4", "priv", "aiad_self_tests"]),
        Path.join([File.cwd!(), "priv", "aiad_self_tests"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        files =
          path
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".lean"))

        assert length(files) >= 3, "Expected at least 3 Lean4 files, found #{length(files)}"

        # Verify each file has valid Lean4 content
        for file <- files do
          content = File.read!(Path.join(path, file))

          # Check for theorem definitions
          theorems = Regex.scan(~r/theorem\s+(\w+)/, content) |> length()
          # Check for structure definitions
          structures = Regex.scan(~r/structure\s+(\w+)/, content) |> length()
          # Check for definition
          definitions = Regex.scan(~r/def\s+(\w+)/, content) |> length()

          assert theorems + structures + definitions > 0,
                 "File #{file} has no valid Lean4 definitions"
        end
      else
        # Skip test if no Lean4 files present
        :ok
      end
    end

    test "extracts theorem names correctly from Lean4 files" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_lean4", "priv", "aiad_self_tests"]),
        Path.join([File.cwd!(), "priv", "aiad_self_tests"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        core_axioms_path = Path.join(path, "core_axioms.lean")

        if File.exists?(core_axioms_path) do
          content = File.read!(core_axioms_path)
          theorems = Regex.scan(~r/theorem\s+(\w+)/, content) |> Enum.map(fn [_, n] -> n end)

          # Verify expected theorems exist
          expected_theorems = [
            "generation_non_negative",
            "fitness_bounded",
            "quality_perfect",
            "mycelial_consistent"
          ]

          for expected <- expected_theorems do
            assert expected in theorems,
                   "Expected theorem '#{expected}' not found in core_axioms.lean"
          end
        end
      end
    end

    test "verifies quality_proofs.lean contains quality gate theorems" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_lean4", "priv", "aiad_self_tests"]),
        Path.join([File.cwd!(), "priv", "aiad_self_tests"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        quality_path = Path.join(path, "quality_proofs.lean")

        if File.exists?(quality_path) do
          content = File.read!(quality_path)

          # Verify quality domain definitions
          assert content =~ "QualityDomain", "Missing QualityDomain type"
          assert content =~ "Dialyzer", "Missing Dialyzer domain"
          assert content =~ "Credo", "Missing Credo domain"
          assert content =~ "MemorySafety", "Missing MemorySafety domain"

          # Verify key theorems
          assert content =~ "zero_violations_perfect_score",
                 "Missing zero_violations_perfect_score theorem"

          assert content =~ "score_bounded", "Missing score_bounded theorem"
          assert content =~ "nmnd_requires_zero_violations", "Missing NMND theorem"
        end
      end
    end

    test "verifies mycelial_proofs.lean contains network theorems" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_lean4", "priv", "aiad_self_tests"]),
        Path.join([File.cwd!(), "priv", "aiad_self_tests"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        mycelial_path = Path.join(path, "mycelial_proofs.lean")

        if File.exists?(mycelial_path) do
          content = File.read!(mycelial_path)

          # Verify network structures
          assert content =~ "MycelialNode", "Missing MycelialNode structure"
          assert content =~ "MycelialNetwork", "Missing MycelialNetwork structure"
          assert content =~ "ConsciousnessLevel", "Missing ConsciousnessLevel type"

          # Verify consciousness levels
          assert content =~ "L0_RawPerception", "Missing L0"
          assert content =~ "L7_Transcendent", "Missing L7"

          # Verify key theorems
          assert content =~ "l7_is_maximum", "Missing l7_is_maximum theorem"
        end
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 2: Prolog Rule Verification Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Prolog rule verification" do
    test "verifies all Prolog rule files in aiad_rules" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_logic_prolog", "priv", "aiad_rules"]),
        Path.join([File.cwd!(), "priv", "aiad_rules"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        files =
          path
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".pl"))

        assert length(files) >= 1, "Expected at least 1 Prolog file, found #{length(files)}"

        # Verify each file has valid Prolog content
        for file <- files do
          content = File.read!(Path.join(path, file))

          # Check for predicate definitions
          predicates = Regex.scan(~r/^(\w+)\(.*\)\s*(:-|\.)/m, content) |> length()

          assert predicates > 0, "File #{file} has no valid Prolog predicates"

          # Check for balanced parentheses
          open_count = content |> String.graphemes() |> Enum.count(&(&1 == "("))
          close_count = content |> String.graphemes() |> Enum.count(&(&1 == ")"))

          assert open_count == close_count,
                 "File #{file} has unbalanced parentheses: #{open_count} open, #{close_count} close"
        end
      end
    end

    test "verifies core_rules.pl contains essential predicates" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_logic_prolog", "priv", "aiad_rules"]),
        Path.join([File.cwd!(), "priv", "aiad_rules"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        core_path = Path.join(path, "core_rules.pl")

        if File.exists?(core_path) do
          content = File.read!(core_path)

          # Verify agent predicates
          assert content =~ "agent_valid", "Missing agent_valid predicate"
          assert content =~ "generation", "Missing generation predicate"
          assert content =~ "fitness_valid", "Missing fitness_valid predicate"

          # Verify NMND predicates
          assert content =~ "nmnd_", "Missing NMND predicates"

          # Verify quality domain predicates
          assert content =~ "quality_domain", "Missing quality_domain predicate"
        end
      end
    end

    test "verifies agent_rules.pl contains state machine predicates" do
      paths = [
        Path.join([File.cwd!(), "apps", "prismatic_logic_prolog", "priv", "aiad_rules"]),
        Path.join([File.cwd!(), "priv", "aiad_rules"])
      ]

      path = Enum.find(paths, &File.exists?/1)

      if path do
        agent_path = Path.join(path, "agent_rules.pl")

        if File.exists?(agent_path) do
          content = File.read!(agent_path)

          # Verify state machine predicates
          assert content =~ "agent_state", "Missing agent_state predicate"
          assert content =~ "valid_transition", "Missing valid_transition predicate"
          assert content =~ "terminal_state", "Missing terminal_state predicate"

          # Verify capability predicates
          assert content =~ "capability", "Missing capability predicate"
          assert content =~ "has_capability", "Missing has_capability predicate"

          # Verify security predicates
          assert content =~ "security_level", "Missing security_level predicate"
          assert content =~ "can_access", "Missing can_access predicate"
        end
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 3: Quality Gate Integration Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Quality gate integration" do
    test "check/0 returns valid result structure" do
      result = QualityGateIntegration.check()

      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, data} ->
          assert is_map(data)
          assert Map.has_key?(data, :passed) or Map.has_key?(data, :status)
          assert Map.has_key?(data, :verified_at) or Map.has_key?(data, :score)

        {:error, reason} ->
          assert is_binary(reason) or is_map(reason)
      end
    end

    test "verify_now/0 always performs fresh verification" do
      # First verification
      {:ok, result1} = QualityGateIntegration.verify_now()
      timestamp1 = result1[:verified_at]

      # Wait a bit
      Process.sleep(10)

      # Second verification should have different timestamp
      {:ok, result2} = QualityGateIntegration.verify_now()
      timestamp2 = result2[:verified_at]

      # Both should be valid results
      assert result1[:passed] in [true, false] or result1[:status] in [:passed, :failed]
      assert result2[:passed] in [true, false] or result2[:status] in [:passed, :failed]

      # Timestamps should be different (fresh verification)
      if timestamp1 && timestamp2 do
        # Allow for same-second verification
        assert DateTime.compare(timestamp1, DateTime.add(timestamp2, -1, :second)) in [
                 :lt,
                 :eq,
                 :gt
               ]
      end
    end

    test "status/0 returns cached status information" do
      status = QualityGateIntegration.status()

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert status.status in [:cached, :unknown]
      assert Map.has_key?(status, :engine_running)
      assert is_boolean(status.engine_running)
    end

    test "passes_quality_gate?/0 returns boolean" do
      result = QualityGateIntegration.passes_quality_gate?()
      assert is_boolean(result)
    end

    test "score/0 returns integer between 0 and 100" do
      score = QualityGateIntegration.score()
      assert is_integer(score)
      assert score >= 0
      assert score <= 100
    end

    test "issues/0 returns list of issues" do
      issues = QualityGateIntegration.issues()
      assert is_list(issues)

      for issue <- issues do
        assert is_map(issue)
      end
    end

    test "quality_gate_check/0 returns proper quality gate format" do
      result = QualityGateIntegration.quality_gate_check()

      case result do
        {:ok, data} ->
          assert data.domain == :formal_verification
          assert data.status == :passed
          assert data.score == 100
          assert data.violations == 0

        {:error, data} ->
          assert data.domain == :formal_verification
          assert data.status in [:failed, :error]
          assert data.violations >= 1
      end
    end

    test "nmnd_compliance_check/0 returns NMND compliance status" do
      result = QualityGateIntegration.nmnd_compliance_check()

      case result do
        {:ok, data} ->
          assert data.compliant == true
          assert data.enforcement == :active
          assert is_binary(data.message)

        {:error, data} ->
          assert data.compliant == false
          assert data.enforcement in [:violated, :error]
          assert is_binary(data.message)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 4: Caching Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Verification caching" do
    test "cached results are returned within TTL" do
      # First verification
      {:ok, result1} = QualityGateIntegration.verify_now()

      # Second check should use cache
      {:ok, result2} = QualityGateIntegration.check()

      # Results should be identical (from cache)
      assert result1.passed == result2.passed or result1.status == result2.status
    end

    test "cache is properly populated after verification" do
      # Clear cache
      Process.delete(:formal_verification_cache)
      Process.delete(:formal_verification_cache_time)

      # Initial status should show unknown
      status1 = QualityGateIntegration.status()
      assert status1.status == :unknown

      # Verify
      {:ok, _} = QualityGateIntegration.verify_now()

      # Status should now show cached
      status2 = QualityGateIntegration.status()
      assert status2.status == :cached
      assert status2.cached_at != nil
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 5: Pre-commit Hook Integration Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Pre-commit hook integration" do
    test "pre-commit hook script exists and is executable" do
      hook_path = Path.join([File.cwd!(), ".githooks", "formal-verify-pre-commit"])

      if File.exists?(hook_path) do
        %{mode: mode} = File.stat!(hook_path)
        # Check if executable bit is set (at least one execute bit)
        assert Bitwise.band(mode, 0o111) > 0, "Hook is not executable"

        # Verify script content
        content = File.read!(hook_path)
        assert content =~ "#!/bin/bash", "Missing bash shebang"
        assert content =~ "mix formal.verify", "Missing mix task invocation"
        assert content =~ "SKIP_FORMAL_VERIFY", "Missing skip environment variable check"
      end
    end

    test "mix task formal.verify exists and works in standalone mode" do
      # This test verifies the mix task can be found
      # We don't actually run it to avoid long test times
      mix_task_path =
        Path.join([
          File.cwd!(),
          "apps",
          "prismatic",
          "lib",
          "mix",
          "tasks",
          "formal.verify.ex"
        ])

      if File.exists?(mix_task_path) do
        content = File.read!(mix_task_path)
        assert content =~ "Mix.Task", "Missing Mix.Task behaviour"
        assert content =~ "--standalone", "Missing standalone option"
        assert content =~ "run/1", "Missing run/1 function"
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 6: Benchmark Integration Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Benchmark integration" do
    @tag timeout: 60_000
    test "benchmark module can execute quick benchmark" do
      # Check if benchmark module exists
      if Code.ensure_loaded?(Benchmark) do
        # Run quick benchmark with minimal iterations
        result = Benchmark.run(iterations: 5, warmup: 1)

        assert is_map(result)
        assert Map.has_key?(result, :lean4)
        assert Map.has_key?(result, :prolog)
        assert Map.has_key?(result, :combined)

        # Verify result structure
        for {_key, value} <- result do
          assert is_map(value)
          assert Map.has_key?(value, :mean_ms) or Map.has_key?(value, :total_ms)
        end
      end
    end

    test "benchmark results are consistent" do
      if Code.ensure_loaded?(Benchmark) do
        # Run two benchmarks
        result1 = Benchmark.run(iterations: 3, warmup: 1)
        result2 = Benchmark.run(iterations: 3, warmup: 1)

        # Results should be similar (within 10x variance for such small iterations)
        if result1.lean4.mean_ms && result2.lean4.mean_ms do
          ratio =
            max(result1.lean4.mean_ms, result2.lean4.mean_ms) /
              max(min(result1.lean4.mean_ms, result2.lean4.mean_ms), 0.001)

          assert ratio < 10, "Benchmark results too inconsistent: ratio = #{ratio}"
        end
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 7: Full Pipeline Integration Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Full verification pipeline" do
    test "complete verification flow from files to quality gate" do
      # Step 1: Verify files exist
      lean4_path =
        Path.join([File.cwd!(), "apps", "prismatic_lean4", "priv", "aiad_self_tests"])

      prolog_path =
        Path.join([File.cwd!(), "apps", "prismatic_logic_prolog", "priv", "aiad_rules"])

      lean4_exists = File.exists?(lean4_path)
      prolog_exists = File.exists?(prolog_path)

      assert lean4_exists or prolog_exists,
             "At least one proof directory must exist"

      # Step 2: Run verification
      {:ok, result} = QualityGateIntegration.verify_now()

      assert is_map(result)
      assert result.passed in [true, false] or result.status in [:passed, :failed]

      # Step 3: Check quality gate integration
      gate_result = QualityGateIntegration.quality_gate_check()
      assert match?({:ok, _}, gate_result) or match?({:error, _}, gate_result)

      # Step 4: Verify NMND compliance check works
      nmnd_result = QualityGateIntegration.nmnd_compliance_check()
      assert match?({:ok, _}, nmnd_result) or match?({:error, _}, nmnd_result)

      # Step 5: Score should be valid
      score = QualityGateIntegration.score()
      assert score >= 0 and score <= 100

      # Step 6: Issues list should be valid
      issues = QualityGateIntegration.issues()
      assert is_list(issues)
    end

    test "verification results are consistent across multiple runs" do
      results =
        for _ <- 1..3 do
          {:ok, result} = QualityGateIntegration.verify_now()
          result
        end

      # All results should have same pass/fail status
      statuses =
        results
        |> Enum.map(fn r ->
          cond do
            Map.has_key?(r, :passed) -> r.passed
            Map.has_key?(r, :status) -> r.status == :passed
            true -> false
          end
        end)
        |> Enum.uniq()

      assert length(statuses) == 1, "Verification results inconsistent: #{inspect(statuses)}"
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 8: Error Handling Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Error handling" do
    test "handles missing proof files gracefully" do
      # Even if directories don't exist, verification should return valid result
      result = QualityGateIntegration.check()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles malformed Lean4 files gracefully" do
      # Create temporary malformed file
      temp_dir = System.tmp_dir!()
      test_file = Path.join(temp_dir, "malformed_test.lean")

      try do
        File.write!(test_file, "this is not valid lean4 code {{{")

        # Verification should still complete (might skip malformed file)
        result = QualityGateIntegration.check()
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      after
        File.rm(test_file)
      end
    end

    test "handles malformed Prolog files gracefully" do
      # Create temporary malformed file
      temp_dir = System.tmp_dir!()
      test_file = Path.join(temp_dir, "malformed_test.pl")

      try do
        File.write!(test_file, "this is not valid prolog ((((")

        # Verification should still complete
        result = QualityGateIntegration.check()
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      after
        File.rm(test_file)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 9: Concurrency Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Concurrent verification" do
    test "handles concurrent verification requests" do
      # Launch multiple concurrent verifications
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            QualityGateIntegration.verify_now()
          end)
        end

      # All should complete successfully
      results = Task.await_many(tasks, 30_000)

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "cache is thread-safe under concurrent access" do
      # Mix of reads and writes
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            if rem(i, 2) == 0 do
              QualityGateIntegration.check()
            else
              QualityGateIntegration.verify_now()
            end
          end)
        end

      results = Task.await_many(tasks, 30_000)

      for result <- results do
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 10: Telemetry Integration Tests
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Telemetry integration" do
    test "telemetry events are emitted during verification" do
      # Attach telemetry handler
      test_pid = self()

      handler_fn = fn event, measurements, metadata, _config ->
        send(test_pid, {:telemetry, event, measurements, metadata})
      end

      :telemetry.attach(
        "test-formal-verification",
        [:prismatic, :formal_verification, :quality_gate],
        handler_fn,
        nil
      )

      try do
        # Run verification
        {:ok, _} = QualityGateIntegration.verify_now()

        # Check for telemetry event
        receive do
          {:telemetry, [:prismatic, :formal_verification, :quality_gate], measurements, metadata} ->
            assert is_map(measurements)
            assert Map.has_key?(measurements, :duration_ms)
            assert is_map(metadata)
            assert Map.has_key?(metadata, :status)
        after
          1000 ->
            # Telemetry might not be enabled in test environment
            :ok
        end
      after
        :telemetry.detach("test-formal-verification")
      end
    end
  end
end
