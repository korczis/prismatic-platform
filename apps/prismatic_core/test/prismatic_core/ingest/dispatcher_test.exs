defmodule PrismaticCore.Ingest.DispatcherTest do
  @moduledoc """
  Unit tests for the Dispatcher's pure helpers.

  Integration tests against a live Postgres (LISTEN/NOTIFY, FOR UPDATE SKIP
  LOCKED, transactional claim) live in the `prismatic` app with
  `Prismatic.DataCase` — those will be added with the first domain adopter
  in Phase 2C. `prismatic_core` has no repo of its own, so we unit-test the
  pieces that are decidable without a database.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Dispatcher

  defp success_report do
    %{
      envelope_id: "env_test",
      status: :ok,
      handlers: [
        %{name: :postgres, criticality: :hard, result: :ok},
        %{name: :kuzu, criticality: :soft, result: :ok},
        %{name: :meilisearch, criticality: :soft, result: :ok}
      ],
      duration_us: 1234
    }
  end

  defp hard_failure_report do
    %{
      envelope_id: "env_test",
      status: :aborted,
      handlers: [
        %{name: :postgres, criticality: :hard, result: {:error, :connection_refused}},
        %{name: :kuzu, criticality: :soft, result: :degraded}
      ],
      duration_us: 5678
    }
  end

  defp soft_only_degraded_report do
    # All handlers :soft; Kuzu returned :degraded. fanout status is :ok.
    %{
      envelope_id: "env_test",
      status: :ok,
      handlers: [
        %{name: :postgres, criticality: :hard, result: :ok},
        %{name: :kuzu, criticality: :soft, result: :degraded},
        %{name: :meilisearch, criticality: :soft, result: {:error, :timeout}}
      ],
      duration_us: 4321
    }
  end

  describe "classify_fanout/1" do
    test "returns :success when fan-out status is :ok" do
      assert Dispatcher.classify_fanout(success_report()) == :success
    end

    test "returns :success even when soft handlers degraded" do
      # Dispatcher trusts the fan-out's own verdict — soft failures stay in
      # handler_results, but the row still marks dispatched.
      assert Dispatcher.classify_fanout(soft_only_degraded_report()) == :success
    end

    test "returns {:retry, reason} when fan-out aborted on a hard failure" do
      assert {:retry, reason} = Dispatcher.classify_fanout(hard_failure_report())
      assert reason =~ "postgres"
      assert reason =~ "connection_refused"
    end

    test "retry reason names the specific hard handler that failed" do
      report =
        hard_failure_report()
        |> put_in([:handlers, Access.at(0), :name], :specific_pg_handler)

      assert {:retry, reason} = Dispatcher.classify_fanout(report)
      assert reason =~ "specific_pg_handler"
    end
  end

  describe "update_attrs/4 — success path" do
    test "sets dispatched_at and clears last_error" do
      now = ~U[2026-04-24 21:30:00.000000Z]
      attrs = Dispatcher.update_attrs(:success, 0, success_report(), now)

      assert attrs.dispatched_at == now
      assert attrs.last_attempt_at == now
      assert is_nil(attrs.last_error)
    end

    test "does NOT bump retry_count on success" do
      now = ~U[2026-04-24 21:30:00.000000Z]
      attrs = Dispatcher.update_attrs(:success, 5, success_report(), now)
      refute Map.has_key?(attrs, :retry_count)
    end

    test "captures handler_results for audit" do
      now = ~U[2026-04-24 21:30:00.000000Z]
      attrs = Dispatcher.update_attrs(:success, 0, success_report(), now)

      assert %{"handlers" => handlers} = attrs.handler_results
      assert length(handlers) == 3
      pg_entry = Enum.find(handlers, &(&1["name"] == "postgres"))
      assert pg_entry["criticality"] == "hard"
      assert pg_entry["result"] == ":ok"
    end
  end

  describe "update_attrs/4 — retry path" do
    test "increments retry_count and records the reason in last_error" do
      now = ~U[2026-04-24 21:30:00.000000Z]
      attrs = Dispatcher.update_attrs({:retry, "postgres down"}, 2, hard_failure_report(), now)

      assert attrs.retry_count == 3
      assert attrs.last_error == "postgres down"
      assert attrs.last_attempt_at == now
    end

    test "does NOT set dispatched_at on retry" do
      now = ~U[2026-04-24 21:30:00.000000Z]
      attrs = Dispatcher.update_attrs({:retry, "x"}, 0, hard_failure_report(), now)
      refute Map.has_key?(attrs, :dispatched_at)
    end

    test "handler_results captured even on retry (for diagnostic replay)" do
      now = ~U[2026-04-24 21:30:00.000000Z]
      attrs = Dispatcher.update_attrs({:retry, "x"}, 0, hard_failure_report(), now)

      assert %{"handlers" => [_ | _]} = attrs.handler_results
    end
  end

  describe "handler_results_as_jsonb/1" do
    test "stringifies every atom so the map is JSONB-safe" do
      jsonb = Dispatcher.handler_results_as_jsonb(success_report())

      assert [%{"name" => "postgres", "criticality" => "hard", "result" => ":ok"} | _] =
               jsonb["handlers"]
    end

    test "serializes error tuples via inspect/1 (structured but stringly-typed)" do
      jsonb = Dispatcher.handler_results_as_jsonb(hard_failure_report())
      pg = Enum.find(jsonb["handlers"], &(&1["name"] == "postgres"))

      assert pg["result"] =~ "connection_refused"
      assert pg["result"] =~ "error"
    end

    test "preserves handler order" do
      jsonb = Dispatcher.handler_results_as_jsonb(success_report())
      names = Enum.map(jsonb["handlers"], & &1["name"])
      assert names == ["postgres", "kuzu", "meilisearch"]
    end

    test "handles empty handler list (boot state with no adopters yet)" do
      empty_report = %{envelope_id: "x", status: :ok, handlers: [], duration_us: 0}
      jsonb = Dispatcher.handler_results_as_jsonb(empty_report)
      assert jsonb == %{"handlers" => []}
    end
  end
end
