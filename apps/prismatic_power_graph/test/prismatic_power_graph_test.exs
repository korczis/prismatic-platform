defmodule PrismaticPowerGraphTest do
  use ExUnit.Case, async: true
  doctest PrismaticPowerGraph

  alias PrismaticPowerGraph.Entity

  describe "basic entity creation and storage" do
    test "can create and store a Czech company entity" do
      company_data = %{
        ico: "12345678",
        dic: "CZ12345678",
        nazev: "Test ACME s.r.o.",
        pravni_forma: "s.r.o.",
        sidlo: "Praha"
      }

      assert {:ok, {version_id, entity}} =
               PrismaticPowerGraph.create_czech_company("12345678", company_data)

      assert is_binary(version_id)
      assert entity.type == :company
      assert entity.identifiers["ico"] == "12345678"
      assert entity.external["ares"][:nazev] == "Test ACME s.r.o."
    end

    test "can create and store a Czech person entity" do
      person_data = %{
        jmeno: "Jan",
        prijmeni: "Novak",
        datum_narozeni: ~D[1980-01-01],
        adresa: "Praha"
      }

      assert {:ok, {version_id, entity}} =
               PrismaticPowerGraph.create_czech_person("Jan Novak", person_data)

      assert is_binary(version_id)
      assert entity.type == :person
      assert entity.canonical_name == "Jan Novak"
      assert entity.external["czech_official"][:jmeno] == "Jan"
      assert entity.external["czech_official"][:prijmeni] == "Novak"
    end

    test "can retrieve stored entities" do
      company_data = %{ico: "87654321", nazev: "Retrieve Test s.r.o."}

      # Store entity
      {:ok, {_version_id, entity}} =
        PrismaticPowerGraph.create_czech_company("87654321", company_data)

      # Retrieve entity - data may be JSON serialized (string keys) after disk round-trip
      assert {:ok, retrieved_entity} = PrismaticPowerGraph.get_entity(entity.id)
      assert retrieved_entity["id"] == entity.id || retrieved_entity.id == entity.id
    end

    test "can update entities with new versions" do
      company_data = %{ico: "11223344", nazev: "Update Test s.r.o."}

      # Store initial entity
      {:ok, {_version_id, entity}} =
        PrismaticPowerGraph.create_czech_company("11223344", company_data)

      # Update entity
      assert {:ok, {new_version_id, updated_entity}} =
               PrismaticPowerGraph.update_entity(entity.id,
                 metadata: %{"verified" => true, "updated_by" => "test"}
               )

      assert new_version_id != entity.id
      assert updated_entity.metadata["verified"] == true
      assert updated_entity.metadata["updated_by"] == "test"
    end
  end

  describe "statistics and discovery" do
    test "can get system statistics" do
      assert {:ok, stats} = PrismaticPowerGraph.get_statistics()
      assert is_map(stats)
      assert Map.has_key?(stats, :coordinator)
      assert Map.has_key?(stats, :storage)
      assert Map.has_key?(stats, :calculated_at)
    end

    test "can discover entities" do
      assert {:ok, discovery} = PrismaticPowerGraph.discover_entities()
      assert is_map(discovery)
      assert Map.has_key?(discovery, :by_type)
      assert Map.has_key?(discovery, :total_entities)
      assert Map.has_key?(discovery, :discovered_at)
    end
  end
end
