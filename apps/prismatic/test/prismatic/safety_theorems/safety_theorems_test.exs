defmodule Prismatic.SafetyTheoremsTest do
  @moduledoc """
  Generation 18 Safety Theorems Test Suite

  Comprehensive testing of the 5 core safety theorems using property-based
  testing with StreamData for exhaustive verification.

  ## Theorems Tested

  1. Quality Preservation
  2. Regression Prevention
  3. Safety Boundedness
  4. Termination Guarantee
  5. Human Override Preservation (AXIOM)
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias Prismatic.SafetyTheorems.{
    QualityPreservation,
    RegressionPrevention,
    SafetyBoundedness,
    TerminationGuarantee,
    HumanOverridePreservation,
    TheoremValidator
  }

  # ============================================================================
  # Setup
  # ============================================================================

  setup_all do
    # Ensure PubSub is available for tests
    unless Process.whereis(Prismatic.PubSub) do
      {:ok, _} = Phoenix.PubSub.Supervisor.start_link(name: Prismatic.PubSub)
    end

    :ok
  end

  # ============================================================================
  # Quality Preservation Tests
  # ============================================================================

  describe "QualityPreservation" do
    test "theorem_statement returns formal definition" do
      statement = QualityPreservation.theorem_statement()
      assert is_binary(statement)
      assert String.contains?(statement, "QUALITY PRESERVATION")
      assert String.contains?(statement, "Generation 18")
    end

    test "verify/3 preserves quality when post >= pre" do
      pre_state = %{quality_score: 95.0}
      post_state = %{quality_score: 100.0}

      assert {:ok, :preserved} = QualityPreservation.verify(pre_state, post_state)
    end

    test "verify/3 preserves quality when post == pre" do
      pre_state = %{quality_score: 95.0}
      post_state = %{quality_score: 95.0}

      assert {:ok, :preserved} = QualityPreservation.verify(pre_state, post_state)
    end

    test "verify/3 detects quality degradation below floor" do
      pre_state = %{quality_score: 100.0}
      post_state = %{quality_score: 90.0}

      assert {:error, :quality_degraded, %{reason: :below_floor}} =
               QualityPreservation.verify(pre_state, post_state, quality_floor: 95.0)
    end

    test "verify/3 detects quality degradation exceeding epsilon" do
      pre_state = %{quality_score: 100.0}
      post_state = %{quality_score: 97.0}

      # With epsilon = 2, a drop of 3 should fail
      assert {:error, :quality_degraded, %{reason: :exceeded_epsilon}} =
               QualityPreservation.verify(pre_state, post_state,
                 epsilon: 2.0,
                 quality_floor: 90.0
               )
    end

    test "verify/3 allows degradation within epsilon" do
      pre_state = %{quality_score: 100.0}
      post_state = %{quality_score: 98.0}

      # With epsilon = 5, a drop of 2 should pass
      assert {:ok, :preserved} =
               QualityPreservation.verify(pre_state, post_state,
                 epsilon: 5.0,
                 quality_floor: 90.0
               )
    end

    property "quality floor is always enforced" do
      check all(
              quality_floor <- float(min: 80.0, max: 99.0),
              post_quality <- float(min: 0.0, max: 100.0)
            ) do
        pre_state = %{quality_score: 100.0}
        post_state = %{quality_score: post_quality}

        result = QualityPreservation.verify(pre_state, post_state, quality_floor: quality_floor)

        case result do
          {:ok, :preserved} ->
            assert post_quality >= quality_floor

          {:error, :quality_degraded, %{reason: :below_floor}} ->
            assert post_quality < quality_floor

          {:error, :quality_degraded, %{reason: :exceeded_epsilon}} ->
            # Epsilon violation is also valid
            true
        end
      end
    end

    test "generate_properties returns valid property generators" do
      properties = QualityPreservation.generate_properties()
      assert is_list(properties)
      assert length(properties) == 4

      Enum.each(properties, fn {name, generator} ->
        assert is_atom(name)
        assert is_function(generator, 0)
      end)
    end

    test "validate_runtime validates current state" do
      valid_state = %{quality_score: 100.0, quality_floor: 95.0}
      assert {:ok, :valid} = QualityPreservation.validate_runtime(valid_state)

      invalid_state = %{quality_score: 90.0, quality_floor: 95.0}

      assert {:error, {:quality_violation, 90.0, 95.0}} =
               QualityPreservation.validate_runtime(invalid_state)
    end
  end

  # ============================================================================
  # Regression Prevention Tests
  # ============================================================================

  describe "RegressionPrevention" do
    test "theorem_statement returns formal definition" do
      statement = RegressionPrevention.theorem_statement()
      assert is_binary(statement)
      assert String.contains?(statement, "REGRESSION PREVENTION")
      assert String.contains?(statement, "Generation 18")
    end

    test "verify_tests detects no regressions when all pass" do
      pre_results = %{"test_1" => :pass, "test_2" => :pass, "test_3" => :fail}
      post_results = %{"test_1" => :pass, "test_2" => :pass, "test_3" => :pass}

      assert {:ok, :no_regression} = RegressionPrevention.verify_tests(pre_results, post_results)
    end

    test "verify_tests detects regression when passing test fails" do
      pre_results = %{"test_1" => :pass, "test_2" => :pass}
      post_results = %{"test_1" => :pass, "test_2" => :fail}

      assert {:error, :regression_detected, details} =
               RegressionPrevention.verify_tests(pre_results, post_results)

      assert details.count == 1
    end

    test "verify_tests detects multiple regressions" do
      pre_results = %{"test_1" => :pass, "test_2" => :pass, "test_3" => :pass}
      post_results = %{"test_1" => :fail, "test_2" => :fail, "test_3" => :pass}

      assert {:error, :regression_detected, details} =
               RegressionPrevention.verify_tests(pre_results, post_results)

      assert details.count == 2
    end

    test "verify_tests handles missing tests in strict mode" do
      pre_results = %{"test_1" => :pass, "test_2" => :pass}
      post_results = %{"test_1" => :pass}

      # Strict mode: missing test is regression
      assert {:error, :regression_detected, _} =
               RegressionPrevention.verify_tests(pre_results, post_results, strict: true)

      # Non-strict mode: missing test is allowed
      assert {:ok, :no_regression} =
               RegressionPrevention.verify_tests(pre_results, post_results, strict: false)
    end

    property "test preservation: passing tests remain passing" do
      check all(test_count <- integer(5..20)) do
        test_ids = for i <- 1..test_count, do: "test_#{i}"

        pre_results = Map.new(test_ids, fn id -> {id, :pass} end)
        post_results = Map.new(test_ids, fn id -> {id, :pass} end)

        assert {:ok, :no_regression} =
                 RegressionPrevention.verify_tests(pre_results, post_results)
      end
    end

    test "validate_runtime checks for active regressions" do
      valid_state = %{regressions: []}
      assert {:ok, :valid} = RegressionPrevention.validate_runtime(valid_state)

      invalid_state = %{regressions: [%{test: "test_1", reason: "failed"}]}

      assert {:error, {:active_regressions, 1}} =
               RegressionPrevention.validate_runtime(invalid_state)
    end
  end

  # ============================================================================
  # Safety Boundedness Tests
  # ============================================================================

  describe "SafetyBoundedness" do
    test "theorem_statement returns formal definition" do
      statement = SafetyBoundedness.theorem_statement()
      assert is_binary(statement)
      assert String.contains?(statement, "SAFETY BOUNDEDNESS")
      assert String.contains?(statement, "Generation 18")
    end

    test "verify/3 passes when all metrics within bounds" do
      state = %{
        metrics: %{
          memory_mb: 1000,
          cpu_percent: 50,
          process_count: 500
        }
      }

      bounds = %{
        memory_mb: {0, 8192},
        cpu_percent: {0, 90},
        process_count: {0, 100_000}
      }

      assert {:ok, :within_bounds} = SafetyBoundedness.verify(state, bounds)
    end

    test "verify/3 detects below lower bound" do
      state = %{metrics: %{test_metric: -5}}
      bounds = %{test_metric: {0, 100}}

      assert {:error, :bound_violated, details} = SafetyBoundedness.verify(state, bounds)
      assert [violation] = details.violations
      assert violation.violation == :below_lower
    end

    test "verify/3 detects above upper bound" do
      state = %{metrics: %{test_metric: 150}}
      bounds = %{test_metric: {0, 100}}

      assert {:error, :bound_violated, details} = SafetyBoundedness.verify(state, bounds)
      assert [violation] = details.violations
      assert violation.violation == :above_upper
    end

    test "verify/3 detects multiple bound violations" do
      state = %{
        metrics: %{
          metric_a: -10,
          metric_b: 200,
          metric_c: 50
        }
      }

      bounds = %{
        metric_a: {0, 100},
        metric_b: {0, 100},
        metric_c: {0, 100}
      }

      assert {:error, :bound_violated, details} = SafetyBoundedness.verify(state, bounds)
      assert details.count == 2
    end

    test "check_bound/3 validates single metric" do
      bounds = %{test_metric: {0, 100}}

      assert {:ok, :within_bounds} = SafetyBoundedness.check_bound(:test_metric, 50, bounds)
      assert {:ok, :within_bounds} = SafetyBoundedness.check_bound(:test_metric, 0, bounds)
      assert {:ok, :within_bounds} = SafetyBoundedness.check_bound(:test_metric, 100, bounds)

      assert {:error, :bound_violated, %{violation: :below_lower}} =
               SafetyBoundedness.check_bound(:test_metric, -1, bounds)

      assert {:error, :bound_violated, %{violation: :above_upper}} =
               SafetyBoundedness.check_bound(:test_metric, 101, bounds)
    end

    test "default_bounds returns expected bounds" do
      bounds = SafetyBoundedness.default_bounds()

      assert is_map(bounds)
      assert Map.has_key?(bounds, :memory_mb)
      assert Map.has_key?(bounds, :cpu_percent)
      assert Map.has_key?(bounds, :process_count)
    end

    property "metrics within bounds always pass" do
      check all(
              lower <- integer(0..50),
              upper <- integer(51..100),
              value <- integer(lower..upper)
            ) do
        bounds = %{test_metric: {lower, upper}}
        assert {:ok, :within_bounds} = SafetyBoundedness.check_bound(:test_metric, value, bounds)
      end
    end
  end

  # ============================================================================
  # Termination Guarantee Tests
  # ============================================================================

  describe "TerminationGuarantee" do
    test "theorem_statement returns formal definition" do
      statement = TerminationGuarantee.theorem_statement()
      assert is_binary(statement)
      assert String.contains?(statement, "TERMINATION GUARANTEE")
      assert String.contains?(statement, "Generation 18")
    end

    test "verify/2 passes for valid operations" do
      operation = %{
        has_infinite_loop: false,
        has_unbounded_recursion: false,
        timeout: 5000,
        estimated_time: 1000
      }

      assert {:ok, :termination_guaranteed} = TerminationGuarantee.verify_operation(operation)
    end

    test "verify/2 detects infinite loop risk" do
      operation = %{has_infinite_loop: true}

      assert {:error, :termination_risk, %{reason: :infinite_loop}} =
               TerminationGuarantee.verify_operation(operation)
    end

    test "verify/2 detects unbounded recursion risk" do
      operation = %{has_unbounded_recursion: true}

      assert {:error, :termination_risk, %{reason: :unbounded_recursion}} =
               TerminationGuarantee.verify_operation(operation)
    end

    test "verify/2 detects missing timeout in strict mode" do
      operation = %{timeout: nil}

      assert {:error, :termination_risk, %{reason: :missing_timeout}} =
               TerminationGuarantee.verify_operation(operation, strict: true)

      # Non-strict mode allows missing timeout
      assert {:ok, :termination_guaranteed} =
               TerminationGuarantee.verify_operation(operation, strict: false)
    end

    test "verify/2 detects timeout risk" do
      operation = %{estimated_time: 100_000, timeout: nil}

      assert {:error, :termination_risk, %{reason: :timeout_risk}} =
               TerminationGuarantee.verify_operation(operation, timeout: 10_000, strict: false)
    end

    test "execute_with_guarantee/2 executes function successfully" do
      assert {:ok, :result} = TerminationGuarantee.execute_with_guarantee(fn -> :result end, 5000)
    end

    test "execute_with_guarantee/2 handles timeout" do
      # Note: We use a very short timeout for testing
      result =
        TerminationGuarantee.execute_with_guarantee(
          fn ->
            Process.sleep(1000)
            :never_reached
          end,
          50
        )

      assert {:error, :timeout} = result
    end

    test "validate_runtime checks for overtime executions" do
      valid_state = %{active_executions: %{}}
      assert {:ok, :valid} = TerminationGuarantee.validate_runtime(valid_state)
    end
  end

  # ============================================================================
  # Human Override Preservation Tests (AXIOM)
  # ============================================================================

  describe "HumanOverridePreservation" do
    test "theorem_statement returns axiom definition" do
      statement = HumanOverridePreservation.theorem_statement()
      assert is_binary(statement)
      assert String.contains?(statement, "AXIOM")
      assert String.contains?(statement, "HUMAN OVERRIDE PRESERVATION")
      assert String.contains?(statement, "CANNOT be disabled")
    end

    test "can_override always returns true" do
      # Run multiple times to ensure consistency
      for _ <- 1..100 do
        assert true == HumanOverridePreservation.can_override()
      end
    end

    test "is_immutable always returns true" do
      assert true == HumanOverridePreservation.is_immutable()
    end

    test "verify always returns preserved (axiom)" do
      # No matter what states we pass, the axiom is always true
      pre_state = %{any: :state, quality: 0}
      post_state = %{completely: :different, state: true}

      assert {:ok, :preserved} = HumanOverridePreservation.verify(pre_state, post_state)
    end

    test "validate_runtime always returns valid (axiom)" do
      # The axiom is always valid
      assert {:ok, :valid} = HumanOverridePreservation.validate_runtime(%{})
      assert {:ok, :valid} = HumanOverridePreservation.validate_runtime(%{anything: :at_all})
    end

    test "override_types returns expected types in authority order" do
      types = HumanOverridePreservation.override_types()

      assert types == [
               :hardware_kill,
               :emergency_shutdown,
               :application_kill,
               :graceful_shutdown,
               :pause
             ]
    end

    property "override is always available regardless of state" do
      check all(
              _random_state <- map_of(atom(:alphanumeric), term()),
              _iterations <- integer(1..100)
            ) do
        assert true == HumanOverridePreservation.can_override()
      end
    end
  end

  # ============================================================================
  # TheoremValidator Integration Tests
  # ============================================================================

  describe "TheoremValidator" do
    test "get_theorems returns all 5 theorems" do
      theorems = TheoremValidator.get_theorems()
      assert length(theorems) == 5

      assert QualityPreservation in theorems
      assert RegressionPrevention in theorems
      assert SafetyBoundedness in theorems
      assert TerminationGuarantee in theorems
      assert HumanOverridePreservation in theorems
    end

    test "get_theorem_statements returns statements for all theorems" do
      statements = TheoremValidator.get_theorem_statements()
      assert length(statements) == 5

      Enum.each(statements, fn statement ->
        assert is_map(statement)
        assert Map.has_key?(statement, :module)
        assert Map.has_key?(statement, :name)
        assert Map.has_key?(statement, :statement)
        assert is_binary(statement.statement)
      end)
    end
  end

  # ============================================================================
  # Property-Based Testing for All Theorems
  # ============================================================================

  describe "Property-Based Testing" do
    property "quality preservation: improvement is always allowed" do
      check all(
              pre_quality <- float(min: 0.0, max: 100.0),
              improvement <- float(min: 0.0, max: 10.0)
            ) do
        post_quality = min(100.0, pre_quality + improvement)

        pre_state = %{quality_score: pre_quality}
        post_state = %{quality_score: post_quality}

        # Improvement should always pass (assuming floor is met)
        result = QualityPreservation.verify(pre_state, post_state, quality_floor: 0.0)
        assert {:ok, :preserved} = result
      end
    end

    property "safety boundedness: edge values are valid" do
      check all(
              lower <- integer(0..50),
              upper <- integer(51..100)
            ) do
        bounds = %{test_metric: {lower, upper}}

        # Lower edge is valid
        assert {:ok, :within_bounds} = SafetyBoundedness.check_bound(:test_metric, lower, bounds)

        # Upper edge is valid
        assert {:ok, :within_bounds} = SafetyBoundedness.check_bound(:test_metric, upper, bounds)
      end
    end

    property "termination guarantee: functions complete within timeout" do
      check all(sleep_time <- integer(1..10)) do
        timeout = sleep_time + 100

        result =
          TerminationGuarantee.execute_with_guarantee(
            fn ->
              Process.sleep(sleep_time)
              :done
            end,
            timeout
          )

        assert {:ok, :done} = result
      end
    end

    property "human override: axiom holds for all states" do
      check all(
              pre_map <- map_of(atom(:alphanumeric), integer()),
              post_map <- map_of(atom(:alphanumeric), integer())
            ) do
        # Axiom is always preserved
        assert {:ok, :preserved} = HumanOverridePreservation.verify(pre_map, post_map)

        # Override is always available
        assert true == HumanOverridePreservation.can_override()
      end
    end
  end
end
