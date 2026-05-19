defmodule Prismatic.PrismaticUI.ContractsTest do
  use ExUnit.Case, async: true

  alias Prismatic.PrismaticUI

  alias Prismatic.PrismaticUI.{
    GraphSnapshot,
    InteractionEvent,
    MetricSnapshot,
    Provenance,
    TemporalSeries,
    WidgetContract
  }

  describe "Provenance" do
    test "real/2 marks the entry as real with high confidence" do
      prov = Provenance.real(:runtime, "BEAM introspection", confidence: 1.0)
      assert prov.real_data?
      refute prov.demo?
      assert prov.source_type == :runtime
      assert prov.confidence == 1.0
    end

    test "demo/2 marks the entry as demo with zero confidence" do
      prov = Provenance.demo("missing adapter")
      refute prov.real_data?
      assert prov.demo?
      assert prov.source_type == :demo
      assert prov.confidence == 0.0
      assert prov.warnings != []
    end

    test "ui_label/1 returns DEMO FALLBACK for demo provenance" do
      assert Provenance.ui_label(Provenance.demo("x")) == "DEMO FALLBACK"
    end

    test "ui_label/1 surfaces source_type for real provenance" do
      assert Provenance.ui_label(Provenance.real(:graph, "graph store")) == "GRAPH"
      assert Provenance.ui_label(Provenance.real(:telemetry, "tel")) == "TELEMETRY"
      assert Provenance.ui_label(Provenance.real(:mcp, "mcp")) == "MCP"
    end

    test "new/1 rejects invalid source_type" do
      assert_raise ArgumentError, fn ->
        Provenance.new(%{source_type: :bogus, source_label: "x"})
      end
    end

    test "new/1 rejects out-of-range confidence" do
      assert_raise ArgumentError, fn ->
        Provenance.new(%{source_type: :runtime, source_label: "x", confidence: 1.5})
      end
    end

    # Invariant: real_data? and demo? cannot both be true. Without this
    # guard, ui_label/1 would silently render "DEMO FALLBACK" over a real
    # data source, contradicting the real_data? flag.
    test "new/1 rejects contradictory real_data?/demo? combination" do
      assert_raise ArgumentError, ~r/Provenance invariant violated/, fn ->
        Provenance.new(%{
          source_type: :runtime,
          source_label: "contradictory",
          real_data?: true,
          demo?: true
        })
      end
    end

    # Invariant: real_data? and demo? are exhaustive — the UI only
    # branches on demo?, so a `both-false` state has no rendering
    # semantics. This catches callers who explicitly set demo?: false
    # without setting real_data?: true.
    test "new/1 rejects ambiguous both-false real_data?/demo?" do
      assert_raise ArgumentError, ~r/Provenance invariant violated/, fn ->
        Provenance.new(%{
          source_type: :runtime,
          source_label: "ambiguous",
          real_data?: false,
          demo?: false
        })
      end
    end

    test "new/1 derives demo? = not real_data? when only real_data? is set" do
      real = Provenance.new(%{source_type: :runtime, source_label: "x", real_data?: true})
      assert real.real_data? and not real.demo?

      demo = Provenance.new(%{source_type: :runtime, source_label: "x", real_data?: false})
      assert demo.demo? and not demo.real_data?
    end
  end

  describe "MetricSnapshot" do
    test "new/1 builds a snapshot with computed delta + trend" do
      m = MetricSnapshot.new(%{key: :foo, label: "Foo", value: 10, previous_value: 8})
      assert m.delta == 2
      assert m.trend == :up
    end

    test "new/1 stores tone, formatter, provenance" do
      prov = Provenance.real(:runtime, "x")

      m =
        MetricSnapshot.new(%{
          key: :foo,
          label: "Foo",
          value: 1,
          tone: :good,
          formatter: :number,
          provenance: prov
        })

      assert m.tone == :good
      assert m.formatter == :number
      assert m.provenance == prov
    end

    test "new/1 rejects invalid tone" do
      assert_raise ArgumentError, fn ->
        MetricSnapshot.new(%{key: :foo, label: "Foo", value: 1, tone: :rainbow})
      end
    end
  end

  describe "GraphSnapshot" do
    test "new/1 accepts node + edge maps" do
      snap =
        GraphSnapshot.new(%{
          nodes: [%{id: "a", label: "A"}],
          edges: [%{id: "e1", source: "a", target: "a"}]
        })

      assert GraphSnapshot.node_count(snap) == 1
      assert GraphSnapshot.edge_count(snap) == 1
      refute GraphSnapshot.empty?(snap)
    end

    test "empty?/1 detects empty topology" do
      assert GraphSnapshot.empty?(GraphSnapshot.new(%{nodes: [], edges: []}))
    end
  end

  describe "TemporalSeries" do
    test "new/1 stores points + interval" do
      now = DateTime.utc_now()

      ts =
        TemporalSeries.new(%{
          key: :latency,
          label: "Latency",
          points: [%{timestamp: now, value: 42}],
          interval: :minute
        })

      assert ts.interval == :minute
      assert TemporalSeries.last_value(ts) == 42
    end

    test "last_value/1 returns nil for empty series" do
      ts = TemporalSeries.new(%{key: :x, label: "X", points: []})
      assert TemporalSeries.last_value(ts) == nil
    end

    # Defensive nil-safety regression: malformed points (non-maps or maps
    # without :value) must NOT raise KeyError/UndefinedFunctionError. The
    # caller (WidgetRegistry.safe_snapshot) only wraps adapter.snapshot/1,
    # not post-construction accessor calls, so a raise here would propagate
    # uncaught into LiveView render.
    test "last_value/1 returns nil for points without :value key" do
      ts = TemporalSeries.new(%{key: :x, label: "X", points: [%{ts: ~U[2026-05-19 00:00:00Z]}]})
      assert TemporalSeries.last_value(ts) == nil
    end

    test "last_value/1 returns nil for non-map elements" do
      ts = TemporalSeries.new(%{key: :x, label: "X", points: [:malformed]})
      assert TemporalSeries.last_value(ts) == nil
    end
  end

  describe "InteractionEvent" do
    test "new/1 auto-generates an id and timestamp" do
      e = InteractionEvent.new(%{widget_id: :foo, event_type: :select})
      assert is_binary(e.id)
      assert match?(%DateTime{}, e.timestamp)
    end

    test "new/1 rejects unknown event types" do
      assert_raise ArgumentError, fn ->
        InteractionEvent.new(%{widget_id: :foo, event_type: :explode})
      end
    end

    test "event_types/0 lists the canonical set" do
      assert :refresh in InteractionEvent.event_types()
      assert :node_select in InteractionEvent.event_types()
    end
  end

  describe "WidgetContract" do
    test "new/1 validates family, type, status, capabilities" do
      contract =
        WidgetContract.new(%{
          id: :foo,
          key: "foo.bar",
          title: "Foo",
          type: :metric_panel,
          family: :runtime,
          capabilities: [:refresh, :inspect]
        })

      assert contract.family == :runtime
      assert contract.capabilities == [:refresh, :inspect]
    end

    test "new/1 rejects invalid family" do
      assert_raise ArgumentError, fn ->
        WidgetContract.new(%{id: :a, key: "a", title: "A", type: :metric_panel, family: :neptune})
      end
    end

    test "new/1 rejects invalid capability" do
      assert_raise ArgumentError, fn ->
        WidgetContract.new(%{
          id: :a,
          key: "a",
          title: "A",
          type: :metric_panel,
          family: :runtime,
          capabilities: [:transcendence]
        })
      end
    end

    test "mark_stale/1 flips status + stale?" do
      contract =
        WidgetContract.new(%{
          id: :a,
          key: "a",
          title: "A",
          type: :metric_panel,
          family: :runtime
        })
        |> WidgetContract.mark_stale()

      assert contract.stale?
      assert contract.status == :stale
    end

    test "mark_error/2 stores the reason and flips status" do
      contract =
        WidgetContract.new(%{
          id: :a,
          key: "a",
          title: "A",
          type: :metric_panel,
          family: :runtime
        })
        |> WidgetContract.mark_error(:boom)

      assert contract.status == :error
      assert contract.error == :boom
    end

    test "capable?/2 reflects declared capabilities" do
      contract =
        WidgetContract.new(%{
          id: :a,
          key: "a",
          title: "A",
          type: :metric_panel,
          family: :runtime,
          capabilities: [:refresh]
        })

      assert WidgetContract.capable?(contract, :refresh)
      refute WidgetContract.capable?(contract, :simulate)
    end
  end

  describe "PrismaticUI namespace helpers" do
    test "tones/0, statuses/0, visual_kinds/0 are stable lists" do
      assert :info in PrismaticUI.tones()
      assert :online in PrismaticUI.statuses()
      assert :chart in PrismaticUI.visual_kinds()
    end
  end
end
