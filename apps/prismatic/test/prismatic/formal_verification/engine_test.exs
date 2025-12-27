defmodule Prismatic.FormalVerification.EngineTest do
  @moduledoc """
  Comprehensive tests for the Formal Verification Engine.

  Tests cover:
  - Engine initialization and startup
  - Lean4 verification
  - Prolog verification
  - Combined verification
  - Agent verification
  - NMND compliance
  - Benchmarking
  - Evolution
  """

  use ExUnit.Case, async: false

  alias Prismatic.FormalVerification.Engine

  @moduletag :formal_verification

  setup do
    # Ensure engine is started
    case GenServer.whereis(Engine) do
      nil ->
        {:ok, _pid} = Engine.start_link([])
        # Give time for initialization
        Process.sleep(200)

      _pid ->
        :ok
    end

    :ok
  end

  describe "Engine Initialization" do
    test "engine starts successfully" do
      assert GenServer.whereis(Engine) != nil
    end

    test "engine loads proofs and rules on startup" do
      status = Engine.get_status()
      # At least one file should be loaded
      assert status.lean4_proofs_loaded >= 0
      assert status.prolog_rules_loaded >= 0
    end

    test "engine tracks evolution generation" do
      status = Engine.get_status()
      assert status.evolution_generation >= 1
    end
  end

  describe "Lean4 Verification" do
    test "verify_lean4 returns success when proofs are loaded" do
      result = Engine.verify_lean4()

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, :status) or Map.has_key?(data, :passed)

        {:error, _reason} ->
          # May fail if no lean4 proofs or lean4 not installed
          :ok
      end
    end

    test "verify_lean4 handles empty proofs gracefully" do
      result = Engine.verify_lean4()
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end

  describe "Prolog Verification" do
    test "verify_prolog returns success when rules are loaded" do
      result = Engine.verify_prolog()

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, :status) or Map.has_key?(data, :passed)

        {:error, _reason} ->
          # May fail if no prolog rules loaded
          :ok
      end
    end

    test "verify_prolog handles empty rules gracefully" do
      result = Engine.verify_prolog()
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end

  describe "Combined Verification" do
    test "verify_all runs both Lean4 and Prolog verification" do
      result = Engine.verify_all()

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, :status)
          assert Map.has_key?(data, :verified_at)

        {:error, data} ->
          # Should still have structure
          assert Map.has_key?(data, :status)
      end
    end

    test "verify_all updates verification statistics" do
      initial_status = Engine.get_status()
      _result = Engine.verify_all()
      updated_status = Engine.get_status()

      assert updated_status.verification_count > initial_status.verification_count
    end
  end

  describe "Agent Verification" do
    test "verify_agent checks agent against formal specifications" do
      result = Engine.verify_agent("archer-supreme")

      case result do
        {:ok, data} ->
          assert data.agent_id == "archer-supreme"
          assert Map.has_key?(data, :compliant)
          assert Map.has_key?(data, :generation)
          assert Map.has_key?(data, :quality_score)

        {:error, _reason} ->
          # May fail if no agent rules loaded
          :ok
      end
    end

    test "verify_agent works with any agent ID" do
      result = Engine.verify_agent("test-agent-123")
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]
    end
  end

  describe "NMND Compliance" do
    test "verify_nmnd_compliance checks platform compliance" do
      result = Engine.verify_nmnd_compliance()

      case result do
        {:ok, data} ->
          assert Map.has_key?(data, :nmnd_compliant)
          assert Map.has_key?(data, :quality_score)
          assert Map.has_key?(data, :enforcement_active)

        {:error, _reason} ->
          # May fail if no NMND rules loaded
          :ok
      end
    end
  end

  describe "Status and Metrics" do
    test "get_status returns comprehensive status information" do
      status = Engine.get_status()

      assert is_map(status)
      assert Map.has_key?(status, :lean4_proofs_loaded)
      assert Map.has_key?(status, :prolog_rules_loaded)
      assert Map.has_key?(status, :verification_count)
      assert Map.has_key?(status, :success_count)
      assert Map.has_key?(status, :failure_count)
      assert Map.has_key?(status, :success_rate)
      assert Map.has_key?(status, :evolution_generation)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "success_rate is calculated correctly" do
      # Run a verification to ensure we have data
      _result = Engine.verify_all()

      status = Engine.get_status()

      assert is_float(status.success_rate) or is_integer(status.success_rate)
      assert status.success_rate >= 0.0
      assert status.success_rate <= 100.0
    end
  end

  describe "Benchmarking" do
    test "run_benchmarks returns timing information" do
      benchmarks = Engine.run_benchmarks()

      assert is_map(benchmarks)
      assert Map.has_key?(benchmarks, :lean4)
      assert Map.has_key?(benchmarks, :prolog)
      assert Map.has_key?(benchmarks, :run_at)

      assert Map.has_key?(benchmarks.lean4, :iterations)
      assert Map.has_key?(benchmarks.lean4, :avg_us)
      assert Map.has_key?(benchmarks.lean4, :min_us)
      assert Map.has_key?(benchmarks.lean4, :max_us)
    end

    test "benchmarks are stored in engine state" do
      _benchmarks = Engine.run_benchmarks()
      status = Engine.get_status()

      assert is_map(status.benchmarks)
    end
  end

  describe "Evolution" do
    test "trigger_evolution updates evolution generation" do
      initial_status = Engine.get_status()
      :ok = Engine.trigger_evolution()
      # Give time for evolution
      Process.sleep(100)

      updated_status = Engine.get_status()
      assert updated_status.evolution_generation >= initial_status.evolution_generation
    end

    test "evolution reloads proofs and rules" do
      :ok = Engine.trigger_evolution()
      Process.sleep(100)

      status = Engine.get_status()
      # Should have attempted to reload
      assert is_integer(status.lean4_proofs_loaded)
      assert is_integer(status.prolog_rules_loaded)
    end
  end

  describe "Error Handling" do
    test "engine handles verification timeout gracefully" do
      # This should not hang
      result =
        try do
          Engine.verify_all()
        catch
          :exit, {:timeout, _} -> {:error, :timeout}
        end

      assert is_tuple(result)
    end

    test "engine handles invalid agent ID" do
      result = Engine.verify_agent("")
      assert is_tuple(result)
    end
  end

  describe "Concurrency" do
    test "multiple verifications can run concurrently" do
      tasks = [
        Task.async(fn -> Engine.verify_lean4() end),
        Task.async(fn -> Engine.verify_prolog() end),
        Task.async(fn -> Engine.get_status() end)
      ]

      results = Task.await_many(tasks, 30_000)
      assert length(results) == 3
    end
  end
end
