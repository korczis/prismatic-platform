defmodule PrismaticCore.Ingest.EnvelopeTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.Ingest.Envelope

  describe "new/1" do
    test "builds a valid envelope with required keys" do
      assert {:ok, env} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "12345678"},
                 payload: %{name: "Acme s.r.o."}
               })

      assert env.kind == :event
      assert env.domain == :dd_entity
      assert env.source == %{system: :czech_ares, key: "12345678"}
      assert env.payload == %{name: "Acme s.r.o."}
      assert env.schema_version == 1
      assert is_binary(env.id)
      assert String.starts_with?(env.id, "env_")
      assert %DateTime{} = env.inserted_at
      assert %DateTime{} = env.occurred_at
    end

    test "id is deterministic for identical (kind, domain, source, schema_version)" do
      attrs = %{
        kind: :event,
        domain: :dd_entity,
        source: %{system: :czech_ares, key: "12345678"},
        payload: %{name: "Acme"}
      }

      {:ok, env_a} = Envelope.new(attrs)
      {:ok, env_b} = Envelope.new(%{attrs | payload: %{name: "different payload"}})

      assert env_a.id == env_b.id
    end

    test "id differs when source.key differs" do
      base = %{
        kind: :event,
        domain: :dd_entity,
        source: %{system: :czech_ares, key: "111"},
        payload: %{}
      }

      {:ok, a} = Envelope.new(base)
      {:ok, b} = Envelope.new(%{base | source: %{system: :czech_ares, key: "222"}})

      refute a.id == b.id
    end

    test "id differs across schema_version bumps" do
      base = %{
        kind: :event,
        domain: :dd_entity,
        source: %{system: :czech_ares, key: "111"},
        payload: %{}
      }

      {:ok, a} = Envelope.new(base)
      {:ok, b} = Envelope.new(Map.put(base, :schema_version, 2))

      refute a.id == b.id
    end

    test "accepts optional correlation_id, graph, and index" do
      {:ok, env} =
        Envelope.new(%{
          kind: :event,
          domain: :dd_entity,
          source: %{system: :czech_ares, key: "12345678"},
          payload: %{},
          correlation_id: "corr_abc",
          graph: %{node: %{table: "DD_COMPANY", id: "ares:12345678"}},
          index: %{index: "dd-entities", document: %{id: "ares:12345678"}}
        })

      assert env.correlation_id == "corr_abc"
      assert Envelope.has_graph?(env)
      assert Envelope.has_index?(env)
    end

    test "returns :invalid when kind is outside the allowed set" do
      assert {:error, {:invalid, :kind}} =
               Envelope.new(%{
                 kind: :bogus,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "12345678"},
                 payload: %{}
               })
    end

    test "returns :invalid when domain is not an atom" do
      assert {:error, {:invalid, :domain}} =
               Envelope.new(%{
                 kind: :event,
                 domain: "dd_entity",
                 source: %{system: :czech_ares, key: "12345678"},
                 payload: %{}
               })
    end

    test "returns :invalid when source.key is empty" do
      assert {:error, {:invalid, :source}} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: ""},
                 payload: %{}
               })
    end

    test "returns :invalid when payload is not a map" do
      assert {:error, {:invalid, :payload}} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "123"},
                 payload: "not a map"
               })
    end

    test "returns :invalid when required keys are missing" do
      assert {:error, {:invalid, {:missing_key, :payload}}} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "123"}
               })
    end

    test "returns :invalid when graph lacks node.table or node.id" do
      assert {:error, {:invalid, :graph}} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "123"},
                 payload: %{},
                 graph: %{node: %{}}
               })
    end

    test "returns :invalid when index lacks a document" do
      assert {:error, {:invalid, :index}} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "123"},
                 payload: %{},
                 index: %{index: "dd-entities"}
               })
    end

    test "returns :invalid when schema_version is < 1" do
      assert {:error, {:invalid, :schema_version}} =
               Envelope.new(%{
                 kind: :event,
                 domain: :dd_entity,
                 source: %{system: :czech_ares, key: "123"},
                 payload: %{},
                 schema_version: 0
               })
    end
  end

  describe "new!/1" do
    test "returns envelope on valid input" do
      env =
        Envelope.new!(%{
          kind: :event,
          domain: :dd_entity,
          source: %{system: :czech_ares, key: "123"},
          payload: %{}
        })

      assert %Envelope{} = env
    end

    test "raises on invalid input" do
      assert_raise ArgumentError, fn ->
        Envelope.new!(%{kind: :bogus, domain: :x, source: %{system: :y, key: "z"}, payload: %{}})
      end
    end
  end

  describe "has_graph?/1 + has_index?/1" do
    test "false when nil, true when populated" do
      {:ok, bare} =
        Envelope.new(%{
          kind: :event,
          domain: :d,
          source: %{system: :s, key: "k"},
          payload: %{}
        })

      refute Envelope.has_graph?(bare)
      refute Envelope.has_index?(bare)

      {:ok, full} =
        Envelope.new(%{
          kind: :event,
          domain: :d,
          source: %{system: :s, key: "k"},
          payload: %{},
          graph: %{node: %{table: "T", id: "i"}},
          index: %{index: "ix", document: %{id: "i"}}
        })

      assert Envelope.has_graph?(full)
      assert Envelope.has_index?(full)
    end
  end
end
