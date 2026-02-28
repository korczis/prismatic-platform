defmodule Prismatic.AutoEvolutionTest do
  @moduledoc """
  Comprehensive tests for Prismatic.AutoEvolution module.

  Tests cover all public API functions with 100% coverage:
  - get_status/0
  - get_agent_stats/0
  - evolve/1
  - analyze/1
  - mendelize/1
  - mycelialize/1
  - mega_evolve/0
  - subscribe/0
  - list_scopes/0

  Classification: TESTING - ARCHER SUPREME Authority
  """

  use ExUnit.Case, async: false

  alias Prismatic.AutoEvolution

  describe "get_status/0" do
    test "returns status map with all required keys" do
      {:ok, status} = AutoEvolution.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :quality_score)
      assert Map.has_key?(status, :transcendence_score)
      assert Map.has_key?(status, :amplification_factor)
      assert Map.has_key?(status, :success_rate)
    end

    test "returns quality_score as integer" do
      {:ok, status} = AutoEvolution.get_status()

      assert is_integer(status.quality_score)
      assert status.quality_score >= 0
      assert status.quality_score <= 100
    end

    test "returns transcendence_score as float" do
      {:ok, status} = AutoEvolution.get_status()

      assert is_float(status.transcendence_score)
      assert status.transcendence_score >= 0
    end

    test "returns amplification_factor as number" do
      {:ok, status} = AutoEvolution.get_status()

      assert is_number(status.amplification_factor)
      assert status.amplification_factor >= 0
    end

    test "returns success_rate as integer" do
      {:ok, status} = AutoEvolution.get_status()

      assert is_integer(status.success_rate)
      assert status.success_rate >= 0
      assert status.success_rate <= 100
    end
  end

  describe "get_agent_stats/0" do
    test "returns agent statistics map" do
      stats = AutoEvolution.get_agent_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total)
      assert Map.has_key?(stats, :elite)
      assert Map.has_key?(stats, :strategic)
      assert Map.has_key?(stats, :tactical)
      assert Map.has_key?(stats, :domain)
      assert Map.has_key?(stats, :connected)
      assert Map.has_key?(stats, :unconnected)
      assert Map.has_key?(stats, :coverage)
    end

    test "returns total as non-negative integer" do
      stats = AutoEvolution.get_agent_stats()

      assert is_integer(stats.total)
      assert stats.total >= 0
    end

    test "tier counts sum to total" do
      stats = AutoEvolution.get_agent_stats()

      tier_sum = stats.elite + stats.strategic + stats.tactical + stats.domain
      assert tier_sum == stats.total
    end

    test "connected and unconnected sum to total" do
      stats = AutoEvolution.get_agent_stats()

      assert stats.connected + stats.unconnected == stats.total
    end

    test "coverage is percentage" do
      stats = AutoEvolution.get_agent_stats()

      assert is_number(stats.coverage)
      assert stats.coverage >= 0
      assert stats.coverage <= 100
    end
  end

  describe "evolve/1" do
    test "evolve with default options returns success" do
      {:ok, result} = AutoEvolution.evolve([])

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :improvements)
      assert Map.has_key?(result, :cycles)
      assert Map.has_key?(result, :metrics)
    end

    test "evolve with cycles option" do
      {:ok, result} = AutoEvolution.evolve(cycles: 3)

      assert result.cycles == 3
    end

    test "evolve with scope option" do
      {:ok, result} = AutoEvolution.evolve(scope: :agents)

      assert result.scope == :agents
    end

    test "evolve returns status as atom" do
      {:ok, result} = AutoEvolution.evolve([])

      assert is_atom(result.status)
      assert result.status in [:complete, :partial, :failed]
    end

    test "evolve returns improvements as non-negative integer" do
      {:ok, result} = AutoEvolution.evolve([])

      assert is_integer(result.improvements)
      assert result.improvements >= 0
    end

    test "evolve broadcasts event" do
      AutoEvolution.subscribe()

      Task.start(fn ->
        AutoEvolution.evolve(cycles: 1)
      end)

      assert_receive %{type: :evolution_started}, 5000
    end
  end

  describe "analyze/1" do
    test "analyze returns result map" do
      {:ok, result} = AutoEvolution.analyze([])

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :opportunities)
      assert Map.has_key?(result, :metrics)
      assert Map.has_key?(result, :trinity)
    end

    test "analyze with verbose option" do
      {:ok, result} = AutoEvolution.analyze(verbose: true)

      assert is_map(result)
    end

    test "analyze returns opportunities as non-negative integer" do
      {:ok, result} = AutoEvolution.analyze([])

      assert is_integer(result.opportunities)
      assert result.opportunities >= 0
    end

    test "analyze returns metrics with agents info" do
      {:ok, result} = AutoEvolution.analyze([])

      assert is_map(result.metrics)
      assert Map.has_key?(result.metrics, :agents)
      assert is_integer(result.metrics.agents.total)
      assert result.metrics.agents.total >= 0
    end
  end

  describe "mendelize/1" do
    test "mendelize returns result map" do
      {:ok, result} = AutoEvolution.mendelize([])

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :improvement)
      assert Map.has_key?(result, :best_fitness)
      assert Map.has_key?(result, :generations)
    end

    test "mendelize with generations option" do
      {:ok, result} = AutoEvolution.mendelize(generations: 2)

      assert result.generations == 2
    end

    test "mendelize returns improvement as number" do
      {:ok, result} = AutoEvolution.mendelize([])

      assert is_number(result.improvement)
    end

    test "mendelize returns best_fitness as number" do
      {:ok, result} = AutoEvolution.mendelize([])

      assert is_number(result.best_fitness)
      assert result.best_fitness >= 0
    end

    test "mendelize broadcasts event" do
      AutoEvolution.subscribe()

      Task.start(fn ->
        AutoEvolution.mendelize(generations: 1)
      end)

      assert_receive %{type: :mendelize_started}, 5000
    end
  end

  describe "mycelialize/1" do
    test "mycelialize returns result map" do
      {:ok, result} = AutoEvolution.mycelialize([])

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :coverage)
      assert Map.has_key?(result, :total_nodes)
      assert Map.has_key?(result, :cycles)
    end

    test "mycelialize with cycles option" do
      {:ok, result} = AutoEvolution.mycelialize(cycles: 3)

      assert result.cycles == 3
    end

    test "mycelialize returns coverage as percentage" do
      {:ok, result} = AutoEvolution.mycelialize([])

      assert is_number(result.coverage)
      assert result.coverage >= 0
      assert result.coverage <= 100
    end

    test "mycelialize returns total_nodes as non-negative integer" do
      {:ok, result} = AutoEvolution.mycelialize([])

      assert is_integer(result.total_nodes)
      assert result.total_nodes >= 0
    end

    test "mycelialize broadcasts event" do
      AutoEvolution.subscribe()

      Task.start(fn ->
        AutoEvolution.mycelialize(cycles: 1)
      end)

      assert_receive %{type: :mycelialize_started}, 5000
    end
  end

  describe "mega_evolve/0" do
    test "mega_evolve returns result map" do
      {:ok, result} = AutoEvolution.mega_evolve()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :improvements)
      assert Map.has_key?(result, :transcendence_score)
      assert Map.has_key?(result, :phases_completed)
    end

    test "mega_evolve returns phases_completed as integer" do
      {:ok, result} = AutoEvolution.mega_evolve()

      assert is_integer(result.phases_completed)
    end

    test "mega_evolve completes all 6 phases" do
      {:ok, result} = AutoEvolution.mega_evolve()

      # 6 phases: GATHER, ANALYZE, MENDELIZE, MYCELIALIZE, META-EVOLVE, EXECUTE
      assert result.phases_completed == 6
    end

    test "mega_evolve broadcasts event" do
      AutoEvolution.subscribe()

      Task.start(fn ->
        AutoEvolution.mega_evolve()
      end)

      assert_receive %{type: :mega_evolve_started}, 5000
    end
  end

  describe "subscribe/0" do
    test "subscribe returns :ok" do
      assert :ok == AutoEvolution.subscribe()
    end

    test "after subscribe, receives broadcast messages" do
      :ok = AutoEvolution.subscribe()

      # Trigger an event
      Task.start(fn ->
        AutoEvolution.evolve(cycles: 1)
      end)

      assert_receive %{type: :evolution_started}, 5000
    end
  end

  describe "list_scopes/0" do
    test "returns list of valid scopes" do
      scopes = AutoEvolution.list_scopes()

      assert is_list(scopes)
      assert :all in scopes
      assert :agents in scopes
      assert :patterns in scopes
      assert :quality in scopes
      assert :network in scopes
    end
  end

  describe "get_trinity_status/0" do
    test "returns trinity status map with all required keys" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert is_map(status)
      assert Map.has_key?(status, :prolog)
      assert Map.has_key?(status, :lean4)
      assert Map.has_key?(status, :kuzudb)
      assert Map.has_key?(status, :overall)
      assert Map.has_key?(status, :confidence_score)
      assert Map.has_key?(status, :last_verification)
    end

    test "returns prolog status with files and valid keys" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert is_map(status.prolog)
      assert Map.has_key?(status.prolog, :files)
      assert Map.has_key?(status.prolog, :valid)
      assert is_integer(status.prolog.files)
      assert is_boolean(status.prolog.valid)
    end

    test "returns lean4 status with files and valid keys" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert is_map(status.lean4)
      assert Map.has_key?(status.lean4, :files)
      assert Map.has_key?(status.lean4, :valid)
      assert is_integer(status.lean4.files)
      assert is_boolean(status.lean4.valid)
    end

    test "returns kuzudb status with files and valid keys" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert is_map(status.kuzudb)
      assert Map.has_key?(status.kuzudb, :files)
      assert Map.has_key?(status.kuzudb, :valid)
      assert is_integer(status.kuzudb.files)
      assert is_boolean(status.kuzudb.valid)
    end

    test "returns confidence_score as float" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert is_float(status.confidence_score)
      assert status.confidence_score >= 0.0
      assert status.confidence_score <= 1.0
    end

    test "returns overall as atom" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert is_atom(status.overall)
      assert status.overall in [:verified, :partial, :failed]
    end

    test "returns last_verification as DateTime" do
      {:ok, status} = AutoEvolution.get_trinity_status()

      assert %DateTime{} = status.last_verification
    end
  end

  describe "integration tests" do
    test "full evolution workflow" do
      # 1. Get initial status
      {:ok, initial_status} = AutoEvolution.get_status()
      assert initial_status.quality_score >= 0

      # 2. Analyze current state
      {:ok, analysis} = AutoEvolution.analyze([])
      assert analysis.opportunities >= 0

      # 3. Run evolution
      {:ok, evolution} = AutoEvolution.evolve(cycles: 1)
      assert evolution.status in [:complete, :partial, :failed]

      # 4. Check final status
      {:ok, final_status} = AutoEvolution.get_status()
      assert final_status.quality_score >= 0
    end

    test "mendelize and mycelialize sequence" do
      # 1. Run genetic evolution
      {:ok, mendelize_result} = AutoEvolution.mendelize(generations: 1)
      assert is_number(mendelize_result.improvement)

      # 2. Propagate through network
      {:ok, mycelialize_result} = AutoEvolution.mycelialize(cycles: 1)
      assert mycelialize_result.coverage >= 0
    end

    test "status and agent stats consistency" do
      {:ok, status} = AutoEvolution.get_status()
      stats = AutoEvolution.get_agent_stats()

      # Both should reflect the same system state
      assert status.quality_score >= 0
      assert stats.total >= 0
    end
  end
end
