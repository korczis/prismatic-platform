defmodule PrismaticDd.EntityTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Entity

  describe "new/3" do
    test "creates entity with type and name" do
      entity = Entity.new(:person, "John Doe")

      assert entity.type == :person
      assert entity.name == "John Doe"
      assert String.starts_with?(entity.id, "person-john-doe-")
      assert entity.identifiers == %{}
      assert entity.attributes == %{}
      assert entity.documents == []
      assert entity.analysis == %{}
      assert entity.created_at != nil
      assert entity.updated_at != nil
    end

    test "creates entity with optional attributes" do
      attrs = %{
        identifiers: %{"ico" => "12345678"},
        attributes: %{address: "123 Main St"},
        metadata: %{source: "manual"}
      }

      entity = Entity.new(:company, "Acme Corp", attrs)

      assert entity.identifiers == %{"ico" => "12345678"}
      assert entity.attributes == %{address: "123 Main St"}
      assert entity.metadata == %{source: "manual"}
    end
  end

  describe "person/2" do
    test "creates person entity" do
      person = Entity.person("Jane Smith")

      assert person.type == :person
      assert person.name == "Jane Smith"
    end
  end

  describe "company/2" do
    test "creates company entity" do
      company = Entity.company("Tech Inc")

      assert company.type == :company
      assert company.name == "Tech Inc"
    end
  end

  describe "add_identifier/3" do
    test "adds identifier to entity" do
      entity =
        Entity.person("John")
        |> Entity.add_identifier("email", "john@example.com")

      assert entity.identifiers["email"] == "john@example.com"
    end

    test "overwrites existing identifier" do
      entity =
        Entity.person("John")
        |> Entity.add_identifier("email", "old@example.com")
        |> Entity.add_identifier("email", "new@example.com")

      assert entity.identifiers["email"] == "new@example.com"
    end
  end

  describe "put_attributes/2" do
    test "adds attributes to entity" do
      entity =
        Entity.person("John")
        |> Entity.put_attributes(%{age: 30, city: "Prague"})

      assert entity.attributes.age == 30
      assert entity.attributes.city == "Prague"
    end

    test "merges with existing attributes" do
      entity =
        Entity.person("John")
        |> Entity.put_attributes(%{age: 30})
        |> Entity.put_attributes(%{city: "Prague"})

      assert entity.attributes.age == 30
      assert entity.attributes.city == "Prague"
    end
  end

  describe "add_document/4" do
    test "adds document to entity" do
      entity =
        Entity.person("John")
        |> Entity.add_document("CV", "pdf", "base64content...")

      assert length(entity.documents) == 1
      [doc] = entity.documents
      assert doc.name == "CV"
      assert doc.type == "pdf"
      assert doc.content == "base64content..."
      assert String.starts_with?(doc.id, "doc_")
    end

    test "prepends new documents" do
      entity =
        Entity.person("John")
        |> Entity.add_document("First", "txt", "first")
        |> Entity.add_document("Second", "txt", "second")

      assert length(entity.documents) == 2
      [latest | _] = entity.documents
      assert latest.name == "Second"
    end
  end

  describe "put_analysis/3" do
    test "adds analysis results" do
      entity =
        Entity.person("John")
        |> Entity.put_analysis("risk", %{score: 0.3, factors: ["clean_record"]})

      assert entity.analysis["risk"].results.score == 0.3
      assert entity.analysis["risk"].analyzed_at != nil
    end
  end

  describe "serialization" do
    test "to_map/1 serializes entity" do
      entity = Entity.person("John Doe")
      map = Entity.to_map(entity)

      assert map.id == entity.id
      assert map.type == "person"
      assert map.name == "John Doe"
      assert is_binary(map.created_at)
    end

    test "from_map/1 deserializes entity" do
      original = Entity.person("Jane Smith")
      map = Entity.to_map(original)
      restored = Entity.from_map(map)

      assert restored.id == original.id
      assert restored.type == original.type
      assert restored.name == original.name
    end

    test "round-trip preserves data" do
      entity =
        Entity.company("Test Corp")
        |> Entity.add_identifier("ico", "99999999")
        |> Entity.put_attributes(%{employees: 100})

      restored = entity |> Entity.to_map() |> Entity.from_map()

      assert restored.identifiers["ico"] == "99999999"
      # Note: attributes keep their original key types through round-trip
      assert restored.attributes[:employees] == 100 || restored.attributes["employees"] == 100
    end
  end
end
