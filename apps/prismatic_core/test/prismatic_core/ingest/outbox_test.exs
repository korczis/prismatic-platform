defmodule PrismaticCore.Ingest.OutboxTest do
  @moduledoc """
  Unit tests for the outbox changeset factory + Multi composer + standalone
  enqueue.

  These tests do NOT hit a real Postgres — `prismatic_core` has no Repo of its
  own and cannot depend on `prismatic` (circular dep). Real-DB integration
  tests for the outbox live in the `prismatic` app and will be added alongside
  the Phase 2B Dispatcher implementation.
  """

  use ExUnit.Case, async: true

  alias Ecto.Multi
  alias PrismaticCore.Ingest.Envelope
  alias PrismaticCore.Ingest.Outbox
  alias PrismaticCore.Ingest.Outbox.Row

  # Fake Repo. The only contract `Outbox.enqueue/2` relies on is `insert/1`
  # returning `{:ok, struct}` or `{:error, changeset}` — this is enough to
  # exercise the call path without a live database.
  defmodule FakeRepo do
    @moduledoc false
    def insert(changeset) do
      if changeset.valid? do
        # Simulate Postgres setting BIGSERIAL id + DEFAULT NOW() inserted_at.
        struct =
          changeset
          |> Ecto.Changeset.apply_changes()
          |> Map.put(:id, 1)
          |> Map.put(:inserted_at, DateTime.utc_now() |> DateTime.truncate(:microsecond))

        {:ok, struct}
      else
        {:error, changeset}
      end
    end
  end

  defp sample_envelope(overrides \\ %{}) do
    attrs =
      Map.merge(
        %{
          kind: :event,
          domain: :dd_entity,
          source: %{system: :czech_ares, key: "12345678"},
          payload: %{name: "Acme s.r.o."}
        },
        overrides
      )

    Envelope.new!(attrs)
  end

  describe "changeset/1" do
    test "is valid for a minimal envelope" do
      cs = Outbox.changeset(sample_envelope())
      assert cs.valid?
    end

    test "carries the envelope.id verbatim as envelope_id" do
      env = sample_envelope()
      cs = Outbox.changeset(env)
      assert Ecto.Changeset.get_field(cs, :envelope_id) == env.id
    end

    test "stringifies kind and domain atoms for JSONB safety" do
      cs = Outbox.changeset(sample_envelope(%{kind: :outcome, domain: :osint_run}))
      assert Ecto.Changeset.get_field(cs, :kind) == "outcome"
      assert Ecto.Changeset.get_field(cs, :domain) == "osint_run"
    end

    test "passes correlation_id through when present" do
      cs = Outbox.changeset(sample_envelope(%{correlation_id: "corr_xyz"}))
      assert Ecto.Changeset.get_field(cs, :correlation_id) == "corr_xyz"
    end

    test "leaves correlation_id nil when absent on envelope" do
      cs = Outbox.changeset(sample_envelope())
      assert is_nil(Ecto.Changeset.get_field(cs, :correlation_id))
    end

    test "does NOT set inserted_at — Postgres DEFAULT NOW() owns that" do
      cs = Outbox.changeset(sample_envelope())
      refute Ecto.Changeset.get_change(cs, :inserted_at)
    end

    test "defaults schema_version from the envelope" do
      cs = Outbox.changeset(sample_envelope(%{schema_version: 3}))
      assert Ecto.Changeset.get_field(cs, :schema_version) == 3
    end

    test "rejects unknown kind via inclusion validator" do
      # Build the struct manually to bypass Envelope.new's own validation —
      # we want to verify Row.changeset/2 has its own defensive layer.
      cs = Row.changeset(%Row{}, %{envelope_id: "x", envelope: %{}, kind: "bogus", domain: "d", schema_version: 1})
      refute cs.valid?
      assert %{kind: _} = errors_on(cs)
    end

    test "requires schema_version >= 1" do
      cs = Row.changeset(%Row{}, %{envelope_id: "x", envelope: %{}, kind: "event", domain: "d", schema_version: 0})
      refute cs.valid?
      assert %{schema_version: _} = errors_on(cs)
    end
  end

  describe "to_attrs/1 — envelope → JSONB-safe payload" do
    test "encodes source.system as a string, not an atom" do
      env = sample_envelope()
      attrs = Outbox.to_attrs(env)
      assert attrs.envelope["source"]["system"] == "czech_ares"
    end

    test "round-trips occurred_at through ISO-8601" do
      occurred = ~U[2026-04-24 12:00:00.123456Z]
      env = sample_envelope(%{occurred_at: occurred})
      attrs = Outbox.to_attrs(env)
      assert attrs.envelope["occurred_at"] == DateTime.to_iso8601(occurred)
    end

    test "encodes source.fetched_at when present" do
      fetched = ~U[2026-04-24 11:00:00.000000Z]

      env =
        sample_envelope(%{
          source: %{system: :czech_ares, key: "123", fetched_at: fetched}
        })

      attrs = Outbox.to_attrs(env)
      assert attrs.envelope["source"]["fetched_at"] == DateTime.to_iso8601(fetched)
    end

    test "omits source.fetched_at when absent" do
      env = sample_envelope()
      attrs = Outbox.to_attrs(env)
      refute Map.has_key?(attrs.envelope["source"], "fetched_at")
    end

    test "preserves graph and index specs as structured maps" do
      env =
        sample_envelope(%{
          graph: %{
            node: %{table: "DD_COMPANY", id: "ares:12345678", props: %{name: "Acme"}},
            edges: [%{type: "OWNS", to: "ares:99999999"}]
          },
          index: %{index: "dd-entities", document: %{id: "ares:12345678"}}
        })

      attrs = Outbox.to_attrs(env)
      assert attrs.envelope["graph"]["node"]["table"] == "DD_COMPANY"
      assert attrs.envelope["index"]["index"] == "dd-entities"
    end
  end

  describe "enqueue_in_multi/3" do
    test "adds an insert step to the Multi under the given name" do
      env = sample_envelope()
      multi = Multi.new() |> Outbox.enqueue_in_multi(:outbox, env)

      operations = Multi.to_list(multi)
      assert length(operations) == 1
      assert {:outbox, {:insert, cs, _opts}} = hd(operations)
      assert cs.valid?
      assert Ecto.Changeset.get_field(cs, :envelope_id) == env.id
    end

    test "preserves prior steps in the Multi" do
      env = sample_envelope()
      prior_changeset = Row.changeset(%Row{}, %{envelope_id: "other", envelope: %{}, kind: "event", domain: "d", schema_version: 1})

      multi =
        Multi.new()
        |> Multi.insert(:other, prior_changeset)
        |> Outbox.enqueue_in_multi(:outbox, env)

      assert Multi.to_list(multi) |> Enum.map(&elem(&1, 0)) == [:other, :outbox]
    end
  end

  describe "enqueue/2" do
    test "delegates to the given repo's insert/1 and returns {:ok, row}" do
      env = sample_envelope()
      assert {:ok, row} = Outbox.enqueue(env, repo: FakeRepo)
      assert row.envelope_id == env.id
      assert row.id == 1
      assert %DateTime{} = row.inserted_at
    end

    test "raises KeyError when :repo opt is missing" do
      env = sample_envelope()

      assert_raise KeyError, fn ->
        Outbox.enqueue(env, [])
      end
    end
  end

  # --- helpers ---

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
