defmodule Prismatic.DueDiligence.Adapters.StaticTest do
  use ExUnit.Case, async: false

  alias Prismatic.DueDiligence
  alias Prismatic.DueDiligence.Adapters.Static

  describe "collect/1" do
    test "returns the contract envelope with hardcoded signals" do
      ctx = %{run_id: "test-1", subject: "Acme s.r.o.", options: %{sources: [:internal]}}

      assert {:ok, %{signals: signals, sources: sources, flags: []}} = Static.collect(ctx)

      assert length(signals) == 2
      assert Enum.all?(signals, &is_binary(&1.id))
      assert Enum.all?(signals, fn s -> s.weight >= 0.0 and s.weight <= 1.0 end)
      assert Enum.all?(signals, fn s -> s.confidence >= 0.0 and s.confidence <= 1.0 end)

      registry_signal = Enum.find(signals, &(&1.type == :registry))
      assert registry_signal.value == "Acme s.r.o."
      assert :positive in registry_signal.flags

      assert length(sources) == 2
      assert Enum.all?(sources, &(&1.status == :ok))
    end

    test "returns error for missing subject" do
      assert {:error, :missing_subject} = Static.collect(%{})
    end
  end

  describe "@behaviour conformance" do
    test "declares Prismatic.DueDiligence.SignalCollector.Adapter behaviour" do
      behaviours =
        Static.module_info(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Prismatic.DueDiligence.SignalCollector.Adapter in behaviours
    end
  end

  describe "end-to-end through DueDiligence.run/1" do
    setup do
      previous = Application.get_env(:prismatic_core, :due_diligence_adapter)
      Application.put_env(:prismatic_core, :due_diligence_adapter, Static)

      on_exit(fn ->
        if previous do
          Application.put_env(:prismatic_core, :due_diligence_adapter, previous)
        else
          Application.delete_env(:prismatic_core, :due_diligence_adapter)
        end
      end)

      :ok
    end

    test "DueDiligence.run/1 produces non-degraded report with the static adapter" do
      assert {:ok, report} = DueDiligence.run(%{subject: "Acme s.r.o."})

      # 2 real signals from the static adapter (no fallback substitution)
      assert length(report.signals) == 2

      # External evidence present -> not flagged with :no_external_data
      refute Enum.any?(report.flags, &(&1.code == :no_external_data))

      # Risk level computed from signals (not :unknown)
      assert report.risk.level in [:low, :medium, :high, :critical]

      assert report.status == :completed
    end
  end
end
