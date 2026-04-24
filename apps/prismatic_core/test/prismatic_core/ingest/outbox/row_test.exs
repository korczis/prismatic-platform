defmodule PrismaticCore.Ingest.Outbox.RowTest do
  @moduledoc """
  Structural test for the outbox row schema — TACH mirrored-path test file.

  Behavioural coverage of `Row.changeset/2` (validity, required fields, inclusion,
  uniqueness, schema_version floor) lives in `PrismaticCore.Ingest.OutboxTest`,
  where the row schema is exercised alongside the `Outbox` module that owns the
  envelope-to-changeset mapping. This file pins the schema shape so breaking
  changes to column names / types surface immediately.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Outbox.Row

  test "points at the ingest_outbox table" do
    assert Row.__schema__(:source) == "ingest_outbox"
  end

  test "uses BIGSERIAL primary key (:id with :id type)" do
    assert Row.__schema__(:primary_key) == [:id]
    assert Row.__schema__(:type, :id) == :id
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
      :inserted_at,
      :dispatched_at,
      :retry_count,
      :last_error,
      :last_attempt_at,
      :handler_results
    ]

    assert Enum.sort(Row.__schema__(:fields)) == Enum.sort(expected)
  end

  test "envelope and handler_results are stored as maps (JSONB)" do
    assert Row.__schema__(:type, :envelope) == :map
    assert Row.__schema__(:type, :handler_results) == :map
  end

  test "timestamps are utc_datetime_usec" do
    for field <- [:inserted_at, :dispatched_at, :last_attempt_at] do
      assert Row.__schema__(:type, field) == :utc_datetime_usec
    end
  end
end
