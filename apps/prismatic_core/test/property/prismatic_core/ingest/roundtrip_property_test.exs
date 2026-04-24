defmodule PrismaticCore.Ingest.RoundtripPropertyTest do
  @moduledoc """
  Property-based guarantee: any envelope we serialize into the outbox JSONB
  and hydrate back must equal the original on the load-bearing fields
  (`id`, `kind`, `domain`, `source.system`, `source.key`, `schema_version`,
  `occurred_at` to second-precision).

  This is the invariant the consistency model depends on — if round-trip
  loses information, the Dispatcher would reconstruct different envelopes
  than were enqueued, and idempotency + replay guarantees break.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Ingest.{Envelope, Hydrate, Outbox}

  # Atom allowlist — these are the atoms the property generator references.
  # StreamData picks from this set so `String.to_existing_atom/1` always
  # succeeds during hydration.
  @kinds [:event, :action, :outcome]
  @domains [:dd_entity, :osint_run, :decision_case, :epistemic_run, :agent_action]
  @systems [:czech_ares, :ofac, :opencorporates, :linkedin, :twitter]

  defp gen_attrs do
    gen all(
          kind <- StreamData.member_of(@kinds),
          domain <- StreamData.member_of(@domains),
          system <- StreamData.member_of(@systems),
          key <- StreamData.string(:alphanumeric, min_length: 1, max_length: 32),
          schema_version <- StreamData.integer(1..5),
          include_correlation <- StreamData.boolean(),
          correlation <- StreamData.string(:alphanumeric, max_length: 16)
        ) do
      base = %{
        kind: kind,
        domain: domain,
        source: %{system: system, key: key},
        payload: %{"k" => "v"},
        schema_version: schema_version
      }

      if include_correlation, do: Map.put(base, :correlation_id, correlation), else: base
    end
  end

  property "envelope → outbox JSONB → envelope preserves identity fields" do
    check all(attrs <- gen_attrs(), max_runs: 100) do
      original = Envelope.new!(attrs)
      jsonb = Outbox.to_attrs(original).envelope

      {:ok, hydrated} = Hydrate.from_jsonb(jsonb)

      assert hydrated.id == original.id
      assert hydrated.kind == original.kind
      assert hydrated.domain == original.domain
      assert hydrated.source.system == original.source.system
      assert hydrated.source.key == original.source.key
      assert hydrated.schema_version == original.schema_version
      assert hydrated.correlation_id == original.correlation_id
    end
  end

  property "occurred_at round-trips through ISO-8601 lossless (microsecond)" do
    check all(
            attrs <- gen_attrs(),
            year <- StreamData.integer(2020..2030),
            month <- StreamData.integer(1..12),
            day <- StreamData.integer(1..28),
            hour <- StreamData.integer(0..23),
            minute <- StreamData.integer(0..59),
            second <- StreamData.integer(0..59),
            microsecond <- StreamData.integer(0..999_999),
            max_runs: 50
          ) do
      {:ok, occurred} =
        DateTime.new(
          Date.new!(year, month, day),
          Time.new!(hour, minute, second, microsecond),
          "Etc/UTC"
        )

      original = Envelope.new!(Map.put(attrs, :occurred_at, occurred))
      jsonb = Outbox.to_attrs(original).envelope

      {:ok, hydrated} = Hydrate.from_jsonb(jsonb)
      assert hydrated.occurred_at == occurred
    end
  end

  property "the same envelope always round-trips to the same envelope id" do
    check all(attrs <- gen_attrs(), max_runs: 50) do
      env1 = Envelope.new!(attrs)
      env2 = Envelope.new!(attrs)

      {:ok, hyd1} = Hydrate.from_jsonb(Outbox.to_attrs(env1).envelope)
      {:ok, hyd2} = Hydrate.from_jsonb(Outbox.to_attrs(env2).envelope)

      # Both originals share an id (determinism property, already proven in
      # Phase 1) — both hydrated copies must also share it.
      assert env1.id == env2.id
      assert hyd1.id == hyd2.id
      assert hyd1.id == env1.id
    end
  end
end
