defmodule PrismaticDd.Entity.EntityTypeRegressionTest do
  @moduledoc """
  Regression test for Entity.from_map/1 crash on unknown entity types.

  Bug: Entity.Store GenServer crashed on startup when encountering
  entity files with type "individual_business" (not in allowlist).
  Fix: Added :individual_business to @valid_entity_types.
  """
  use ExUnit.Case, async: true

  alias PrismaticDd.Entity

  describe "from_map/1 entity type regression" do
    test "accepts individual_business type without crashing" do
      data = %{
        "id" => "test_ib_1",
        "type" => "individual_business",
        "name" => "Test IB Entity",
        "identifiers" => %{"ico" => "12345678"},
        "attributes" => %{},
        "documents" => [],
        "analysis" => %{},
        "metadata" => %{},
        "created_at" => nil,
        "updated_at" => nil
      }

      entity = Entity.from_map(data)

      assert entity.id == "test_ib_1"
      assert entity.type == :individual_business
      assert entity.name == "Test IB Entity"
    end

    test "accepts all valid entity types" do
      for type <- ~w(person company domain asset document individual_business organization) do
        data = %{
          "id" => "test_#{type}",
          "type" => type,
          "name" => "Test #{type}",
          "identifiers" => %{},
          "attributes" => %{},
          "documents" => [],
          "analysis" => %{},
          "metadata" => %{}
        }

        entity = Entity.from_map(data)
        assert entity.type == String.to_existing_atom(type)
      end
    end

    test "loads the obec-zelenec municipality manifest without crashing the EntityStore" do
      # Regression: this fixture (real Czech municipality entry stored under
      # entities/company/) used type "organization", which was previously not
      # in the allowlist. EntityStore logged
      # `[EntityStore] Skipping corrupt entity file ...: Invalid entity type:
      # organization` on every dev/test boot until the type was added.
      data = %{
        "id" => "organization-obec-zelenec",
        "type" => "organization",
        "name" => "Obec Zeleneč",
        "identifiers" => %{"domain" => "obec-zelenec.cz"},
        "attributes" => %{"country" => "CZ"},
        "documents" => [],
        "analysis" => %{},
        "metadata" => %{}
      }

      entity = Entity.from_map(data)
      assert entity.type == :organization
      assert entity.name == "Obec Zeleneč"
    end

    test "raises ArgumentError for truly invalid types" do
      data = %{
        "id" => "test_invalid",
        "type" => "nonexistent_type_xyz_#{System.unique_integer([:positive])}",
        "name" => "Invalid"
      }

      assert_raise ArgumentError, fn ->
        Entity.from_map(data)
      end
    end
  end
end
