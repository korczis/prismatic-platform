defmodule Prismatic.PrismaticUI.WidgetRegistryTest do
  use ExUnit.Case, async: true

  alias Prismatic.PrismaticUI.{WidgetContract, WidgetRegistry}

  describe "list_widgets/0" do
    test "returns every foundational widget id" do
      ids = WidgetRegistry.list_widgets() |> Enum.map(& &1.id) |> MapSet.new()

      expected =
        MapSet.new([
          :runtime_overview,
          :telemetry_surface,
          :topology_overview,
          :agent_orchestration,
          :mcp_surface,
          :quality_gates,
          :evidence_chain,
          :monte_carlo_surface,
          :bifurcation_surface,
          :demo_fallback
        ])

      assert MapSet.subset?(expected, ids)
    end

    test "every returned widget is a valid WidgetContract" do
      Enum.each(WidgetRegistry.list_widgets(), fn contract ->
        assert %WidgetContract{} = contract
        assert is_atom(contract.id)
        assert contract.family in WidgetContract.families()
        assert contract.type in WidgetContract.widget_types()
        assert contract.provenance != nil
      end)
    end
  end

  describe "list_widgets/1 with filters" do
    test "filters by family" do
      contracts = WidgetRegistry.list_widgets(%{family: :simulation})

      assert contracts != []

      Enum.each(contracts, fn c ->
        assert c.family == :simulation
      end)
    end

    test "filters by demo? flag" do
      demo = WidgetRegistry.list_widgets(%{demo?: true})
      real = WidgetRegistry.list_widgets(%{demo?: false})

      assert Enum.all?(demo, & &1.demo?)
      assert Enum.all?(real, &(not &1.demo?))
    end
  end

  describe "get_widget/1" do
    test "returns {:ok, contract} for known ids" do
      assert {:ok, %WidgetContract{id: :runtime_overview}} =
               WidgetRegistry.get_widget(:runtime_overview)
    end

    test "returns {:error, :unknown_widget} for unknown ids" do
      assert {:error, :unknown_widget} = WidgetRegistry.get_widget(:nonexistent_widget)
    end
  end

  describe "refresh_widget/2" do
    test "produces a fresh contract" do
      assert {:ok, %WidgetContract{id: :runtime_overview, last_updated_at: %DateTime{}}} =
               WidgetRegistry.refresh_widget(:runtime_overview)
    end

    test "returns error for unknown id" do
      assert {:error, :unknown_widget} = WidgetRegistry.refresh_widget(:nope)
    end
  end

  describe "handle_event/4" do
    test "routes known events to the adapter" do
      assert {:ok, _ack} =
               WidgetRegistry.handle_event(:runtime_overview, :refresh, %{}, %{user: "tester"})
    end

    test "rejects unknown widget ids" do
      assert {:error, :unknown_widget} =
               WidgetRegistry.handle_event(:nope, :refresh)
    end

    test "rejects unknown event types via InteractionEvent validation" do
      assert_raise ArgumentError, fn ->
        WidgetRegistry.handle_event(:runtime_overview, :explode)
      end
    end
  end

  describe "source_health/0" do
    test "groups widgets by source_type with real/demo counts" do
      health = WidgetRegistry.source_health()

      assert is_map(health)

      Enum.each(health, fn {_source_type, stats} ->
        assert is_integer(stats.total)
        assert is_integer(stats.real)
        assert is_integer(stats.demo)
        assert stats.real + stats.demo == stats.total
        assert is_float(stats.confidence_avg)
      end)
    end
  end

  describe "widget_families/0 and widget_capabilities/0" do
    test "returns canonical lists" do
      assert :runtime in WidgetRegistry.widget_families()
      assert :refresh in WidgetRegistry.widget_capabilities()
    end
  end

  # The list_widgets/1 contract changed from silently dropping failed
  # adapters to surfacing them as observable error-state widgets. These
  # tests exercise both the happy path and the failure path of
  # build_error_contract/3 directly so the new behaviour has explicit
  # regression coverage (was P1 in pre-push AI review on 3c09f620d4).
  describe "build_error_contract/3 (error contract surfacing)" do
    test "returns a status: :error WidgetContract for a crashing adapter" do
      reason = {:adapter_crash, :fake_adapter, %RuntimeError{message: "boom"}}
      contract = WidgetRegistry.build_error_contract(:fake_widget, :fake_adapter, reason)

      assert %WidgetContract{} = contract
      assert contract.id == :fake_widget
      assert contract.status == :error
      assert contract.family == :runtime
      assert contract.demo? == true
      assert contract.confidence == 0.0
      assert contract.error != nil
      assert is_list(contract.errors) and contract.errors != []
      assert %{metrics: []} = contract.payload
    end

    test "caps the inspected reason to bound log + payload size" do
      huge = String.duplicate("X", 5_000)
      contract = WidgetRegistry.build_error_contract(:fake_widget, :fake_adapter, huge)

      # The rendered reason must be bounded (capped + ellipsis) so neither
      # the WidgetContract payload nor the Logger.warning carry unbounded
      # binaries when adapter failures cascade.
      assert byte_size(contract.error) <= 260
      assert byte_size(hd(contract.errors)) <= 260
    end

    test "every list_widgets/0 result preserves the registered count" do
      # Even if a future adapter starts crashing, list_widgets/0 must
      # still return one contract per registered entry — never silently
      # drop. This is the observable contract that build_error_contract
      # exists to maintain.
      contracts = WidgetRegistry.list_widgets()
      assert length(contracts) == 10

      Enum.each(contracts, fn c ->
        assert %WidgetContract{} = c
        assert c.status in [:ok, :loading, :stale, :error, :empty, :unknown]
      end)
    end
  end
end
