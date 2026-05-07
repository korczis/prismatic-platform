# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Darwin Engine test helpers — synthetic evolution data.
defmodule PrismaticIrPvm.DarwinTestHelpers do
  @moduledoc """
  Test helpers and utilities for Darwin Engine testing.

  Provides factories, mocks, and test utilities for comprehensive
  Darwin Engine testing across all components.
  """

  import ExUnit.Assertions
  alias Darwinization.DarwinEngine
  # Note: Lineage, FitnessSample, FitnessStats are kept as documentation references

  @doc """
  Creates a test lineage with sensible defaults.

  ## Examples

      lineage = create_lineage()
      lineage = create_lineage(task_type: "email_investigation", status: :active)
  """
  def create_lineage(attrs \\ []) do
    defaults = %{
      id: "lin_test_#{:rand.uniform(1000000)}",
      name: "Test Lineage #{:rand.uniform(100)}",
      version: "1.0.0",
      task_type: "test_task",
      status: :active,
      origin_lineage_id: nil,
      ir_case_ref: "test_ir_case_#{:rand.uniform(1000)}",
      pvm_strategy: %{
        execution_mode: :standard,
        timeout_ms: 30_000,
        retry_count: 3
      },
      metadata: %{
        test_created: true,
        created_by: "test_helper"
      },
      created_at: DateTime.utc_now() |> DateTime.add(-:rand.uniform(86_400), :second),
      updated_at: DateTime.utc_now()
    }

    attrs_map = Enum.into(attrs, %{})
    Map.merge(defaults, attrs_map)
  end

  @doc """
  Creates a fitness sample for testing.

  ## Examples

      sample = create_fitness_sample("lin_123")
      sample = create_fitness_sample("lin_123", success?: false, latency_ms: 5000)
  """
  def create_fitness_sample(lineage_id, attrs \\ []) do
    defaults = %{
      lineage_id: lineage_id,
      task_type: "test_task",
      success?: true,
      latency_ms: :rand.uniform(3000) + 500,  # 500-3500ms
      cost_units: :rand.uniform(1000) + 100,  # 100-1100 units
      ir_lint_errors: 0,
      ir_lint_warnings: :rand.uniform(3),     # 0-3 warnings
      session_id: "test_session_#{:rand.uniform(1000)}",
      metadata: %{
        provider: :anthropic,
        model: "claude-3-sonnet",
        test_sample: true
      },
      recorded_at: DateTime.utc_now()
    }

    attrs_map = Enum.into(attrs, %{})
    Map.merge(defaults, attrs_map)
  end

  @doc """
  Creates fitness stats for testing.

  ## Examples

      stats = create_fitness_stats()
      stats = create_fitness_stats(sample_count: 100, fitness_score: 0.85)
  """
  def create_fitness_stats(attrs \\ []) do
    defaults = %{
      sample_count: :rand.uniform(50) + 10,   # 10-60 samples
      success_count: nil,  # Will be calculated
      failure_count: nil,  # Will be calculated
      success_rate: 0.8 + :rand.uniform() * 0.15,  # 80-95%
      average_latency_ms: :rand.uniform(2000) + 1000,  # 1000-3000ms
      average_cost_units: :rand.uniform(800) + 200,    # 200-1000 units
      ir_lint_error_count: :rand.uniform(2),
      ir_lint_warning_count: :rand.uniform(5),
      fitness_score: 0.5 + :rand.uniform() * 0.4,      # 0.5-0.9
      confidence_score: 0.7 + :rand.uniform() * 0.3,   # 0.7-1.0
      last_updated: DateTime.utc_now()
    }

    attrs_map = Enum.into(attrs, %{})
    base_stats = Map.merge(defaults, attrs_map)

    # Calculate success/failure counts if not provided
    if is_nil(base_stats.success_count) or is_nil(base_stats.failure_count) do
      success_count = round(base_stats.sample_count * base_stats.success_rate)
      failure_count = base_stats.sample_count - success_count

      base_stats
      |> Map.put(:success_count, success_count)
      |> Map.put(:failure_count, failure_count)
    else
      base_stats
    end
  end

  @doc """
  Creates a series of lineages for task type testing.

  ## Examples

      lineages = create_lineage_series("email_investigation", 5)
  """
  def create_lineage_series(task_type, count) when count > 0 do
    Enum.map(1..count, fn i ->
      create_lineage(
        task_type: task_type,
        name: "#{task_type}_lineage_#{i}",
        version: "1.#{i}.0",
        status: random_status()
      )
    end)
  end

  @doc """
  Creates a series of fitness samples for a lineage.

  ## Examples

      samples = create_sample_series("lin_123", 20)
      samples = create_sample_series("lin_123", 10, success_trend: :improving)
  """
  def create_sample_series(lineage_id, count, opts \\ []) do
    trend = Keyword.get(opts, :success_trend, :random)

    Enum.map(1..count, fn i ->
      success_rate = case trend do
        :improving -> min(0.95, 0.5 + (i / count) * 0.4)
        :degrading -> max(0.1, 0.9 - (i / count) * 0.6)
        :random -> :rand.uniform()
      end

      create_fitness_sample(lineage_id,
        success?: :rand.uniform() < success_rate,
        recorded_at: DateTime.utc_now() |> DateTime.add(-i * 3600, :second)  # Spread over hours
      )
    end)
    |> Enum.reverse()  # Oldest first
  end

  @doc """
  Creates test IR case for lineage testing.

  ## Examples

      ir_case = create_test_ir_case()
      ir_case = create_test_ir_case(complexity: :high)
  """
  def create_test_ir_case(opts \\ []) do
    complexity = Keyword.get(opts, :complexity, :medium)

    base_case = %{
      id: "test_ir_#{:rand.uniform(10000)}",
      version: "1.0.0",
      nodes: [],
      edges: [],
      metadata: %{
        test_case: true,
        complexity: complexity
      }
    }

    case complexity do
      :simple ->
        Map.merge(base_case, %{
          nodes: [
            %{id: "node_1", type: :input, params: %{}},
            %{id: "node_2", type: :process, params: %{tool: "email_validator"}},
            %{id: "node_3", type: :output, params: %{}}
          ],
          edges: [
            %{from: "node_1", to: "node_2"},
            %{from: "node_2", to: "node_3"}
          ]
        })

      :medium ->
        Map.merge(base_case, %{
          nodes: [
            %{id: "input", type: :input, params: %{}},
            %{id: "validate", type: :process, params: %{tool: "email_validator"}},
            %{id: "enrich", type: :process, params: %{tool: "osint_enricher"}},
            %{id: "analyze", type: :process, params: %{tool: "risk_analyzer"}},
            %{id: "output", type: :output, params: %{}}
          ],
          edges: [
            %{from: "input", to: "validate"},
            %{from: "validate", to: "enrich"},
            %{from: "enrich", to: "analyze"},
            %{from: "analyze", to: "output"}
          ]
        })

      :high ->
        Map.merge(base_case, %{
          nodes: create_complex_node_set(),
          edges: create_complex_edge_set()
        })
    end
  end

  @doc """
  Mocks the Storage behavior for testing.

  ## Examples

      start_storage_mock()
      # Storage calls will now return mocked responses
  """
  def start_storage_mock do
    Mox.defmock(MockStorage, for: Darwinization.Storage.Behaviour)

    # Set up common expectations
    Mox.stub(MockStorage, :list_lineages, fn _filters ->
      [create_lineage(), create_lineage(status: :experimental)]
    end)

    Mox.stub(MockStorage, :get_lineage, fn _id ->
      {:ok, create_lineage()}
    end)

    Mox.stub(MockStorage, :put_lineage, fn _lineage ->
      :ok
    end)

    Mox.stub(MockStorage, :get_fitness_stats, fn _lineage_id ->
      {:ok, create_fitness_stats()}
    end)

    Mox.stub(MockStorage, :put_fitness_stats, fn _lineage_id, _stats ->
      :ok
    end)

    MockStorage
  end

  @doc """
  Sets up test environment for Darwin Engine tests.

  ## Examples

      setup_darwin_test_env()
  """
  def setup_darwin_test_env do
    # Start ETS tables for testing
    :ets.new(:darwin_test_lineages, [:set, :public, :named_table])
    :ets.new(:darwin_test_stats, [:set, :public, :named_table])

    # Set test configuration
    Application.put_env(:prismatic, Darwinization.DarwinEngine, [
      storage_mode: :ets,
      experimental_traffic_pct: 0.5,  # 50/50 for testing
      min_samples_for_promotion: 5,
      auto_promotion_enabled: false
    ])

    Application.put_env(:prismatic, Darwinization.Fitness, [
      weights: %{
        success_weight: 0.4,
        latency_weight: 0.3,
        cost_weight: 0.2,
        quality_weight: 0.1
      }
    ])

    :ok
  end

  @doc """
  Cleans up test environment.

  ## Examples

      cleanup_darwin_test_env()
  """
  def cleanup_darwin_test_env do
    # Clean up ETS tables
    if :ets.info(:darwin_test_lineages) != :undefined do
      :ets.delete(:darwin_test_lineages)
    end

    if :ets.info(:darwin_test_stats) != :undefined do
      :ets.delete(:darwin_test_stats)
    end

    :ok
  end

  @doc """
  Asserts fitness score is within expected range.

  ## Examples

      assert_fitness_in_range(0.75, 0.7, 0.8)
  """
  def assert_fitness_in_range(actual_fitness, min_expected, max_expected) do
    assert actual_fitness >= min_expected,
      "Fitness score #{actual_fitness} below minimum #{min_expected}"

    assert actual_fitness <= max_expected,
      "Fitness score #{actual_fitness} above maximum #{max_expected}"
  end

  @doc """
  Simulates evolution pressure by creating performance trend data.

  ## Examples

      {improving_lineage, degrading_lineage} = simulate_evolution_pressure("email_investigation")
  """
  def simulate_evolution_pressure(task_type) do
    improving_lineage = create_lineage(
      task_type: task_type,
      name: "improving_#{task_type}",
      status: :experimental
    )

    degrading_lineage = create_lineage(
      task_type: task_type,
      name: "degrading_#{task_type}",
      status: :active
    )

    # Create sample data showing trends
    improving_samples = create_sample_series(improving_lineage.id, 20, success_trend: :improving)
    degrading_samples = create_sample_series(degrading_lineage.id, 20, success_trend: :degrading)

    {improving_lineage, degrading_lineage, improving_samples, degrading_samples}
  end

  @doc """
  Creates property-based test data for fitness scoring.

  ## Examples

      test_data = create_property_test_data(100)
  """
  def create_property_test_data(sample_count) do
    Enum.map(1..sample_count, fn _i ->
      # Create samples with extreme values to test edge cases
      success_rate = :rand.uniform()
      latency_ms = case :rand.uniform(4) do
        1 -> :rand.uniform(100)          # Very fast
        2 -> :rand.uniform(5000) + 1000  # Normal range
        3 -> :rand.uniform(30_000) + 5000 # Slow
        4 -> :rand.uniform(60_000) + 30_000 # Very slow
      end

      cost_units = case :rand.uniform(3) do
        1 -> :rand.uniform(50)           # Low cost
        2 -> :rand.uniform(2000) + 100   # Normal cost
        3 -> :rand.uniform(10_000) + 2000 # High cost
      end

      %{
        success_rate: success_rate,
        latency_ms: latency_ms,
        cost_units: cost_units,
        ir_errors: :rand.uniform(5),
        ir_warnings: :rand.uniform(20)
      }
    end)
  end

  @doc """
  Validates deterministic behavior for replay testing.

  ## Examples

      assert_deterministic_selection(lineages, task_type, opts)
  """
  def assert_deterministic_selection(_lineages, task_type, opts) do
    # Run selection multiple times with same inputs
    results = Enum.map(1..10, fn _i ->
      DarwinEngine.select_lineage(task_type, opts)
    end)

    # All results should be identical for deterministic selection
    [first_result | rest] = results

    Enum.each(rest, fn result ->
      assert result == first_result,
        "Selection not deterministic: got different results"
    end)

    first_result
  end

  # Private helpers

  defp random_status do
    Enum.random([:active, :experimental, :deprecated])
  end

  defp create_complex_node_set do
    [
      %{id: "input_email", type: :input, params: %{type: "email"}},
      %{id: "input_context", type: :input, params: %{type: "context"}},
      %{id: "validate_email", type: :process, params: %{tool: "email_validator"}},
      %{id: "extract_domain", type: :process, params: %{tool: "domain_extractor"}},
      %{id: "osint_search", type: :process, params: %{tool: "osint_searcher"}},
      %{id: "breach_check", type: :process, params: %{tool: "breach_checker"}},
      %{id: "reputation_check", type: :process, params: %{tool: "reputation_checker"}},
      %{id: "merge_results", type: :process, params: %{tool: "data_merger"}},
      %{id: "risk_analysis", type: :process, params: %{tool: "risk_analyzer"}},
      %{id: "generate_report", type: :process, params: %{tool: "report_generator"}},
      %{id: "output", type: :output, params: %{}}
    ]
  end

  defp create_complex_edge_set do
    [
      %{from: "input_email", to: "validate_email"},
      %{from: "validate_email", to: "extract_domain"},
      %{from: "input_email", to: "breach_check"},
      %{from: "input_context", to: "osint_search"},
      %{from: "extract_domain", to: "reputation_check"},
      %{from: "osint_search", to: "merge_results"},
      %{from: "breach_check", to: "merge_results"},
      %{from: "reputation_check", to: "merge_results"},
      %{from: "merge_results", to: "risk_analysis"},
      %{from: "risk_analysis", to: "generate_report"},
      %{from: "generate_report", to: "output"}
    ]
  end
end
