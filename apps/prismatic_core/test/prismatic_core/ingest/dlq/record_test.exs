defmodule PrismaticCore.Ingest.Dlq.RecordTest do
  @moduledoc """
  Structural test for the DLQ row schema — TACH mirrored-path file.

  Behavioural coverage of `Record.insert_changeset/2` and
  `Record.abandon_changeset/2` lives in `PrismaticCore.Ingest.DlqTest`
  where the schema is exercised alongside the `Dlq` module that owns
  move/replay/abandon semantics.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Dlq.Record

  test "points at the ingest_outbox_dlq table" do
    assert Record.__schema__(:source) == "ingest_outbox_dlq"
  end

  test "uses BIGSERIAL primary key" do
    assert Record.__schema__(:primary_key) == [:id]
    assert Record.__schema__(:type, :id) == :id
  end

  test "declares every column the migration creates" do
    expected = [
      :id,
      :envelope_id,
      :envelope,
      :kind,
      :domain,
      :correlation_id,
      :schema_version,
      :original_inserted_at,
      :original_retry_count,
      :original_outbox_id,
      :dlq_reason,
      :moved_to_dlq_at,
      :abandoned_at,
      :abandon_reason,
      :abandon_actor,
      :handler_results
    ]

    assert Enum.sort(Record.__schema__(:fields)) == Enum.sort(expected)
  end

  test "envelope and handler_results are JSONB-backed :map types" do
    assert Record.__schema__(:type, :envelope) == :map
    assert Record.__schema__(:type, :handler_results) == :map
  end

  test "timestamps are utc_datetime_usec" do
    for field <- [:original_inserted_at, :moved_to_dlq_at, :abandoned_at] do
      assert Record.__schema__(:type, field) == :utc_datetime_usec
    end
  end
end
