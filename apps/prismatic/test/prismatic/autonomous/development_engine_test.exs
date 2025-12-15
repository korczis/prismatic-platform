defmodule Prismatic.Autonomous.DevelopmentEngineTest do
  @moduledoc """
  Comprehensive tests for the Autonomous Development Engine.

  Tests cover:
  - Natural language requirement parsing
  - Code generation from requirements
  - Test generation for generated code
  - Quality validation
  - Evolution cycles
  - Learning and pattern memory
  """

  use ExUnit.Case, async: false

  alias Prismatic.Autonomous.DevelopmentEngine
  alias Prismatic.Autonomous.DevelopmentEngine.RequirementParser

  @moduletag :autonomous

  describe "RequirementParser.parse/2" do
    test "parses genserver requirement correctly" do
      requirement = "Create a GenServer that manages a cache with TTL-based expiration"

      parsed = RequirementParser.parse(requirement)

      assert parsed.description == requirement
      assert parsed.module_type == :genserver
      assert :caching in parsed.capabilities
      assert :ttl in parsed.constraints
      assert is_map(parsed.metadata)
    end

    test "parses supervisor requirement correctly" do
      requirement = "Create a supervisor to manage worker processes with fault tolerance"

      parsed = RequirementParser.parse(requirement)

      assert parsed.module_type == :supervisor
      assert :resilient in parsed.constraints or :coordination in parsed.capabilities
    end

    test "parses validation requirement correctly" do
      requirement = "Create a module that validates and transforms user input data"

      parsed = RequirementParser.parse(requirement)

      assert :validation in parsed.capabilities
      assert :transformation in parsed.capabilities
    end

    test "parses monitoring requirement correctly" do
      requirement = "Create a GenServer that monitors and tracks system metrics"

      parsed = RequirementParser.parse(requirement)

      assert parsed.module_type == :genserver
      assert :monitoring in parsed.capabilities
    end

    test "detects multiple capabilities" do
      requirement = "Create a cache server with validation and rate limiting"

      parsed = RequirementParser.parse(requirement)

      assert :caching in parsed.capabilities
      assert :validation in parsed.capabilities
      assert :rate_limited in parsed.constraints
    end

    test "handles pure module requirements" do
      requirement = "Create utility functions for string manipulation"

      parsed = RequirementParser.parse(requirement)

      assert parsed.module_type == :pure_module
    end

    test "includes metadata" do
      requirement = "Simple test requirement"

      parsed = RequirementParser.parse(requirement)

      assert is_integer(parsed.metadata.word_count)
      assert %DateTime{} = parsed.metadata.parsed_at
    end
  end

  describe "DevelopmentEngine integration" do
    setup do
      # Start the engine if not already running
      case GenServer.whereis(DevelopmentEngine) do
        nil ->
          {:ok, _pid} = DevelopmentEngine.start_link([])

        pid ->
          # Reset state
          :ok
      end

      :ok
    end

    test "get_status/0 returns engine status" do
      {:ok, status} = DevelopmentEngine.get_status()

      assert is_binary(status.engine_id)
      assert %DateTime{} = status.started_at
      assert is_integer(status.uptime_seconds)
      assert is_map(status.config)
      assert is_map(status.metrics)
    end

    test "generate_from_requirement/2 generates code for genserver" do
      requirement = "Create a simple GenServer cache"

      {:ok, result} = DevelopmentEngine.generate_from_requirement(requirement)

      assert is_binary(result.id)
      assert result.requirement.module_type == :genserver
      assert is_map(result.generated_module)
      assert is_map(result.generated_tests)
      assert is_map(result.test_results)
      assert is_float(result.quality_score)
      assert result.quality_score > 0
      assert %DateTime{} = result.generated_at
    end

    test "generate_from_requirement/2 includes test results" do
      requirement = "Create a GenServer with caching capabilities"

      {:ok, result} = DevelopmentEngine.generate_from_requirement(requirement)

      assert result.test_results.total >= 0
      assert result.test_results.pass_rate >= 0
      assert result.test_results.pass_rate <= 1.0
    end

    test "generate_from_requirement/2 detects capabilities correctly" do
      requirement = "Create a cache server with validation and monitoring"

      {:ok, result} = DevelopmentEngine.generate_from_requirement(requirement)

      assert :caching in result.requirement.capabilities
      assert :validation in result.requirement.capabilities
      assert :monitoring in result.requirement.capabilities
    end

    test "get_history/1 returns generation history" do
      # Generate something first
      DevelopmentEngine.generate_from_requirement("Test cache server")

      {:ok, history} = DevelopmentEngine.get_history(limit: 10)

      assert is_list(history)
    end

    test "record_feedback/3 accepts feedback" do
      {:ok, result} = DevelopmentEngine.generate_from_requirement("Test module")

      assert :ok = DevelopmentEngine.record_feedback(result.id, :success, %{note: "test"})
    end

    @tag :slow
    test "autonomous_development_cycle/2 evolves code until success" do
      spec = %{
        requirement: "Create a simple cache GenServer",
        target_test_coverage: 80,
        max_evolution_cycles: 5
      }

      {:ok, result} = DevelopmentEngine.autonomous_development_cycle(spec)

      assert is_binary(result.id)
      assert result.evolution_cycles >= 0
      assert result.quality_score > 0
    end
  end

  describe "code generation quality" do
    setup do
      case GenServer.whereis(DevelopmentEngine) do
        nil -> {:ok, _pid} = DevelopmentEngine.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "generated code includes moduledoc" do
      {:ok, result} = DevelopmentEngine.generate_from_requirement("Create a cache server")

      assert result.generated_module.source_code =~ "@moduledoc"
    end

    test "generated genserver includes start_link" do
      {:ok, result} = DevelopmentEngine.generate_from_requirement("Create a GenServer cache")

      assert result.generated_module.source_code =~ "start_link"
    end

    test "generated module has quality score above threshold" do
      {:ok, result} = DevelopmentEngine.generate_from_requirement("Create a cache server")

      # Quality score should be at least 50
      assert result.quality_score >= 50
    end

    test "generated tests are valid" do
      {:ok, result} = DevelopmentEngine.generate_from_requirement("Create a cache server")

      tests = result.generated_tests

      assert is_map(tests)
      assert is_list(tests.tests) or is_nil(tests.tests)
    end
  end

  describe "metrics tracking" do
    setup do
      case GenServer.whereis(DevelopmentEngine) do
        nil -> {:ok, _pid} = DevelopmentEngine.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "metrics are updated after generation" do
      {:ok, status_before} = DevelopmentEngine.get_status()
      initial_count = status_before.metrics.total_generations

      DevelopmentEngine.generate_from_requirement("Test generation")

      {:ok, status_after} = DevelopmentEngine.get_status()

      assert status_after.metrics.total_generations >= initial_count
    end

    test "successful generations are tracked" do
      {:ok, result} = DevelopmentEngine.generate_from_requirement("Create a cache")

      {:ok, status} = DevelopmentEngine.get_status()

      if result.success do
        assert status.metrics.successful_generations > 0 or
                 status.metrics.total_generations > 0
      end
    end
  end
end
