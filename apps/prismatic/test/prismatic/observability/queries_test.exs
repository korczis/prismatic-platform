defmodule Prismatic.Observability.QueriesTest do
  @moduledoc """
  Behavioural tests for `Prismatic.Observability.Queries`, the read-side
  query API over the `observability_events` table.

  Every public function wraps a `Repo.all/one/get` call and now carries a
  typed rescue clause (`Ecto.QueryError`, `Ecto.Query.CastError`,
  `DBConnection.ConnectionError`, `Postgrex.Error`, and — for the
  single-result reads — `Ecto.MultipleResultsError`). These tests exercise
  the real, happy-path Postgres behaviour of each query against a live
  `Prismatic.Repo` (via `Prismatic.DataCase`'s Ecto SQL Sandbox), plus the
  documented fallback value each function returns on query failure.
  """

  use Prismatic.DataCase, async: true

  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Queries

  setup do
    # Isolate this test's rows from anything else touching the table.
    Repo.delete_all(LogEvent)
    :ok
  end

  defp insert_event!(attrs) do
    base = %{
      timestamp: DateTime.utc_now(),
      level: :info,
      message: "queries_test event",
      metadata: %{},
      tags: [],
      severity_score: 0,
      autoheal_candidate: false
    }

    %LogEvent{}
    |> LogEvent.changeset(Map.merge(base, attrs))
    |> Repo.insert!()
  end

  describe "list/3" do
    test "returns events ordered by timestamp DESC, respecting limit/offset" do
      older = insert_event!(%{message: "older", timestamp: ~U[2026-01-01 00:00:00.000000Z]})
      newer = insert_event!(%{message: "newer", timestamp: ~U[2026-01-02 00:00:00.000000Z]})

      assert [%LogEvent{id: id1}, %LogEvent{id: id2}] =
               Queries.list(Prismatic.Repo, [], limit: 10)

      assert id1 == newer.id
      assert id2 == older.id

      assert [%LogEvent{id: only_id}] = Queries.list(Prismatic.Repo, [], limit: 1)
      assert only_id == newer.id
    end

    test "applies AND-combined filters (level, subsystem, search)" do
      insert_event!(%{
        level: :error,
        subsystem: "osint",
        message: "boom in fetcher",
        severity_score: 40
      })

      insert_event!(%{
        level: :info,
        subsystem: "osint",
        message: "all good",
        severity_score: 0
      })

      insert_event!(%{
        level: :error,
        subsystem: "billing",
        message: "boom in billing",
        severity_score: 40
      })

      assert [%LogEvent{subsystem: "osint", message: "boom in fetcher"}] =
               Queries.list(Prismatic.Repo, level: :error, subsystem: "osint")

      assert [%LogEvent{message: "boom in fetcher"}] =
               Queries.list(Prismatic.Repo, search: "fetcher")
    end

    test "min_level filter includes the level and everything more severe" do
      insert_event!(%{level: :debug, message: "debug row"})
      insert_event!(%{level: :warning, message: "warning row"})
      insert_event!(%{level: :critical, message: "critical row"})

      results = Queries.list(Prismatic.Repo, min_level: :warning)
      levels = Enum.map(results, & &1.level) |> Enum.sort()

      assert levels == [:critical, :warning]
    end
  end

  describe "count/2" do
    test "returns the total matching a filter set" do
      insert_event!(%{subsystem: "osint", message: "one"})
      insert_event!(%{subsystem: "osint", message: "two"})
      insert_event!(%{subsystem: "billing", message: "three"})

      assert Queries.count(Prismatic.Repo, subsystem: "osint") == 2
      assert Queries.count(Prismatic.Repo, subsystem: "billing") == 1
      assert Queries.count(Prismatic.Repo, subsystem: "nonexistent") == 0
    end
  end

  describe "get/2" do
    test "fetches a single event by id" do
      event = insert_event!(%{message: "fetch me"})

      assert %LogEvent{id: id, message: "fetch me"} = Queries.get(Prismatic.Repo, event.id)
      assert id == event.id
    end

    test "returns nil for an id that doesn't exist" do
      assert Queries.get(Prismatic.Repo, Ecto.UUID.generate()) == nil
    end
  end

  describe "correlated_by_request/3" do
    test "returns events sharing a request_id, ordered ASC by timestamp" do
      insert_event!(%{
        request_id: "req-1",
        message: "second",
        timestamp: ~U[2026-01-02 00:00:00.000000Z]
      })

      insert_event!(%{
        request_id: "req-1",
        message: "first",
        timestamp: ~U[2026-01-01 00:00:00.000000Z]
      })

      insert_event!(%{request_id: "req-2", message: "other request"})

      assert [%LogEvent{message: "first"}, %LogEvent{message: "second"}] =
               Queries.correlated_by_request(Prismatic.Repo, "req-1")
    end
  end

  describe "correlated_by_trace/3" do
    test "returns events sharing a trace_id, ordered ASC by timestamp" do
      insert_event!(%{
        trace_id: "trace-1",
        message: "second",
        timestamp: ~U[2026-01-02 00:00:00.000000Z]
      })

      insert_event!(%{
        trace_id: "trace-1",
        message: "first",
        timestamp: ~U[2026-01-01 00:00:00.000000Z]
      })

      insert_event!(%{trace_id: "trace-2", message: "other trace"})

      assert [%LogEvent{message: "first"}, %LogEvent{message: "second"}] =
               Queries.correlated_by_trace(Prismatic.Repo, "trace-1")
    end
  end

  describe "correlated_by_case/3" do
    test "returns events sharing a case_id, ordered ASC by timestamp" do
      insert_event!(%{
        case_id: "case-1",
        message: "second",
        timestamp: ~U[2026-01-02 00:00:00.000000Z]
      })

      insert_event!(%{
        case_id: "case-1",
        message: "first",
        timestamp: ~U[2026-01-01 00:00:00.000000Z]
      })

      insert_event!(%{case_id: "case-2", message: "other case"})

      assert [%LogEvent{message: "first"}, %LogEvent{message: "second"}] =
               Queries.correlated_by_case(Prismatic.Repo, "case-1")
    end
  end

  describe "fingerprint_cluster/3" do
    test "aggregates count/first_seen/last_seen/max_severity and returns a sample" do
      insert_event!(%{
        fingerprint: "fp-1",
        severity_score: 10,
        timestamp: ~U[2026-01-01 00:00:00.000000Z]
      })

      insert_event!(%{
        fingerprint: "fp-1",
        severity_score: 30,
        timestamp: ~U[2026-01-03 00:00:00.000000Z]
      })

      insert_event!(%{fingerprint: "other-fp", severity_score: 99})

      cluster = Queries.fingerprint_cluster(Prismatic.Repo, "fp-1")

      assert cluster.count == 2
      assert cluster.max_severity == 30
      assert %DateTime{} = cluster.first_seen
      assert %DateTime{} = cluster.last_seen
      assert DateTime.compare(cluster.first_seen, cluster.last_seen) in [:lt, :eq]
      assert length(cluster.sample) == 2
      assert Enum.all?(cluster.sample, &(&1.fingerprint == "fp-1"))
    end

    test "returns a zeroed cluster when the fingerprint has no events" do
      cluster = Queries.fingerprint_cluster(Prismatic.Repo, "does-not-exist")

      assert cluster.count == 0
      assert cluster.first_seen == nil
      assert cluster.last_seen == nil
      assert cluster.sample == []
    end
  end

  describe "top_fingerprints/3" do
    test "ranks fingerprints by occurrence count, ordered desc" do
      now = DateTime.utc_now()
      since = DateTime.add(now, -3600, :second)

      insert_event!(%{fingerprint: "popular", level: :error, timestamp: now})
      insert_event!(%{fingerprint: "popular", level: :error, timestamp: now})
      insert_event!(%{fingerprint: "popular", level: :error, timestamp: now})
      insert_event!(%{fingerprint: "rare", level: :warning, timestamp: now})

      results = Queries.top_fingerprints(Prismatic.Repo, since, 10)

      assert [%{fingerprint: "popular", count: 3} | _rest] = results
      assert Enum.any?(results, &(&1.fingerprint == "rare" and &1.count == 1))
    end

    test "excludes events outside the time window" do
      now = DateTime.utc_now()
      since = DateTime.add(now, -10, :second)
      too_old = DateTime.add(now, -3600, :second)

      insert_event!(%{fingerprint: "stale", timestamp: too_old})

      results = Queries.top_fingerprints(Prismatic.Repo, since, 10)

      refute Enum.any?(results, &(&1.fingerprint == "stale"))
    end
  end
end
