defmodule PrismaticHydraNexus.Resolution.DispatcherTest do
  use ExUnit.Case

  alias PrismaticHydraNexus.Resolution.Dispatcher
  alias PrismaticNexus.Resolution.CanonicalStore
  alias PrismaticNexus.Resolution.Temporal

  setup do
    CanonicalStore.clear()
    Temporal.clear()
    Dispatcher.reset_metrics()
    :ok
  end

  describe "dispatch/1" do
    test "dispatches a valid Hydra change event" do
      event = %{
        event_type: :change_detected,
        source: "prismatic_hydra",
        timestamp: DateTime.utc_now(),
        payload: %{
          adapter_key: "czech_ares",
          entity_key: "21893641",
          classification: :new,
          data: %{name: "Navigara AI s.r.o.", ico: "21893641"}
        },
        metadata: %{
          adapter_key: "czech_ares",
          category: "czech",
          correlation_id: "test123"
        }
      }

      assert :ok = Dispatcher.dispatch(event)

      # Entity should be in the canonical store
      entities = CanonicalStore.find_by_identifier(:ico, "21893641")
      assert length(entities) > 0
    end

    test "dispatches global domain event" do
      event = %{
        event_type: :change_detected,
        source: "prismatic_hydra",
        timestamp: DateTime.utc_now(),
        payload: %{
          adapter_key: "global_shodan",
          classification: :new,
          data: %{domain: "example.com", ip: "1.2.3.4"}
        },
        metadata: %{adapter_key: "global_shodan", category: "global"}
      }

      assert :ok = Dispatcher.dispatch(event)
    end

    test "dispatches sanctions event" do
      event = %{
        event_type: :change_detected,
        source: "prismatic_hydra",
        timestamp: DateTime.utc_now(),
        payload: %{
          adapter_key: "sanctions_ofac",
          classification: :new,
          data: %{name: "Test Person", country: "RU"}
        },
        metadata: %{adapter_key: "sanctions_ofac"}
      }

      assert :ok = Dispatcher.dispatch(event)
    end

    test "returns error for invalid event format" do
      assert {:error, _reason} = Dispatcher.dispatch(%{})
    end

    test "handles event without explicit payload" do
      event = %{
        adapter_key: "czech_ares",
        data: %{name: "Simple Corp", ico: "12345678"},
        payload: %{
          adapter_key: "czech_ares",
          data: %{name: "Simple Corp", ico: "12345678"}
        },
        metadata: %{}
      }

      assert :ok = Dispatcher.dispatch(event)
    end
  end

  describe "dispatch_batch/1" do
    test "dispatches multiple events" do
      events = [
        %{
          payload: %{adapter_key: "czech_ares", data: %{name: "Corp A", ico: "11111111"}},
          metadata: %{adapter_key: "czech_ares"}
        },
        %{
          payload: %{adapter_key: "czech_ares", data: %{name: "Corp B", ico: "22222222"}},
          metadata: %{adapter_key: "czech_ares"}
        }
      ]

      assert {:ok, count} = Dispatcher.dispatch_batch(events)
      assert count == 2
    end

    test "handles empty batch" do
      assert {:ok, 0} = Dispatcher.dispatch_batch([])
    end
  end

  describe "metrics/0" do
    test "returns initial metrics" do
      metrics = Dispatcher.metrics()
      assert metrics.dispatched == 0
      assert metrics.resolved == 0
      assert metrics.created == 0
      assert metrics.merged == 0
      assert metrics.errors == 0
    end

    test "updates metrics after dispatch" do
      event = %{
        payload: %{adapter_key: "czech_ares", data: %{name: "Metrics Corp", ico: "33333333"}},
        metadata: %{adapter_key: "czech_ares"}
      }

      Dispatcher.dispatch(event)

      metrics = Dispatcher.metrics()
      assert metrics.dispatched == 1
      assert metrics.resolved == 1
      assert metrics.created == 1
    end
  end

  describe "reset_metrics/0" do
    test "resets all counters" do
      event = %{
        payload: %{adapter_key: "czech_ares", data: %{name: "Reset Corp", ico: "44444444"}},
        metadata: %{adapter_key: "czech_ares"}
      }

      Dispatcher.dispatch(event)
      assert :ok = Dispatcher.reset_metrics()

      metrics = Dispatcher.metrics()
      assert metrics.dispatched == 0
    end
  end

  describe "cross-adapter entity merging" do
    test "merges entities from different adapters with same ICO" do
      # First event from ARES
      event_1 = %{
        payload: %{adapter_key: "czech_ares", data: %{name: "Navigara AI s.r.o.", ico: "21893641", status: "active"}},
        metadata: %{adapter_key: "czech_ares"}
      }

      # Second event from Justice
      event_2 = %{
        payload: %{adapter_key: "czech_justice", data: %{name: "Navigara AI s.r.o.", ico: "21893641", legal_form: "s.r.o."}},
        metadata: %{adapter_key: "czech_justice"}
      }

      :ok = Dispatcher.dispatch(event_1)
      :ok = Dispatcher.dispatch(event_2)

      # Should have resolved to single entity
      entities = CanonicalStore.find_by_identifier(:ico, "21893641")
      assert length(entities) == 1

      merged = List.first(entities)
      assert merged.source_count >= 1
      assert length(merged.evidence_chain) >= 2
    end
  end
end
