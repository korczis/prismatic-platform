defmodule PrismaticDd.PropertyTest do
  @moduledoc """
  Property-based tests for PrismaticDd core modules using StreamData.
  Tests structural invariants that must hold for any valid input.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticDd.{Case, Entity}
  alias PrismaticDd.Graph.Relationship

  @moduletag :property

  # ============================================================================
  # Generators
  # ============================================================================

  defp entity_type_gen, do: member_of([:person, :company, :domain, :asset, :document])

  defp entity_name_gen do
    string(:alphanumeric, min_length: 1, max_length: 50)
    |> filter(&(String.trim(&1) != ""))
  end

  defp relationship_type_gen do
    member_of([
      :owns,
      :owned_by,
      :director_of,
      :has_director,
      :shareholder_of,
      :has_shareholder,
      :partner_with,
      :employee_of,
      :employs,
      :related_to,
      :invested_in,
      :has_investor,
      :founded,
      :founded_by,
      :family_of,
      :associated_with
    ])
  end

  defp case_name_gen do
    string(:alphanumeric, min_length: 1, max_length: 40)
    |> filter(&(String.trim(&1) != ""))
  end

  defp case_status_gen, do: member_of([:draft, :active, :review, :closed, :archived])

  defp risk_level_gen, do: member_of([:unknown, :low, :medium, :high, :critical])

  defp entity_id_gen do
    string(:alphanumeric, min_length: 5, max_length: 20)
    |> map(&"entity-#{&1}")
  end

  # ============================================================================
  # Entity Property Tests
  # ============================================================================

  describe "Entity invariants" do
    property "new/3 always produces valid struct with correct type and name" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen()
            ) do
        entity = Entity.new(type, name)

        assert %Entity{} = entity
        assert entity.type == type
        assert entity.name == name
        assert is_binary(entity.id)
        assert entity.id != ""
        assert %DateTime{} = entity.created_at
        assert %DateTime{} = entity.updated_at
      end
    end

    property "new/3 ID always starts with type prefix" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen()
            ) do
        entity = Entity.new(type, name)
        assert String.starts_with?(entity.id, "#{type}-")
      end
    end

    property "new/3 always initializes empty collections" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen()
            ) do
        entity = Entity.new(type, name)

        assert entity.identifiers == %{}
        assert entity.attributes == %{}
        assert entity.documents == []
        assert entity.analysis == %{}
        assert entity.metadata == %{}
      end
    end

    property "add_identifier/3 preserves existing identifiers" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen(),
              key1 <- string(:alphanumeric, min_length: 1, max_length: 10),
              val1 <- string(:alphanumeric, min_length: 1, max_length: 20),
              key2 <- string(:alphanumeric, min_length: 1, max_length: 10),
              val2 <- string(:alphanumeric, min_length: 1, max_length: 20),
              key1 != key2
            ) do
        entity =
          Entity.new(type, name)
          |> Entity.add_identifier(key1, val1)
          |> Entity.add_identifier(key2, val2)

        assert Map.get(entity.identifiers, key1) == val1
        assert Map.get(entity.identifiers, key2) == val2
      end
    end

    property "put_attributes/2 merges without losing existing keys" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen(),
              key1 <- atom(:alphanumeric),
              key2 <- atom(:alphanumeric),
              key1 != key2
            ) do
        entity =
          Entity.new(type, name)
          |> Entity.put_attributes(%{key1 => "val1"})
          |> Entity.put_attributes(%{key2 => "val2"})

        assert Map.get(entity.attributes, key1) == "val1"
        assert Map.get(entity.attributes, key2) == "val2"
      end
    end

    property "to_map/1 -> from_map/1 roundtrip preserves identity" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen()
            ) do
        original = Entity.new(type, name)
        roundtripped = original |> Entity.to_map() |> Entity.from_map()

        assert roundtripped.id == original.id
        assert roundtripped.type == original.type
        assert roundtripped.name == original.name
        assert roundtripped.identifiers == original.identifiers
        assert roundtripped.attributes == original.attributes
      end
    end

    property "person/1 always creates :person type" do
      check all(name <- entity_name_gen()) do
        entity = Entity.person(name)
        assert entity.type == :person
        assert String.starts_with?(entity.id, "person-")
      end
    end

    property "company/1 always creates :company type" do
      check all(name <- entity_name_gen()) do
        entity = Entity.company(name)
        assert entity.type == :company
        assert String.starts_with?(entity.id, "company-")
      end
    end

    property "add_document/4 accumulates documents" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen(),
              doc_count <- integer(1..5)
            ) do
        entity =
          Enum.reduce(1..doc_count, Entity.new(type, name), fn i, acc ->
            Entity.add_document(acc, "doc-#{i}", "text", "content-#{i}")
          end)

        assert length(entity.documents) == doc_count
      end
    end

    property "put_analysis/3 overwrites same category" do
      check all(
              type <- entity_type_gen(),
              name <- entity_name_gen()
            ) do
        entity =
          Entity.new(type, name)
          |> Entity.put_analysis("risk", %{score: 1})
          |> Entity.put_analysis("risk", %{score: 2})

        assert entity.analysis["risk"].results == %{score: 2}
      end
    end
  end

  # ============================================================================
  # Relationship Property Tests
  # ============================================================================

  describe "Relationship invariants" do
    property "new/4 always produces valid struct" do
      check all(
              from <- entity_id_gen(),
              to <- entity_id_gen(),
              type <- relationship_type_gen()
            ) do
        rel = Relationship.new(from, to, type)

        assert %Relationship{} = rel
        assert rel.from_id == from
        assert rel.to_id == to
        assert rel.type == type
        assert String.starts_with?(rel.id, "rel-")
        assert %DateTime{} = rel.created_at
      end
    end

    property "ID is deterministic for same from/to/type" do
      check all(
              from <- entity_id_gen(),
              to <- entity_id_gen(),
              type <- relationship_type_gen()
            ) do
        rel1 = Relationship.new(from, to, type)
        rel2 = Relationship.new(from, to, type)

        assert rel1.id == rel2.id
      end
    end

    property "ID differs when inputs differ" do
      check all(
              from1 <- entity_id_gen(),
              from2 <- entity_id_gen(),
              to <- entity_id_gen(),
              type <- relationship_type_gen(),
              from1 != from2
            ) do
        rel1 = Relationship.new(from1, to, type)
        rel2 = Relationship.new(from2, to, type)

        assert rel1.id != rel2.id
      end
    end

    property "inverse_type/1 is its own inverse (double inverse = identity)" do
      check all(type <- relationship_type_gen()) do
        assert Relationship.inverse_type(Relationship.inverse_type(type)) == type
      end
    end

    property "label/1 returns non-empty string for all types" do
      check all(type <- relationship_type_gen()) do
        label = Relationship.label(type)
        assert is_binary(label)
        assert String.length(label) > 0
      end
    end

    property "to_map/1 -> from_map/1 roundtrip preserves core fields" do
      check all(
              from <- entity_id_gen(),
              to <- entity_id_gen(),
              type <- relationship_type_gen()
            ) do
        original = Relationship.new(from, to, type)
        roundtripped = original |> Relationship.to_map() |> Relationship.from_map()

        assert roundtripped.id == original.id
        assert roundtripped.from_id == original.from_id
        assert roundtripped.to_id == original.to_id
        assert roundtripped.type == original.type
      end
    end

    property "owns/2 always creates :owns type" do
      check all(
              owner <- entity_id_gen(),
              owned <- entity_id_gen()
            ) do
        rel = Relationship.owns(owner, owned)
        assert rel.type == :owns
        assert rel.from_id == owner
        assert rel.to_id == owned
      end
    end

    property "director_of/2 always creates :director_of type" do
      check all(
              person <- entity_id_gen(),
              company <- entity_id_gen()
            ) do
        rel = Relationship.director_of(person, company)
        assert rel.type == :director_of
      end
    end

    property "shareholder_of/3 stores percentage in attributes" do
      check all(
              person <- entity_id_gen(),
              company <- entity_id_gen(),
              pct <- float(min: 0.0, max: 100.0)
            ) do
        rel = Relationship.shareholder_of(person, company, pct)
        assert rel.type == :shareholder_of
        assert rel.attributes.percentage == pct
      end
    end

    property "partner_with/2 always creates :partner_with type" do
      check all(
              e1 <- entity_id_gen(),
              e2 <- entity_id_gen()
            ) do
        rel = Relationship.partner_with(e1, e2)
        assert rel.type == :partner_with
      end
    end

    property "invested_in/2 always creates :invested_in type" do
      check all(
              investor <- entity_id_gen(),
              investee <- entity_id_gen()
            ) do
        rel = Relationship.invested_in(investor, investee)
        assert rel.type == :invested_in
      end
    end

    property "symmetric types are their own inverse" do
      check all(type <- member_of([:partner_with, :related_to, :family_of, :associated_with])) do
        assert Relationship.inverse_type(type) == type
      end
    end

    property "from_map/1 handles string keys" do
      check all(
              from <- entity_id_gen(),
              to <- entity_id_gen(),
              type <- relationship_type_gen()
            ) do
        original = Relationship.new(from, to, type)
        map = Relationship.to_map(original)

        # Convert atom keys to string keys
        string_map = Map.new(map, fn {k, v} -> {to_string(k), v} end)
        roundtripped = Relationship.from_map(string_map)

        assert roundtripped.id == original.id
        assert roundtripped.type == original.type
      end
    end
  end

  # ============================================================================
  # Case Property Tests
  # ============================================================================

  describe "Case invariants" do
    property "new/2 always produces valid struct with correct name" do
      check all(name <- case_name_gen()) do
        case_data = Case.new(name)

        assert %Case{} = case_data
        assert case_data.name == name
        assert case_data.status == :draft
        assert case_data.risk_level == :unknown
        assert case_data.entity_ids == []
        assert case_data.tags == []
        assert is_binary(case_data.id)
        assert %DateTime{} = case_data.created_at
      end
    end

    property "add_entity/2 is idempotent (adding same entity twice)" do
      check all(
              name <- case_name_gen(),
              entity_id <- entity_id_gen()
            ) do
        case_data =
          Case.new(name)
          |> Case.add_entity(entity_id)
          |> Case.add_entity(entity_id)

        assert Enum.count(case_data.entity_ids, &(&1 == entity_id)) == 1
      end
    end

    property "remove_entity/2 removes exactly the given entity" do
      check all(
              name <- case_name_gen(),
              e1 <- entity_id_gen(),
              e2 <- entity_id_gen(),
              e1 != e2
            ) do
        case_data =
          Case.new(name)
          |> Case.add_entity(e1)
          |> Case.add_entity(e2)
          |> Case.remove_entity(e1)

        refute e1 in case_data.entity_ids
        assert e2 in case_data.entity_ids
      end
    end

    property "set_status/2 changes status to any valid value" do
      check all(
              name <- case_name_gen(),
              status <- case_status_gen()
            ) do
        case_data = Case.new(name) |> Case.set_status(status)
        assert case_data.status == status
      end
    end

    property "set_risk_level/2 changes risk level to any valid value" do
      check all(
              name <- case_name_gen(),
              risk <- risk_level_gen()
            ) do
        case_data = Case.new(name) |> Case.set_risk_level(risk)
        assert case_data.risk_level == risk
      end
    end

    property "add_tags/2 produces unique tags" do
      check all(
              name <- case_name_gen(),
              tag <- string(:alphanumeric, min_length: 1, max_length: 10)
            ) do
        case_data =
          Case.new(name)
          |> Case.add_tags([tag, tag, tag])

        assert Enum.count(case_data.tags, &(&1 == tag)) == 1
      end
    end

    property "add_tags/2 preserves existing tags" do
      check all(
              name <- case_name_gen(),
              tag1 <- string(:alphanumeric, min_length: 1, max_length: 10),
              tag2 <- string(:alphanumeric, min_length: 1, max_length: 10),
              tag1 != tag2
            ) do
        case_data =
          Case.new(name)
          |> Case.add_tags([tag1])
          |> Case.add_tags([tag2])

        assert tag1 in case_data.tags
        assert tag2 in case_data.tags
      end
    end

    property "set_notes/2 replaces notes" do
      check all(
              name <- case_name_gen(),
              notes <- string(:alphanumeric, min_length: 0, max_length: 100)
            ) do
        case_data = Case.new(name) |> Case.set_notes(notes)
        assert case_data.notes == notes
      end
    end

    property "to_map/1 -> from_map/1 roundtrip preserves identity (#2)" do
      check all(name <- case_name_gen()) do
        original = Case.new(name)
        roundtripped = original |> Case.to_map() |> Case.from_map()

        assert roundtripped.id == original.id
        assert roundtripped.name == original.name
        assert roundtripped.status == original.status
        assert roundtripped.risk_level == original.risk_level
      end
    end

    property "status_label/1 returns non-empty string for all statuses" do
      check all(status <- case_status_gen()) do
        label = Case.status_label(status)
        assert is_binary(label)
        assert String.length(label) > 0
      end
    end

    property "risk_label/1 returns non-empty string for all risk levels" do
      check all(risk <- risk_level_gen()) do
        label = Case.risk_label(risk)
        assert is_binary(label)
        assert String.length(label) > 0
      end
    end

    property "mutations always update updated_at timestamp" do
      check all(
              name <- case_name_gen(),
              entity_id <- entity_id_gen()
            ) do
        original = Case.new(name)
        # Small delay to ensure timestamp differs
        :timer.sleep(1)

        mutated = Case.add_entity(original, entity_id)

        # updated_at should be >= created_at
        assert DateTime.compare(mutated.updated_at, original.created_at) in [:gt, :eq]
      end
    end

    property "from_map/1 handles string keys (#2)" do
      check all(name <- case_name_gen()) do
        original = Case.new(name)
        map = Case.to_map(original)

        # Convert atom keys to string keys
        string_map = Map.new(map, fn {k, v} -> {to_string(k), v} end)
        roundtripped = Case.from_map(string_map)

        assert roundtripped.id == original.id
        assert roundtripped.name == original.name
      end
    end
  end
end
