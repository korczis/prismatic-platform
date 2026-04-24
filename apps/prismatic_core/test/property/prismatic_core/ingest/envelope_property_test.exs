defmodule PrismaticCore.Ingest.EnvelopePropertyTest do
  @moduledoc """
  Property-based guarantees for the unified triad ingest envelope.

  Core invariants under test:

    1. **Determinism**: the same (kind, domain, source.system, source.key, schema_version)
       always produces the same envelope ID, regardless of payload, correlation_id,
       graph, index, or occurred_at.

    2. **Discrimination**: changing any of (kind, domain, source.system, source.key,
       schema_version) produces a different ID.

    3. **ID shape**: all generated IDs are non-empty binaries prefixed with "env_".
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Ingest.Envelope

  @kinds [:event, :action, :outcome]

  # --- generators ---

  defp gen_kind, do: StreamData.member_of(@kinds)

  defp gen_domain do
    StreamData.member_of([:dd_entity, :osint_run, :decision_case, :epistemic_run, :agent_action])
  end

  defp gen_system do
    StreamData.member_of([:czech_ares, :ofac, :opencorporates, :linkedin, :twitter])
  end

  defp gen_key do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 64)
  end

  defp gen_source do
    gen all(system <- gen_system(), key <- gen_key()) do
      %{system: system, key: key}
    end
  end

  defp gen_payload do
    StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.string(:printable, max_length: 50),
      max_length: 5
    )
  end

  defp gen_schema_version, do: StreamData.integer(1..10)

  defp gen_attrs do
    gen all(
          kind <- gen_kind(),
          domain <- gen_domain(),
          source <- gen_source(),
          payload <- gen_payload(),
          schema_version <- gen_schema_version()
        ) do
      %{
        kind: kind,
        domain: domain,
        source: source,
        payload: payload,
        schema_version: schema_version
      }
    end
  end

  # --- properties ---

  property "new/1 on valid attrs always succeeds and shapes the ID" do
    check all(attrs <- gen_attrs()) do
      assert {:ok, env} = Envelope.new(attrs)
      assert is_binary(env.id)
      assert byte_size(env.id) > 4
      assert String.starts_with?(env.id, "env_")
    end
  end

  property "ID is deterministic under payload and correlation_id changes" do
    check all(
            attrs <- gen_attrs(),
            payload_b <- gen_payload(),
            corr <- StreamData.string(:alphanumeric, max_length: 32)
          ) do
      {:ok, a} = Envelope.new(attrs)
      {:ok, b} = Envelope.new(Map.merge(attrs, %{payload: payload_b, correlation_id: corr}))

      assert a.id == b.id
    end
  end

  property "ID changes when source.key changes" do
    check all(
            attrs <- gen_attrs(),
            other_key <- gen_key()
          ) do
      if other_key != attrs.source.key do
        {:ok, a} = Envelope.new(attrs)
        {:ok, b} = Envelope.new(put_in(attrs.source.key, other_key))
        assert a.id != b.id
      end
    end
  end

  property "ID changes when schema_version changes" do
    check all(
            attrs <- gen_attrs(),
            other_version <- gen_schema_version()
          ) do
      if other_version != attrs.schema_version do
        {:ok, a} = Envelope.new(attrs)
        {:ok, b} = Envelope.new(Map.put(attrs, :schema_version, other_version))
        assert a.id != b.id
      end
    end
  end

  property "ID changes when kind changes" do
    check all(attrs <- gen_attrs(), other_kind <- gen_kind()) do
      if other_kind != attrs.kind do
        {:ok, a} = Envelope.new(attrs)
        {:ok, b} = Envelope.new(Map.put(attrs, :kind, other_kind))
        assert a.id != b.id
      end
    end
  end

  property "ID changes when domain changes" do
    check all(attrs <- gen_attrs(), other_domain <- gen_domain()) do
      if other_domain != attrs.domain do
        {:ok, a} = Envelope.new(attrs)
        {:ok, b} = Envelope.new(Map.put(attrs, :domain, other_domain))
        assert a.id != b.id
      end
    end
  end
end
