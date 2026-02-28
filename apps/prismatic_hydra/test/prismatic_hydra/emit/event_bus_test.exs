defmodule PrismaticHydra.Emit.EventBusTest do
  use ExUnit.Case

  alias PrismaticHydra.Emit.EventBus

  describe "subscribe/1 and emit_change/1" do
    test "subscriber receives change events" do
      EventBus.subscribe("hydra:changes")

      EventBus.emit_change(%{
        adapter_key: "czech_ares",
        entity_key: "12345678",
        classification: :modified,
        data: %{name: "ACME"}
      })

      assert_receive {:hydra_event, event}, 1000
      assert event.event_type == :change_detected
      assert event.source == "prismatic_hydra"
      assert event.payload.adapter_key == "czech_ares"
      assert event.payload.classification == :modified
      assert %DateTime{} = event.timestamp
      assert is_binary(event.metadata.correlation_id)
    end

    test "category-specific subscription works" do
      EventBus.subscribe("hydra:changes:czech")

      EventBus.emit_change(%{
        adapter_key: "czech_ares",
        entity_key: "12345678",
        classification: :new,
        data: %{}
      })

      assert_receive {:hydra_event, event}, 1000
      assert event.payload.adapter_key == "czech_ares"
    end

    test "adapter-specific subscription works" do
      EventBus.subscribe("hydra:changes:czech_ares")

      EventBus.emit_change(%{
        adapter_key: "czech_ares",
        entity_key: "entity1",
        classification: :confirmed,
        data: %{}
      })

      assert_receive {:hydra_event, event}, 1000
      assert event.payload.entity_key == "entity1"
    end

    test "unrelated subscriptions do not receive events" do
      EventBus.subscribe("hydra:changes:global")

      EventBus.emit_change(%{
        adapter_key: "czech_ares",
        entity_key: "12345678",
        classification: :new,
        data: %{}
      })

      refute_receive {:hydra_event, _}, 200
    end
  end

  describe "emit_pipeline_event/3" do
    test "emits pipeline lifecycle events" do
      EventBus.subscribe("hydra:pipeline:czech")

      EventBus.emit_pipeline_event(:czech, :pipeline_started, %{adapters: 34})

      assert_receive {:hydra_event, event}, 1000
      assert event.event_type == :pipeline_started
      assert event.payload.adapters == 34
      assert event.metadata.pipeline == :czech
    end
  end

  describe "emit_error/1" do
    test "emits error events to error topic" do
      EventBus.subscribe("hydra:errors")

      EventBus.emit_error(%{
        adapter_key: "czech_ares",
        error: :timeout,
        entity_key: "12345678"
      })

      assert_receive {:hydra_event, event}, 1000
      assert event.event_type == :adapter_error
      assert event.payload.error == :timeout
    end
  end

  describe "emit_changes_batch/1" do
    test "emits multiple events" do
      EventBus.subscribe("hydra:changes")

      changes = [
        %{adapter_key: "czech_ares", entity_key: "1", classification: :new, data: %{}},
        %{adapter_key: "czech_ares", entity_key: "2", classification: :modified, data: %{}},
        %{adapter_key: "czech_ares", entity_key: "3", classification: :confirmed, data: %{}}
      ]

      EventBus.emit_changes_batch(changes)

      assert_receive {:hydra_event, _}, 1000
      assert_receive {:hydra_event, _}, 1000
      assert_receive {:hydra_event, _}, 1000
    end
  end

  describe "unsubscribe/1" do
    test "stops receiving events after unsubscribe" do
      # Subscribe to a specific adapter topic
      EventBus.subscribe("hydra:changes:unsub_adapter")

      EventBus.emit_change(%{
        adapter_key: "unsub_adapter",
        entity_key: "1",
        classification: :new,
        data: %{}
      })

      assert_receive {:hydra_event, _}, 1000

      EventBus.unsubscribe("hydra:changes:unsub_adapter")

      EventBus.emit_change(%{
        adapter_key: "unsub_adapter",
        entity_key: "2",
        classification: :new,
        data: %{}
      })

      refute_receive {:hydra_event, _}, 200
    end
  end
end
