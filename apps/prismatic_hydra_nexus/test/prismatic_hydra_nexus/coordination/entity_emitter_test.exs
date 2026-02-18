defmodule PrismaticHydraNexus.Coordination.EntityEmitterTest do
  use ExUnit.Case

  alias PrismaticHydraNexus.Coordination.EntityEmitter
  alias PrismaticNexus.Entity.Store

  setup do
    Store.clear()
    :ok
  end

  describe "emit/3" do
    test "emits entity from czech adapter data" do
      raw_data = %{name: "Navigara AI s.r.o.", ico: "21893641"}

      assert {:ok, entities} = EntityEmitter.emit("czech_ares", :czech, raw_data)
      assert is_list(entities)
      assert length(entities) > 0

      entity = hd(entities)
      assert entity.type == :company
      assert entity.canonical_name == "Navigara AI s.r.o."
    end

    test "emits entity from global adapter data with domain" do
      raw_data = %{domain: "example.com", ip: "1.2.3.4"}

      assert {:ok, entities} = EntityEmitter.emit("shodan", :global, raw_data)
      assert length(entities) > 0
      assert hd(entities).type == :domain
    end

    test "emits entity from global adapter data with IP" do
      raw_data = %{ip: "192.168.1.1"}

      assert {:ok, entities} = EntityEmitter.emit("shodan", :global, raw_data)
      assert length(entities) > 0
      assert hd(entities).type == :ip_address
    end

    test "emits entity from global adapter data with email" do
      raw_data = %{email: "test@example.com"}

      assert {:ok, entities} = EntityEmitter.emit("hunter", :global, raw_data)
      assert length(entities) > 0
      assert hd(entities).type == :email
    end

    test "emits entity from sanctions adapter data" do
      raw_data = %{name: "Test Person", country: "RU"}

      assert {:ok, entities} = EntityEmitter.emit("ofac", :sanctions, raw_data)
      assert length(entities) > 0
      assert hd(entities).type == :person
    end

    test "emits entity from EU adapter data" do
      raw_data = %{name: "EU Company", registration_id: "EU123"}

      assert {:ok, entities} = EntityEmitter.emit("ebr", :eu, raw_data)
      assert length(entities) > 0
      assert hd(entities).type == :company
    end

    test "emits entity from UK adapter data" do
      raw_data = %{name: "UK Company Ltd", company_number: "12345678"}

      assert {:ok, entities} = EntityEmitter.emit("companies_house", :uk, raw_data)
      assert length(entities) > 0
      assert hd(entities).type == :company
    end

    test "emits entity from US adapter data" do
      raw_data = %{name: "US Corporation", cik: "0001234567"}

      assert {:ok, entities} = EntityEmitter.emit("sec_edgar", :us, raw_data)
      assert length(entities) > 0
    end

    test "creates evidence chain with correct category" do
      raw_data = %{name: "Test Corp", ico: "12345678"}

      {:ok, entities} = EntityEmitter.emit("czech_ares", :czech, raw_data)
      entity = hd(entities)

      assert length(entity.evidence_chain) == 1
      evidence = hd(entity.evidence_chain)
      assert evidence.source_adapter == "czech_ares"
      assert evidence.source_category == :czech
    end

    test "assigns confidence based on category" do
      raw_data = %{name: "Test Corp", ico: "12345678"}

      {:ok, entities} = EntityEmitter.emit("ares", :czech, raw_data)
      evidence = hd(hd(entities).evidence_chain)
      assert evidence.confidence == 0.95

      {:ok, global_entities} = EntityEmitter.emit("shodan", :global, %{domain: "test.com"})
      global_evidence = hd(hd(global_entities).evidence_chain)
      assert global_evidence.confidence == 0.75

      {:ok, sanction_entities} = EntityEmitter.emit("ofac", :sanctions, %{name: "Test"})
      sanction_evidence = hd(hd(sanction_entities).evidence_chain)
      assert sanction_evidence.confidence == 0.98
    end

    test "stores emitted entity in nexus store" do
      raw_data = %{name: "Stored Corp", ico: "99999999"}
      {:ok, entities} = EntityEmitter.emit("ares", :czech, raw_data)

      entity = hd(entities)
      assert {:ok, stored} = Store.get(entity.id)
      assert stored.canonical_name == "Stored Corp"
    end

    test "merges evidence when entity already exists" do
      raw_data = %{name: "Merge Corp", ico: "88888888"}

      {:ok, [first]} = EntityEmitter.emit("ares", :czech, raw_data)
      {:ok, [_second]} = EntityEmitter.emit("justice", :czech, raw_data)

      {:ok, stored} = Store.get(first.id)
      # Should have evidence from both sources
      assert length(stored.evidence_chain) == 2
      assert stored.source_count == 2
    end

    test "handles data with no known name field gracefully" do
      raw_data = %{unknown_field: "some value"}

      {:ok, entities} = EntityEmitter.emit("test", :global, raw_data)
      # Should create entity with "Unknown Entity" as name or handle gracefully
      assert is_list(entities)
    end
  end

  describe "emit_entity/6" do
    test "creates and stores a single entity" do
      assert {:ok, entity} =
               EntityEmitter.emit_entity(
                 :company,
                 "Direct Corp",
                 %{ico: "77777777"},
                 "test_adapter",
                 :czech,
                 %{raw: true}
               )

      assert entity.type == :company
      assert entity.canonical_name == "Direct Corp"
      assert length(entity.evidence_chain) == 1
    end

    test "returns error for invalid entity type" do
      assert {:error, {:invalid_entity_type, :invalid}} =
               EntityEmitter.emit_entity(
                 :invalid,
                 "Bad Entity",
                 %{id: "1"},
                 "test",
                 :global,
                 %{}
               )
    end

    test "returns error for empty name" do
      assert {:error, :empty_canonical_name} =
               EntityEmitter.emit_entity(
                 :company,
                 "",
                 %{id: "1"},
                 "test",
                 :global,
                 %{}
               )
    end
  end
end
