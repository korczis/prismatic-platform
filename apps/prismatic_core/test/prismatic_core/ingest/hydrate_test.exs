defmodule PrismaticCore.Ingest.HydrateTest do
  @moduledoc """
  Unit tests for `PrismaticCore.Ingest.Hydrate` — the JSONB → Envelope
  round-trip at the read boundary.
  """

  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Envelope
  alias PrismaticCore.Ingest.Hydrate
  alias PrismaticCore.Ingest.Outbox

  # Atoms referenced by hydration tests get loaded transitively via
  # `Envelope.new!` below — no explicit pre-load needed.

  defp round_trippable_envelope(overrides \\ %{}) do
    Envelope.new!(
      Map.merge(
        %{
          kind: :event,
          domain: :dd_entity,
          source: %{system: :czech_ares, key: "12345678"},
          payload: %{"name" => "Acme"},
          schema_version: 1
        },
        overrides
      )
    )
  end

  describe "from_jsonb/1 — happy path" do
    test "hydrates a minimal envelope" do
      original = round_trippable_envelope()
      jsonb = Outbox.to_attrs(original).envelope

      assert {:ok, %Envelope{} = hydrated} = Hydrate.from_jsonb(jsonb)
      assert hydrated.id == original.id
      assert hydrated.kind == :event
      assert hydrated.domain == :dd_entity
      assert hydrated.source.system == :czech_ares
      assert hydrated.source.key == "12345678"
    end

    test "round-trips occurred_at through ISO-8601 preserving microseconds" do
      occurred = ~U[2026-04-24 12:00:00.123456Z]
      original = round_trippable_envelope(%{occurred_at: occurred})
      jsonb = Outbox.to_attrs(original).envelope

      assert {:ok, hydrated} = Hydrate.from_jsonb(jsonb)
      assert hydrated.occurred_at == occurred
    end

    test "round-trips source.fetched_at when present" do
      fetched = ~U[2026-04-24 11:00:00.000000Z]

      original =
        round_trippable_envelope(%{
          source: %{system: :czech_ares, key: "123", fetched_at: fetched}
        })

      jsonb = Outbox.to_attrs(original).envelope

      assert {:ok, hydrated} = Hydrate.from_jsonb(jsonb)
      assert hydrated.source.fetched_at == fetched
    end

    test "omits source.fetched_at when it was never set" do
      original = round_trippable_envelope()
      jsonb = Outbox.to_attrs(original).envelope

      assert {:ok, hydrated} = Hydrate.from_jsonb(jsonb)
      refute Map.has_key?(hydrated.source, :fetched_at)
    end

    test "preserves graph and index structure" do
      original =
        round_trippable_envelope(%{
          graph: %{
            node: %{table: "DD_COMPANY", id: "ares:12345678"},
            edges: [%{type: "OWNS", to: "ares:99999999"}]
          },
          index: %{index: "dd-entities", document: %{id: "ares:12345678"}}
        })

      jsonb = Outbox.to_attrs(original).envelope

      assert {:ok, hydrated} = Hydrate.from_jsonb(jsonb)
      # After round-trip graph/index keys are strings (JSONB convention).
      assert hydrated.graph["node"]["table"] == "DD_COMPANY"
      assert hydrated.index["index"] == "dd-entities"
    end
  end

  describe "from_jsonb/1 — error paths" do
    test "returns :unknown_atom for a kind that doesn't exist" do
      jsonb = %{
        "id" => "env_x",
        "kind" => "ffffff_definitely_never_an_atom_ffffff",
        "domain" => "dd_entity",
        "source" => %{"system" => "czech_ares", "key" => "k"},
        "occurred_at" => "2026-04-24T12:00:00.000000Z",
        "payload" => %{},
        "graph" => nil,
        "index" => nil,
        "schema_version" => 1
      }

      assert {:error, {:unknown_atom, :kind, _}} = Hydrate.from_jsonb(jsonb)
    end

    test "returns :unknown_atom for a domain that doesn't exist" do
      jsonb = %{
        "id" => "env_x",
        "kind" => "event",
        "domain" => "ffffff_definitely_never_a_domain_ffffff",
        "source" => %{"system" => "czech_ares", "key" => "k"},
        "occurred_at" => "2026-04-24T12:00:00.000000Z",
        "payload" => %{},
        "graph" => nil,
        "index" => nil,
        "schema_version" => 1
      }

      assert {:error, {:unknown_atom, :domain, _}} = Hydrate.from_jsonb(jsonb)
    end

    test "returns :unknown_atom for an unfamiliar source.system" do
      jsonb = %{
        "id" => "env_x",
        "kind" => "event",
        "domain" => "dd_entity",
        "source" => %{"system" => "ffffff_definitely_never_a_system_ffffff", "key" => "k"},
        "occurred_at" => "2026-04-24T12:00:00.000000Z",
        "payload" => %{},
        "graph" => nil,
        "index" => nil,
        "schema_version" => 1
      }

      assert {:error, {:unknown_atom, :source_system, _}} = Hydrate.from_jsonb(jsonb)
    end

    test "returns :invalid_datetime for a malformed occurred_at" do
      jsonb = %{
        "id" => "env_x",
        "kind" => "event",
        "domain" => "dd_entity",
        "source" => %{"system" => "czech_ares", "key" => "k"},
        "occurred_at" => "not-a-datetime",
        "payload" => %{},
        "graph" => nil,
        "index" => nil,
        "schema_version" => 1
      }

      assert {:error, {:invalid_datetime, :occurred_at, "not-a-datetime"}} =
               Hydrate.from_jsonb(jsonb)
    end

    test "returns :invalid_shape for a non-map input" do
      assert {:error, {:invalid_shape, :envelope}} = Hydrate.from_jsonb("not a map")
    end

    test "returns :invalid_shape when source is missing system or key" do
      jsonb = %{
        "id" => "env_x",
        "kind" => "event",
        "domain" => "dd_entity",
        "source" => %{"system" => "czech_ares"},
        "occurred_at" => "2026-04-24T12:00:00.000000Z",
        "payload" => %{},
        "graph" => nil,
        "index" => nil,
        "schema_version" => 1
      }

      assert {:error, {:invalid_shape, :source}} = Hydrate.from_jsonb(jsonb)
    end
  end
end
