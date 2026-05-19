defmodule Prismatic.PrismaticUI.AdaptersTest do
  use ExUnit.Case, async: true

  alias Prismatic.PrismaticUI.{Provenance, WidgetContract}

  alias Prismatic.PrismaticUI.Adapters.{
    AgentAdapter,
    DemoFallbackAdapter,
    EvidenceAdapter,
    GraphAdapter,
    MCPAdapter,
    QualityAdapter,
    RuntimeAdapter,
    SimulationAdapter,
    TelemetryAdapter
  }

  describe "RuntimeAdapter (always real)" do
    test "snapshot/1 returns a real BEAM-backed contract" do
      assert {:ok, contract} = RuntimeAdapter.snapshot(%{})
      assert %WidgetContract{} = contract
      refute contract.demo?
      assert %Provenance{real_data?: true, source_type: :runtime} = contract.provenance
      assert contract.confidence == 1.0
    end

    test "payload contains memory + process metrics" do
      {:ok, contract} = RuntimeAdapter.snapshot(%{})
      keys = contract.payload.metrics |> Enum.map(& &1.key)
      assert :memory_total_mb in keys
      assert :processes in keys
    end

    # Guard ordering matters: earlier clauses shadow later ones. Regression
    # test for the original bug where `count > 50_000` was placed before
    # `count > 100_000`, making the `:bad` clause dead code and silently
    # mis-labelling severe process explosions as warnings.
    test "tone_for_processes/1 returns :good below the warn threshold" do
      assert RuntimeAdapter.tone_for_processes(0) == :good
      assert RuntimeAdapter.tone_for_processes(1_000) == :good
      assert RuntimeAdapter.tone_for_processes(50_000) == :good
    end

    test "tone_for_processes/1 returns :warn between 50k and 100k" do
      assert RuntimeAdapter.tone_for_processes(50_001) == :warn
      assert RuntimeAdapter.tone_for_processes(75_000) == :warn
      assert RuntimeAdapter.tone_for_processes(100_000) == :warn
    end

    test "tone_for_processes/1 returns :bad above 100k (boundary regression)" do
      assert RuntimeAdapter.tone_for_processes(100_001) == :bad
      assert RuntimeAdapter.tone_for_processes(500_000) == :bad
      assert RuntimeAdapter.tone_for_processes(10_000_000) == :bad
    end
  end

  describe "TelemetryAdapter" do
    test "returns a contract (real or demo depending on telemetry availability)" do
      assert {:ok, contract} = TelemetryAdapter.snapshot(%{})
      assert %WidgetContract{family: :runtime} = contract
      assert contract.provenance.source_type in [:telemetry, :demo]
    end
  end

  describe "AgentAdapter" do
    test "returns a contract — real if registry module is reachable, demo otherwise" do
      assert {:ok, contract} = AgentAdapter.snapshot(%{})
      assert %WidgetContract{family: :orchestration} = contract
      assert contract.demo? in [true, false]
    end
  end

  describe "MCPAdapter" do
    test "returns a contract" do
      assert {:ok, contract} = MCPAdapter.snapshot(%{})
      assert %WidgetContract{family: :mcp} = contract
    end
  end

  describe "GraphAdapter" do
    test "returns a contract with a non-empty topology payload" do
      assert {:ok, contract} = GraphAdapter.snapshot(%{})
      assert %WidgetContract{family: :topology, type: :graph_panel} = contract
      assert %Prismatic.PrismaticUI.GraphSnapshot{} = contract.payload.graph
      refute Prismatic.PrismaticUI.GraphSnapshot.empty?(contract.payload.graph)
    end
  end

  describe "QualityAdapter" do
    test "returns a contract" do
      assert {:ok, contract} = QualityAdapter.snapshot(%{})
      assert %WidgetContract{family: :quality} = contract
    end
  end

  describe "EvidenceAdapter" do
    test "returns a contract" do
      assert {:ok, contract} = EvidenceAdapter.snapshot(%{})
      assert %WidgetContract{family: :evidence} = contract
    end
  end

  describe "SimulationAdapter" do
    test "returns a contract for monte_carlo variant" do
      assert {:ok, contract} = SimulationAdapter.snapshot(%{variant: :monte_carlo})
      assert %WidgetContract{family: :simulation} = contract
    end

    test "returns a contract for bifurcation variant" do
      assert {:ok, contract} = SimulationAdapter.snapshot(%{variant: :bifurcation})
      assert %WidgetContract{family: :simulation} = contract
    end
  end

  describe "DemoFallbackAdapter" do
    test "always returns a demo-marked contract" do
      assert {:ok, contract} = DemoFallbackAdapter.snapshot(%{})
      assert contract.demo?
      assert contract.provenance.demo?
      refute contract.provenance.real_data?
      assert contract.provenance.source_type == :demo
      assert contract.confidence == 0.0
    end

    test "carries an explicit warning" do
      {:ok, contract} = DemoFallbackAdapter.snapshot(%{})
      assert contract.provenance.warnings != []
    end
  end

  describe "demo fallback provenance contract" do
    test "every adapter that returns demo provenance also flips demo?" do
      adapters = [
        RuntimeAdapter,
        TelemetryAdapter,
        AgentAdapter,
        MCPAdapter,
        GraphAdapter,
        QualityAdapter,
        EvidenceAdapter,
        SimulationAdapter,
        DemoFallbackAdapter
      ]

      Enum.each(adapters, fn adapter ->
        {:ok, contract} = adapter.snapshot(adapter.default_params())

        if contract.provenance.demo? do
          refute contract.provenance.real_data?,
                 "#{inspect(adapter)} returned demo provenance but did not flip real_data?"

          assert contract.demo?,
                 "#{inspect(adapter)} returned demo provenance but did not flip contract.demo?"
        end
      end)
    end
  end
end
