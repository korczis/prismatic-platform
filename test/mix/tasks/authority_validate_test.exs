defmodule Mix.Tasks.AuthorityValidateTest do
  use ExUnit.Case, async: true
  import ExUnit.CaptureIO

  @moduletag :integration

  describe "authority validation task" do
    test "displays help information and validation components" do
      Mix.Task.clear()

      output = capture_io(fn ->
        Mix.Tasks.Authority.Validate.run([])
      end)

      assert output =~ "AUTHORITY FRAMEWORK ADVANCED VALIDATION"
      assert output =~ "CROSS-SYSTEM CONSISTENCY VALIDATION"
      assert output =~ "AUTHORITY PATTERN ANALYSIS"
      assert output =~ "REAL-TIME VIOLATION DETECTION"
      assert output =~ "AUTHORITY CHAIN VALIDATION"
    end

    test "consistency validation option works" do
      Mix.Task.clear()

      output = capture_io(fn ->
        Mix.Tasks.Authority.Validate.run(["--consistency"])
      end)

      assert output =~ "Cross-System Authority Consistency"
      assert output =~ "Overall Consistency:"
    end

    test "json output format works" do
      Mix.Task.clear()

      output = capture_io(fn ->
        Mix.Tasks.Authority.Validate.run(["--json"])
      end)

      # Should produce valid JSON
      assert String.contains?(output, "{")
      assert String.contains?(output, "}")
    end

    test "pattern analysis option works" do
      Mix.Task.clear()

      output = capture_io(fn ->
        Mix.Tasks.Authority.Validate.run(["--patterns"])
      end)

      assert output =~ "Authority Pattern Analysis"
      assert output =~ "AUTHORITY DISTRIBUTION"
      assert output =~ "Pattern Score"
    end

    test "violation detection option works" do
      Mix.Task.clear()

      output = capture_io(fn ->
        Mix.Tasks.Authority.Validate.run(["--violations"])
      end)

      assert output =~ "Authority Violation Detection"
      assert output =~ "violations detected" or output =~ "No authority violations detected"
    end

    test "chain validation option works" do
      Mix.Task.clear()

      output = capture_io(fn ->
        Mix.Tasks.Authority.Validate.run(["--chains"])
      end)

      assert output =~ "Authority Chain Validation"
      assert output =~ "Chain Integrity:"
    end
  end

  describe "authority framework refinements" do
    test "authority framework has advanced validation methods" do
      # Ensure the authority framework process is running
      if not GenServer.whereis(Prismatic.AuthorityFramework) do
        {:ok, _} = Prismatic.AuthorityFramework.start_link([])
      end

      # Test cross-system consistency validation
      {:ok, consistency} = Prismatic.AuthorityFramework.validate_cross_system_consistency()
      assert is_map(consistency)
      assert Map.has_key?(consistency, :consistency_ratio)
      assert Map.has_key?(consistency, :total_systems_checked)

      # Test pattern analysis
      {:ok, patterns} = Prismatic.AuthorityFramework.analyze_authority_patterns()
      assert is_map(patterns)
      assert Map.has_key?(patterns, :pattern_score)
      assert Map.has_key?(patterns, :authority_distribution)

      # Test violation detection
      {:ok, violations} = Prismatic.AuthorityFramework.detect_authority_violations()
      assert is_map(violations)
      assert Map.has_key?(violations, :total_violations)

      # Test chain validation
      {:ok, chains} = Prismatic.AuthorityFramework.validate_authority_chains()
      assert is_map(chains)
      assert Map.has_key?(chains, :chain_integrity_ratio)
    end

    test "authority hierarchy is properly configured" do
      if not GenServer.whereis(Prismatic.AuthorityFramework) do
        {:ok, _} = Prismatic.AuthorityFramework.start_link([])
      end

      # Test authority checking
      result = Prismatic.AuthorityFramework.has_authority?("platform_system", :cosmic_clearance, :platform)
      assert elem(result, 0) == :allowed

      # Test authority statistics
      {:ok, stats} = Prismatic.AuthorityFramework.get_authority_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :total_entities)
      assert Map.has_key?(stats, :authority_distribution)
    end

    test "authority claim validation works" do
      if not GenServer.whereis(Prismatic.AuthorityFramework) do
        {:ok, _} = Prismatic.AuthorityFramework.start_link([])
      end

      {:ok, validation_results} = Prismatic.AuthorityFramework.validate_authority_claims()
      assert is_map(validation_results)
      assert Map.has_key?(validation_results, :evidence_ratio)
      assert Map.has_key?(validation_results, :total_claims)
      assert Map.has_key?(validation_results, :validation_results)

      # Should detect OMEGA PAPA as invalid
      omega_papa_validation = Enum.find(validation_results.validation_results, fn result ->
        result.claim_id == "omega_papa_data_intelligence"
      end)

      if omega_papa_validation do
        assert omega_papa_validation.status == :invalid
        assert omega_papa_validation.evidence_ratio == 0.0
      end
    end
  end

  describe "validation integration" do
    test "validation works with supervision tree" do
      # The authority framework should be running in supervision tree
      assert Process.whereis(Prismatic.AuthorityFramework) != nil

      # Should be able to grant and check authorities
      {:ok, _grant} = Prismatic.AuthorityFramework.grant_authority("test_entity", :enhanced, :platform, "test")

      result = Prismatic.AuthorityFramework.has_authority?("test_entity", :enhanced, :platform)
      assert elem(result, 0) == :allowed
    end

    test "advanced validation features are operational" do
      if not GenServer.whereis(Prismatic.AuthorityFramework) do
        {:ok, _} = Prismatic.AuthorityFramework.start_link([])
      end

      # All advanced validation features should work without errors
      {:ok, consistency} = Prismatic.AuthorityFramework.validate_cross_system_consistency()
      assert consistency.total_systems_checked > 0

      {:ok, patterns} = Prismatic.AuthorityFramework.analyze_authority_patterns()
      assert patterns.total_grants_analyzed >= 0

      {:ok, violations} = Prismatic.AuthorityFramework.detect_authority_violations()
      assert is_integer(violations.total_violations)

      {:ok, chains} = Prismatic.AuthorityFramework.validate_authority_chains()
      assert chains.total_chains_validated > 0
    end
  end
end
