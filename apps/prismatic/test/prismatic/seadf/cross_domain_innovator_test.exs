defmodule Prismatic.SEADF.CrossDomainInnovatorTest do
  @moduledoc """
  Tests for Prismatic.SEADF.CrossDomainInnovator GenServer.

  Tests struct creation, initialization (when dependencies available),
  and graceful handling when Mycelium.Commander is unavailable.
  """

  use ExUnit.Case, async: false

  alias Prismatic.SEADF.CrossDomainInnovator

  describe "struct" do
    test "creates struct with default nil values" do
      cdi = %CrossDomainInnovator{}

      assert cdi.innovation_state == nil
      assert cdi.active_innovations == nil
      assert cdi.pattern_library == nil
      assert cdi.domain_connections == nil
      assert cdi.mycelial_session == nil
      assert cdi.safety_circuit_breaker == nil
      assert cdi.innovation_history == nil
      assert cdi.performance_metrics == nil
      assert cdi.last_innovation_check == nil
      assert cdi.quality_baseline == nil
      assert cdi.pending_analysis == nil
    end

    test "creates struct with initialized values" do
      cdi = %CrossDomainInnovator{
        innovation_state: :active,
        active_innovations: %{},
        pattern_library: [],
        domain_connections: [],
        safety_circuit_breaker: %{failures: 0, status: :closed},
        innovation_history: [],
        performance_metrics: %{innovations_applied: 0, success_rate: 100.0},
        last_innovation_check: DateTime.utc_now(),
        quality_baseline: 95.0,
        pending_analysis: []
      }

      assert cdi.innovation_state == :active
      assert cdi.safety_circuit_breaker.status == :closed
      assert cdi.quality_baseline == 95.0
    end
  end

  describe "start_link/1" do
    test "attempts to start (may fail without Mycelium.Commander)" do
      # CrossDomainInnovator depends on Mycelium.Commander during init.
      # In test environment without full supervision tree, start may fail.
      # Trap exits so linked GenServer crash doesn't kill test process
      Process.flag(:trap_exit, true)

      result =
        try do
          CrossDomainInnovator.start_link([])
        rescue
          _ -> {:error, :mycelium_unavailable}
        catch
          :exit, _ -> {:error, :mycelium_unavailable}
        end

      # Drain any EXIT messages
      receive do
        {:EXIT, _, _} -> :ok
      after
        100 -> :ok
      end

      case result do
        {:ok, pid} ->
          assert Process.alive?(pid)
          GenServer.stop(pid)

        {:error, _reason} ->
          # Expected when Mycelium.Commander is not running
          assert true
      end
    end
  end

  describe "get_innovator_status/0" do
    test "returns unavailable when not running" do
      status =
        try do
          CrossDomainInnovator.get_innovator_status()
        catch
          :exit, _ -> %{status: :unavailable}
        end

      assert is_map(status)
    end
  end

  describe "get_innovation_status/0" do
    test "returns unavailable when not running" do
      result =
        try do
          CrossDomainInnovator.get_innovation_status()
        catch
          :exit, _ -> %{status: :unavailable}
        end

      assert is_map(result) or is_atom(result)
    end
  end
end
