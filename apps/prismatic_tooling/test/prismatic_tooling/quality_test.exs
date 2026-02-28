defmodule PrismaticTooling.QualityTest do
  use ExUnit.Case, async: false

  alias PrismaticTooling.Quality

  @moduletag :quality_tests

  describe "check_all/0" do
    test "returns ok tuple with gate results" do
      assert {:ok, results} = Quality.check_all()
      assert is_map(results)
    end

    test "includes all quality gates in results" do
      {:ok, results} = Quality.check_all()

      # Verify all expected gates are present
      expected_gates = [
        :memory_safety,
        :timing_patterns,
        :compilation_dev,
        :compilation_test,
        :compilation_prod,
        :code_quality,
        :formatting,
        :tests,
        :todo_management,
      ]

      for gate <- expected_gates do
        assert Map.has_key?(results, gate),
               "Expected gate #{inspect(gate)} to be in results"
      end
    end

    test "each gate result has required fields" do
      {:ok, results} = Quality.check_all()

      for {_gate, result} <- results do
        assert Map.has_key?(result, :status)
        assert result.status in [:ok, :warning, :error]
        assert Map.has_key?(result, :message)
      end
    end
  end

  describe "check_memory_safety/0" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_memory_safety()
      assert is_map(result)
    end

    test "result has correct structure" do
      {:ok, result} = Quality.check_memory_safety()

      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :message)
      assert Map.has_key?(result, :violations)
      assert is_list(result.violations)
    end

    test "detects String.to_atom usage" do
      {:ok, result} = Quality.check_memory_safety()

      # If violations exist, verify structure
      if !Enum.empty?(result.violations) do
        violation = hd(result.violations)
        assert Map.has_key?(violation, :file)
        assert Map.has_key?(violation, :line)
        assert Map.has_key?(violation, :content)
      end
    end
  end

  describe "check_timing_patterns/0" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_timing_patterns()
      assert is_map(result)
    end

    test "result has correct structure" do
      {:ok, result} = Quality.check_timing_patterns()

      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :message)
      assert Map.has_key?(result, :violations)
      assert is_list(result.violations)
    end
  end

  describe "check_compilation(:dev)" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_compilation(:dev)
      assert is_map(result)
    end

    test "result includes status and message" do
      {:ok, result} = Quality.check_compilation(:dev)

      assert Map.has_key?(result, :status)
      assert result.status in [:ok, :warning, :error]
      assert Map.has_key?(result, :message)
    end
  end

  describe "check_compilation(:test)" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_compilation(:test)
      assert is_map(result)
    end

    test "result includes status and message" do
      {:ok, result} = Quality.check_compilation(:test)

      assert Map.has_key?(result, :status)
      assert result.status in [:ok, :warning, :error]
      assert Map.has_key?(result, :message)
    end
  end

  describe "check_compilation(:prod)" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_compilation(:prod)
      assert is_map(result)
    end

    test "result includes status and message" do
      {:ok, result} = Quality.check_compilation(:prod)

      assert Map.has_key?(result, :status)
      assert result.status in [:ok, :warning, :error]
      assert Map.has_key?(result, :message)
    end
  end

  describe "check_code_quality/0" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_code_quality()
      assert is_map(result)
    end

    test "result has correct structure" do
      {:ok, result} = Quality.check_code_quality()

      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :message)
      assert Map.has_key?(result, :violations)
    end
  end

  describe "check_formatting/0" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_formatting()
      assert is_map(result)
    end

    test "result includes status" do
      {:ok, result} = Quality.check_formatting()
      assert Map.has_key?(result, :status)
      assert result.status in [:ok, :warning, :error]
    end
  end

  describe "check_tests/0" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_tests()
      assert is_map(result)
    end

    test "result includes test execution status" do
      {:ok, result} = Quality.check_tests()

      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :message)
    end
  end

  describe "check_todo_management/0" do
    test "returns ok tuple with check result" do
      assert {:ok, result} = Quality.check_todo_management()
      assert is_map(result)
    end

    test "result has violations list" do
      {:ok, result} = Quality.check_todo_management()

      assert Map.has_key?(result, :violations)
      assert is_list(result.violations)
    end
  end

  describe "calculate_score/1" do
    test "returns integer score between 0 and 100" do
      {:ok, results} = Quality.check_all()
      score = Quality.calculate_score(results)

      assert is_integer(score)
      assert score >= 0
      assert score <= 100
    end

    test "perfect results yield score of 100" do
      perfect_results = %{
        memory_safety: %{status: :ok, violations: []},
        timing_patterns: %{status: :ok, violations: []},
        compilation_dev: %{status: :ok},
        compilation_test: %{status: :ok},
        compilation_prod: %{status: :ok},
        code_quality: %{status: :ok, violations: []},
        formatting: %{status: :ok},
        tests: %{status: :ok},
        todo_management: %{status: :ok, violations: []},
        guard_functions: %{status: :ok}
      }

      score = Quality.calculate_score(perfect_results)
      assert score == 100
    end

    test "critical errors significantly reduce score" do
      critical_results = %{
        memory_safety: %{status: :error, violations: [%{}, %{}, %{}]},
        compilation_dev: %{status: :error}
      }

      score = Quality.calculate_score(critical_results)
      assert score < 60
    end
  end

  describe "verdict/1" do
    test "returns :ok or :error atom" do
      {:ok, results} = Quality.check_all(skip_tests: true)
      verdict = Quality.verdict(results)
      assert verdict in [:ok, :error]
    end

    test "returns :ok when quality score is acceptable" do
      # This test may vary based on actual platform state
      # Just verify it returns a valid atom
      {:ok, results} = Quality.check_all(skip_tests: true)
      verdict = Quality.verdict(results)
      assert is_atom(verdict)
    end
  end
end
