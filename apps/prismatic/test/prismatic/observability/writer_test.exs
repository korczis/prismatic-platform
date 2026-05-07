defmodule Prismatic.Observability.WriterTest do
  @moduledoc """
  Regression tests for `Prismatic.Observability.Writer`.

  Notable incident covered:

    * **2026-05-07 — UUID cast bug.** `Writer.insert_all/2` originally
      called `repo.insert_all("observability_events", rows)` with the
      raw table name string, which bypasses Ecto's field casters.
      Postgrex then rejected UUID strings ("expected a binary of 16
      bytes, got \"bcf4c…\""). Fix: pass the `LogEvent` schema so
      Ecto runs `:binary_id` and `Ecto.Enum` casts.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Observability.LogEvent
  alias Prismatic.Observability.Writer

  setup_all do
    case Process.whereis(Writer) do
      nil -> {:ok, _} = Writer.start_link([])
      _ -> :ok
    end

    # Fresh state for each run
    Writer.flush()
    :ok
  end

  setup do
    # Clean any stale rows from previous failed runs BEFORE the test
    # exercises the Writer — otherwise a fingerprint-match SELECT
    # picks up the orphan instead of the row we just inserted.
    cleanup_test_events("writer-uuid-cast-test")
    cleanup_test_events("writer-enum-cast-test")
    :ok
  end

  test "event_to_row leaves the level atom unchanged so Ecto.Enum can cast it" do
    # Black-box: enqueue an event with an atom level and confirm
    # flush returns no insert errors.
    event = %LogEvent{
      id: Ecto.UUID.generate(),
      timestamp: DateTime.utc_now(),
      level: :warning,
      message: "writer test: enum cast",
      fingerprint: "writer-enum-cast-test",
      metadata: %{},
      tags: [],
      severity_score: 50
    }

    before = Writer.stats()
    :ok = Writer.enqueue(event)
    :ok = Writer.flush()
    later = Writer.stats()

    assert later.errors == before.errors,
           "Writer.errors increased — Enum cast still broken (#{later.errors} > #{before.errors})"

    cleanup_test_events("writer-enum-cast-test")
  end

  test "Writer accepts UUID-string ids and persists them as binary in Postgres" do
    # The exact bug from the field: a UUID string passed through
    # insert_all without schema casting was rejected by Postgrex.
    id = Ecto.UUID.generate()

    event = %LogEvent{
      id: id,
      timestamp: DateTime.utc_now(),
      level: :info,
      message: "writer test: uuid cast",
      fingerprint: "writer-uuid-cast-test",
      metadata: %{},
      tags: [],
      severity_score: 15
    }

    before = Writer.stats()
    :ok = Writer.enqueue(event)
    :ok = Writer.flush()
    later = Writer.stats()

    # No error counted
    assert later.errors == before.errors

    # Round-trip: the event MUST be readable from Postgres
    import Ecto.Query

    persisted =
      Prismatic.Repo.one(
        from e in LogEvent,
          where: e.fingerprint == "writer-uuid-cast-test",
          limit: 1
      )

    assert %LogEvent{} = persisted,
           "Writer.flush succeeded but the row was not persisted (UUID cast may be silently dropping)"

    # `:binary_id` columns load back as 16-byte raw binary, not as
    # a hyphen-separated UUID string. `Ecto.UUID.cast!/1` normalises
    # both sides to string form for comparison.
    assert Ecto.UUID.cast!(persisted.id) == id,
           "Writer dropped/mangled the UUID id (got #{inspect(persisted.id)}, want #{id})"

    assert persisted.level == :info
    assert persisted.message == "writer test: uuid cast"

    cleanup_test_events("writer-uuid-cast-test")
  end

  defp cleanup_test_events(fingerprint) do
    import Ecto.Query
    Prismatic.Repo.delete_all(from e in LogEvent, where: e.fingerprint == ^fingerprint)
    :ok
  end
end
