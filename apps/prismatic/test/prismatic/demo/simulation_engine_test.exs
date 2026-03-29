defmodule Prismatic.Demo.SimulationEngineTest do
  @moduledoc """
  Tests for the deterministic simulation engine.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Demo.SimulationEngine

  setup do
    # Ensure SimulationEngine is running (may already be started by app supervisor)
    case GenServer.whereis(SimulationEngine) do
      nil ->
        {:ok, _pid} = SimulationEngine.start_link([])

      _pid ->
        :ok
    end

    :ok
  end

  describe "simulate/2" do
    test "returns ok tuple with result and trace for osint_email" do
      {:ok, result} = SimulationEngine.simulate(:osint_email, %{email: "test@example.com"})

      assert is_map(result)
      assert Map.has_key?(result, :_trace)
      assert result._trace.simulated == true
      assert result._trace.data_source == :synthetic
      assert result._trace.operation == :osint_email
      assert is_list(result._trace.decision_path)
      assert length(result._trace.decision_path) > 0
    end

    test "returns ok tuple with result and trace for dd_company" do
      {:ok, result} = SimulationEngine.simulate(:dd_company, %{company: "Test Corp"})

      assert result._trace.simulated == true
      assert result._trace.operation == :dd_company
      assert result.confidence > 0
    end

    test "returns ok tuple with result and trace for agent_decision" do
      {:ok, result} = SimulationEngine.simulate(:agent_decision, %{target: "test"})

      assert result._trace.simulated == true
      assert result._trace.operation == :agent_decision
      assert is_list(result._trace.decision_path)
    end

    test "is deterministic - same input produces same output" do
      input = %{email: "deterministic@test.com"}

      {:ok, result1} = SimulationEngine.simulate(:osint_email, input)
      {:ok, result2} = SimulationEngine.simulate(:osint_email, input)

      # Same input hash
      assert result1._trace.input_hash == result2._trace.input_hash
      # Same result data
      assert result1.result == result2.result
      assert result1.confidence == result2.confidence
      assert result1.risk_score == result2.risk_score
    end

    test "different inputs produce different execution IDs" do
      {:ok, result1} = SimulationEngine.simulate(:osint_email, %{email: "a@test.com"})
      {:ok, result2} = SimulationEngine.simulate(:osint_email, %{email: "b@test.com"})

      # Different execution IDs (incremented)
      assert result2._trace.execution_id > result1._trace.execution_id
    end

    test "handles unknown operation gracefully" do
      {:ok, result} = SimulationEngine.simulate(:nonexistent_operation, %{})

      assert result._trace.simulated == true
      assert result.confidence == 0.0
    end

    test "trace includes timestamp" do
      {:ok, result} = SimulationEngine.simulate(:osint_email, %{email: "time@test.com"})

      assert %DateTime{} = result._trace.timestamp
    end

    test "trace includes non-negative duration" do
      {:ok, result} = SimulationEngine.simulate(:osint_email, %{email: "dur@test.com"})

      assert result._trace.duration_us >= 0
    end
  end

  describe "list_scenarios/0" do
    test "returns list of available scenarios" do
      scenarios = SimulationEngine.list_scenarios()

      assert is_list(scenarios)
      # Built-in scenarios should always be present
      assert length(scenarios) >= 3
    end
  end

  describe "get_scenario/1" do
    test "returns error for unknown operation" do
      assert {:error, :not_found} = SimulationEngine.get_scenario(:totally_unknown_xyz)
    end
  end

  describe "security properties" do
    test "results never contain real API keys" do
      {:ok, result} = SimulationEngine.simulate(:osint_email, %{email: "sec@test.com"})

      result_json = Jason.encode!(result)
      refute result_json =~ "sk-"
      refute result_json =~ "password"
    end

    test "results are always marked as synthetic" do
      for op <- [:osint_email, :dd_company, :agent_decision] do
        {:ok, result} = SimulationEngine.simulate(op, %{test: true})
        assert result._trace.data_source == :synthetic
        assert result._trace.simulated == true
      end
    end
  end
end
