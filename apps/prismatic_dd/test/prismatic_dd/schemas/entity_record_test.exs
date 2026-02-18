defmodule PrismaticDd.Schemas.EntityRecordTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Entity
  alias PrismaticDd.Schemas.EntityRecord

  @valid_attrs %{
    id: "person-john-doe-123",
    type: "person",
    name: "John Doe",
    identifiers: %{"ico" => "12345678"},
    attributes: %{"nationality" => "CZ"},
    documents: [%{"id" => "doc_1", "name" => "passport.pdf", "type" => "pdf"}],
    analysis: %{"risk" => %{"score" => 0.7}},
    metadata: %{"source" => "manual"},
    group: "forbes"
  }

  # ---------------------------------------------------------------------------
  # changeset/2 - valid data
  # ---------------------------------------------------------------------------

  describe "changeset/2 with valid data" do
    test "valid changeset with all fields" do
      changeset = EntityRecord.changeset(%EntityRecord{}, @valid_attrs)
      assert changeset.valid?
    end

    test "valid changeset with only required fields" do
      attrs = %{id: "company-acme-456", type: "company", name: "Acme Corp"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end

    test "valid with all allowed type values" do
      for type <- ~w(person company domain asset document) do
        attrs = %{@valid_attrs | type: type}
        changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
        assert changeset.valid?, "Expected valid for type: #{type}"
      end
    end

    test "allows updating existing record" do
      existing = %EntityRecord{
        id: "person-existing-789",
        type: "person",
        name: "Original Name"
      }

      changeset = EntityRecord.changeset(existing, %{name: "Updated Name", group: "parliament"})
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :name) == "Updated Name"
      assert Ecto.Changeset.get_change(changeset, :group) == "parliament"
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - required fields validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 required fields" do
    test "invalid without id" do
      attrs = Map.delete(@valid_attrs, :id)
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).id
    end

    test "invalid without type" do
      attrs = Map.delete(@valid_attrs, :type)
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).type
    end

    test "invalid without name" do
      attrs = Map.delete(@valid_attrs, :name)
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).name
    end

    test "invalid with empty map" do
      changeset = EntityRecord.changeset(%EntityRecord{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert "can't be blank" in errors.id
      assert "can't be blank" in errors.type
      assert "can't be blank" in errors.name
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - type validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 type validation" do
    test "invalid with unrecognized type" do
      attrs = %{@valid_attrs | type: "organization"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end

    test "invalid with empty string type" do
      attrs = %{@valid_attrs | type: ""}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
    end

    test "invalid with numeric type" do
      attrs = %{@valid_attrs | type: "123"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
      assert "is invalid" in errors_on(changeset).type
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - name length validation
  # ---------------------------------------------------------------------------

  describe "changeset/2 name length validation" do
    test "invalid with empty name" do
      attrs = %{@valid_attrs | name: ""}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with name at maximum length (500)" do
      attrs = %{@valid_attrs | name: String.duplicate("a", 500)}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end

    test "invalid with name exceeding max length" do
      attrs = %{@valid_attrs | name: String.duplicate("a", 501)}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      refute changeset.valid?
    end

    test "valid with single character name" do
      attrs = %{@valid_attrs | name: "A"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
    end
  end

  # ---------------------------------------------------------------------------
  # changeset/2 - default values
  # ---------------------------------------------------------------------------

  describe "changeset/2 defaults" do
    test "defaults identifiers to empty map" do
      attrs = %{id: "person-min-1", type: "person", name: "Minimal"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :identifiers) == %{}
    end

    test "defaults attributes to empty map" do
      attrs = %{id: "person-min-2", type: "person", name: "Minimal"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{}
    end

    test "defaults documents to empty list" do
      attrs = %{id: "person-min-3", type: "person", name: "Minimal"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :documents) == []
    end

    test "defaults analysis to empty map" do
      attrs = %{id: "person-min-4", type: "person", name: "Minimal"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :analysis) == %{}
    end

    test "defaults metadata to empty map" do
      attrs = %{id: "person-min-5", type: "person", name: "Minimal"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end

    test "defaults group to nil" do
      attrs = %{id: "person-min-6", type: "person", name: "Minimal"}
      changeset = EntityRecord.changeset(%EntityRecord{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :group) == nil
    end
  end

  # ---------------------------------------------------------------------------
  # from_entity/2
  # ---------------------------------------------------------------------------

  describe "from_entity/2" do
    test "converts Entity struct to valid changeset" do
      entity = Entity.new(:person, "Jane Smith")
      changeset = EntityRecord.from_entity(entity)

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :id) == entity.id
      assert Ecto.Changeset.get_field(changeset, :type) == "person"
      assert Ecto.Changeset.get_field(changeset, :name) == "Jane Smith"
    end

    test "converts entity type atom to string" do
      for type <- [:person, :company, :domain, :asset, :document] do
        entity = Entity.new(type, "Test Entity #{type}")
        changeset = EntityRecord.from_entity(entity)
        assert changeset.valid?
        assert Ecto.Changeset.get_field(changeset, :type) == to_string(type)
      end
    end

    test "preserves identifiers" do
      entity =
        Entity.new(:company, "Acme Corp", %{
          identifiers: %{"ico" => "12345678", "dic" => "CZ12345678"}
        })

      changeset = EntityRecord.from_entity(entity)
      assert Ecto.Changeset.get_field(changeset, :identifiers) == %{
               "ico" => "12345678",
               "dic" => "CZ12345678"
             }
    end

    test "preserves attributes" do
      entity = Entity.new(:person, "John Doe", %{attributes: %{"role" => "CEO", "age" => 45}})
      changeset = EntityRecord.from_entity(entity)
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{"role" => "CEO", "age" => 45}
    end

    test "preserves metadata" do
      entity = Entity.new(:person, "John Doe", %{metadata: %{"source" => "ares"}})
      changeset = EntityRecord.from_entity(entity)
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{"source" => "ares"}
    end

    test "sets group when provided" do
      entity = Entity.new(:person, "John Doe")
      changeset = EntityRecord.from_entity(entity, "forbes")
      assert Ecto.Changeset.get_field(changeset, :group) == "forbes"
    end

    test "defaults group to nil when not provided" do
      entity = Entity.new(:person, "John Doe")
      changeset = EntityRecord.from_entity(entity)
      assert Ecto.Changeset.get_field(changeset, :group) == nil
    end

    test "handles nil optional fields on entity" do
      entity = %Entity{
        id: "test-nil-fields-1",
        type: :person,
        name: "Nil Fields Test",
        identifiers: nil,
        attributes: nil,
        documents: nil,
        analysis: nil,
        metadata: nil,
        created_at: nil,
        updated_at: nil
      }

      changeset = EntityRecord.from_entity(entity)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :identifiers) == %{}
      assert Ecto.Changeset.get_field(changeset, :attributes) == %{}
      assert Ecto.Changeset.get_field(changeset, :documents) == []
      assert Ecto.Changeset.get_field(changeset, :analysis) == %{}
      assert Ecto.Changeset.get_field(changeset, :metadata) == %{}
    end

    test "converts person entity created via Entity.person/2" do
      entity = Entity.person("Jan Novak", %{identifiers: %{"ico" => "99999999"}})
      changeset = EntityRecord.from_entity(entity, "parliament")

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :type) == "person"
      assert Ecto.Changeset.get_field(changeset, :name) == "Jan Novak"
      assert Ecto.Changeset.get_field(changeset, :group) == "parliament"
    end

    test "converts company entity created via Entity.company/2" do
      entity = Entity.company("Prismatic s.r.o.")
      changeset = EntityRecord.from_entity(entity, "top_firms")

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :type) == "company"
      assert Ecto.Changeset.get_field(changeset, :name) == "Prismatic s.r.o."
    end
  end

  # ---------------------------------------------------------------------------
  # to_entity/1
  # ---------------------------------------------------------------------------

  describe "to_entity/1" do
    test "converts record back to Entity struct" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      record = %EntityRecord{
        id: "person-jane-smith-100",
        type: "person",
        name: "Jane Smith",
        identifiers: %{"ico" => "12345678"},
        attributes: %{"nationality" => "CZ"},
        documents: [%{"id" => "doc_1", "name" => "report.pdf"}],
        analysis: %{"risk" => %{"score" => 0.8}},
        metadata: %{"source" => "bulk"},
        group: "forbes",
        inserted_at: now,
        updated_at: now
      }

      entity = EntityRecord.to_entity(record)

      assert %Entity{} = entity
      assert entity.id == "person-jane-smith-100"
      assert entity.type == :person
      assert entity.name == "Jane Smith"
      assert entity.identifiers == %{"ico" => "12345678"}
      assert entity.attributes == %{"nationality" => "CZ"}
      assert entity.documents == [%{"id" => "doc_1", "name" => "report.pdf"}]
      assert entity.analysis == %{"risk" => %{"score" => 0.8}}
      assert entity.metadata == %{"source" => "bulk"}
      assert entity.created_at == now
      assert entity.updated_at == now
    end

    test "converts type string to atom for all valid types" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      for type_str <- ~w(person company domain asset document) do
        record = %EntityRecord{
          id: "#{type_str}-test-1",
          type: type_str,
          name: "Test #{type_str}",
          inserted_at: now,
          updated_at: now
        }

        entity = EntityRecord.to_entity(record)
        assert entity.type == String.to_existing_atom(type_str)
      end
    end

    test "maps inserted_at to created_at" do
      inserted = ~U[2026-01-15 10:30:00Z]
      updated = ~U[2026-01-16 14:00:00Z]

      record = %EntityRecord{
        id: "person-timestamp-1",
        type: "person",
        name: "Timestamp Test",
        inserted_at: inserted,
        updated_at: updated
      }

      entity = EntityRecord.to_entity(record)
      assert entity.created_at == inserted
      assert entity.updated_at == updated
    end

    test "handles nil optional fields on record" do
      record = %EntityRecord{
        id: "person-nil-1",
        type: "person",
        name: "Nil Record",
        identifiers: nil,
        attributes: nil,
        documents: nil,
        analysis: nil,
        metadata: nil,
        inserted_at: nil,
        updated_at: nil
      }

      entity = EntityRecord.to_entity(record)
      assert entity.identifiers == %{}
      assert entity.attributes == %{}
      assert entity.documents == []
      assert entity.analysis == %{}
      assert entity.metadata == %{}
      assert entity.created_at == nil
      assert entity.updated_at == nil
    end

    test "handles record with default empty values" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      record = %EntityRecord{
        id: "company-defaults-1",
        type: "company",
        name: "Default Corp",
        identifiers: %{},
        attributes: %{},
        documents: [],
        analysis: %{},
        metadata: %{},
        inserted_at: now,
        updated_at: now
      }

      entity = EntityRecord.to_entity(record)
      assert entity.identifiers == %{}
      assert entity.attributes == %{}
      assert entity.documents == []
      assert entity.analysis == %{}
      assert entity.metadata == %{}
    end
  end

  # ---------------------------------------------------------------------------
  # Round-trip: Entity -> EntityRecord -> Entity
  # ---------------------------------------------------------------------------

  describe "round-trip conversion" do
    test "Entity -> from_entity -> to_entity preserves core data" do
      original = Entity.new(:company, "Round Trip Corp", %{
        identifiers: %{"ico" => "87654321"},
        attributes: %{"sector" => "technology"},
        metadata: %{"source" => "ares"}
      })

      changeset = EntityRecord.from_entity(original, "top_firms")
      assert changeset.valid?

      # Simulate what would happen after Repo.insert - apply changes to struct
      record = Ecto.Changeset.apply_changes(changeset)
      # Manually set timestamps since we have no Repo
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      record = %{record | inserted_at: now, updated_at: now}

      restored = EntityRecord.to_entity(record)

      assert restored.id == original.id
      assert restored.type == original.type
      assert restored.name == original.name
      assert restored.identifiers == original.identifiers
      assert restored.attributes == original.attributes
      assert restored.metadata == original.metadata
    end

    test "round-trip preserves all entity types" do
      for type <- [:person, :company, :domain, :asset, :document] do
        original = Entity.new(type, "Test #{type}")
        changeset = EntityRecord.from_entity(original)
        record = Ecto.Changeset.apply_changes(changeset)
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        record = %{record | inserted_at: now, updated_at: now}

        restored = EntityRecord.to_entity(record)
        assert restored.type == type, "Round-trip failed for type: #{type}"
        assert restored.name == "Test #{type}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # safe_to_atom edge cases (tested indirectly via to_entity/1)
  # ---------------------------------------------------------------------------

  describe "safe_to_atom behavior via to_entity/1" do
    test "falls back to :document for invalid type string" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      record = %EntityRecord{
        id: "unknown-type-1",
        type: "nonexistent_type_that_does_not_exist_as_atom",
        name: "Unknown Type",
        inserted_at: now,
        updated_at: now
      }

      entity = EntityRecord.to_entity(record)
      assert entity.type == :document
    end

    test "passes through atom types directly" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      record = %EntityRecord{
        id: "atom-type-1",
        type: "person",
        name: "Atom Type Test",
        inserted_at: now,
        updated_at: now
      }

      entity = EntityRecord.to_entity(record)
      assert entity.type == :person
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
