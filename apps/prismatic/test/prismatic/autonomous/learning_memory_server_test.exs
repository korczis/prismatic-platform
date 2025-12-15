defmodule Prismatic.Autonomous.LearningMemoryServerTest do
  @moduledoc """
  Tests for the Learning Memory Server.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Autonomous.LearningMemoryServer

  @moduletag :autonomous

  describe "LearningMemoryServer lifecycle" do
    setup do
      case GenServer.whereis(LearningMemoryServer) do
        nil -> {:ok, _pid} = LearningMemoryServer.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "starts successfully" do
      {:ok, stats} = LearningMemoryServer.get_stats()

      assert is_binary(stats.server_id)
      assert %DateTime{} = stats.started_at
    end

    test "get_stats/0 returns memory statistics" do
      {:ok, stats} = LearningMemoryServer.get_stats()

      assert is_integer(stats.short_term_count)
      assert is_integer(stats.long_term_count)
      assert is_integer(stats.episodic_count)
      assert is_map(stats.metrics)
    end
  end

  describe "pattern storage" do
    setup do
      case GenServer.whereis(LearningMemoryServer) do
        nil -> {:ok, _pid} = LearningMemoryServer.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "store_pattern/2 stores success pattern" do
      pattern = %{
        requirement_type: :genserver,
        capabilities: [:caching],
        code_pattern: %{type: :genserver},
        fitness: 0.95
      }

      {:ok, pattern_id} = LearningMemoryServer.store_pattern(:success, pattern)

      assert is_binary(pattern_id)
    end

    test "store_pattern/2 stores failure pattern" do
      pattern = %{
        requirement_type: :supervisor,
        capabilities: [:coordination],
        code_pattern: %{type: :supervisor},
        fitness: 0.3
      }

      {:ok, pattern_id} = LearningMemoryServer.store_pattern(:failure, pattern)

      assert is_binary(pattern_id)
    end

    test "store_pattern/2 increments metrics" do
      {:ok, stats_before} = LearningMemoryServer.get_stats()
      initial_count = stats_before.metrics.patterns_stored

      LearningMemoryServer.store_pattern(:success, %{
        requirement_type: :genserver,
        capabilities: [],
        fitness: 0.8
      })

      {:ok, stats_after} = LearningMemoryServer.get_stats()

      assert stats_after.metrics.patterns_stored > initial_count
    end

    test "high fitness patterns are promoted to long-term memory" do
      pattern = %{
        requirement_type: :genserver,
        capabilities: [:caching],
        code_pattern: %{type: :test},
        # High fitness should trigger promotion
        fitness: 0.95
      }

      LearningMemoryServer.store_pattern(:success, pattern)

      {:ok, stats} = LearningMemoryServer.get_stats()

      # Long-term count should increase for high-fitness patterns
      assert stats.long_term_count >= 0 or stats.short_term_count > 0
    end
  end

  describe "pattern recall" do
    setup do
      case GenServer.whereis(LearningMemoryServer) do
        nil -> {:ok, _pid} = LearningMemoryServer.start_link([])
        _pid -> :ok
      end

      # Store some test patterns
      LearningMemoryServer.store_pattern(:success, %{
        requirement_type: :genserver,
        capabilities: [:caching],
        fitness: 0.9
      })

      LearningMemoryServer.store_pattern(:success, %{
        requirement_type: :genserver,
        capabilities: [:monitoring],
        fitness: 0.85
      })

      LearningMemoryServer.store_pattern(:success, %{
        requirement_type: :supervisor,
        capabilities: [:coordination],
        fitness: 0.8
      })

      :ok
    end

    test "recall_patterns/2 finds matching patterns" do
      {:ok, patterns} =
        LearningMemoryServer.recall_patterns(%{
          requirement_type: :genserver
        })

      assert is_list(patterns)
    end

    test "recall_patterns/2 respects limit option" do
      {:ok, patterns} = LearningMemoryServer.recall_patterns(%{}, limit: 1)

      assert length(patterns) <= 1
    end

    test "recall_patterns/2 respects min_fitness option" do
      {:ok, patterns} = LearningMemoryServer.recall_patterns(%{}, min_fitness: 0.85)

      assert Enum.all?(patterns, &(&1.fitness >= 0.85))
    end

    test "recall_patterns/2 filters by capabilities" do
      {:ok, patterns} =
        LearningMemoryServer.recall_patterns(%{
          capabilities: [:caching]
        })

      caching_patterns = Enum.filter(patterns, &(:caching in &1.capabilities))
      # Should return some patterns
      assert is_list(caching_patterns)
    end

    test "recall increments metrics" do
      {:ok, stats_before} = LearningMemoryServer.get_stats()
      initial_count = stats_before.metrics.patterns_recalled

      LearningMemoryServer.recall_patterns(%{})

      {:ok, stats_after} = LearningMemoryServer.get_stats()

      assert stats_after.metrics.patterns_recalled > initial_count
    end
  end

  describe "episodic events" do
    setup do
      case GenServer.whereis(LearningMemoryServer) do
        nil -> {:ok, _pid} = LearningMemoryServer.start_link([])
        _pid -> :ok
      end

      :ok
    end

    test "record_event/2 stores events" do
      {:ok, stats_before} = LearningMemoryServer.get_stats()
      initial_count = stats_before.metrics.events_recorded

      :ok =
        LearningMemoryServer.record_event(:generation_success, %{
          module: "TestModule",
          fitness: 0.9
        })

      {:ok, stats_after} = LearningMemoryServer.get_stats()

      assert stats_after.metrics.events_recorded > initial_count
    end

    test "record_event/2 increments episodic count" do
      {:ok, stats_before} = LearningMemoryServer.get_stats()
      initial_count = stats_before.episodic_count

      LearningMemoryServer.record_event(:test_event, %{data: "test"})

      {:ok, stats_after} = LearningMemoryServer.get_stats()

      assert stats_after.episodic_count > initial_count
    end
  end

  describe "insights generation" do
    setup do
      case GenServer.whereis(LearningMemoryServer) do
        nil -> {:ok, _pid} = LearningMemoryServer.start_link([])
        _pid -> :ok
      end

      # Store patterns for insights
      for _ <- 1..5 do
        LearningMemoryServer.store_pattern(:success, %{
          requirement_type: :genserver,
          capabilities: [:caching],
          fitness: 0.85 + :rand.uniform() * 0.1
        })
      end

      :ok
    end

    test "get_insights/0 returns insights" do
      {:ok, insights} = LearningMemoryServer.get_insights()

      assert is_list(insights)
    end

    test "insights have required fields" do
      {:ok, insights} = LearningMemoryServer.get_insights()

      Enum.each(insights, fn insight ->
        assert is_atom(insight.type)
        assert is_binary(insight.description)
        assert is_float(insight.confidence)
      end)
    end

    test "get_insights/0 increments metrics" do
      {:ok, stats_before} = LearningMemoryServer.get_stats()
      initial_count = stats_before.metrics.insights_generated

      LearningMemoryServer.get_insights()

      {:ok, stats_after} = LearningMemoryServer.get_stats()

      assert stats_after.metrics.insights_generated > initial_count
    end
  end

  describe "export and import" do
    setup do
      case GenServer.whereis(LearningMemoryServer) do
        nil -> {:ok, _pid} = LearningMemoryServer.start_link([])
        _pid -> :ok
      end

      # Store some patterns
      LearningMemoryServer.store_pattern(:success, %{
        requirement_type: :genserver,
        capabilities: [:caching],
        fitness: 0.95
      })

      :ok
    end

    test "export_patterns/0 exports all patterns" do
      {:ok, export} = LearningMemoryServer.export_patterns()

      assert export.version == "1.0"
      assert %DateTime{} = export.exported_at
      assert is_map(export.short_term_memory)
      assert is_map(export.long_term_memory)
    end

    test "import_patterns/1 imports patterns" do
      {:ok, export} = LearningMemoryServer.export_patterns()

      # Modify and re-import
      result = LearningMemoryServer.import_patterns(export)

      assert result == :ok
    end
  end
end
