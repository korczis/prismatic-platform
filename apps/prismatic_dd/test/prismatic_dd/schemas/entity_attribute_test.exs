defmodule PrismaticDd.Schemas.EntityAttributeTest do
  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.EntityAttribute

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        entity_id: Ecto.UUID.generate(),
        key: "net_worth_czk",
        value: %{"amount" => 45_000_000_000, "year" => 2025}
      }

      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      assert changeset.valid?
    end

    test "valid changeset with all fields" do
      attrs = %{
        entity_id: Ecto.UUID.generate(),
        key: "party_membership",
        value: %{"party" => "ODS", "role" => "member"},
        source: "parliament",
        confidence: 0.95,
        valid_from: ~U[2021-10-08 00:00:00Z],
        valid_until: ~U[2025-10-08 00:00:00Z]
      }

      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      assert changeset.valid?
    end

    test "invalid without entity_id" do
      attrs = %{key: "test", value: %{"a" => 1}}
      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).entity_id
    end

    test "invalid without key" do
      attrs = %{entity_id: Ecto.UUID.generate(), value: %{"a" => 1}}
      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).key
    end

    test "invalid without value" do
      attrs = %{entity_id: Ecto.UUID.generate(), key: "test"}
      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      refute changeset.valid?
      assert "can't be blank" in errors_on(changeset).value
    end

    test "confidence must be between 0.0 and 1.0" do
      base = %{
        entity_id: Ecto.UUID.generate(),
        key: "test",
        value: %{"a" => 1}
      }

      assert EntityAttribute.changeset(%EntityAttribute{}, Map.put(base, :confidence, 0.0)).valid?
      assert EntityAttribute.changeset(%EntityAttribute{}, Map.put(base, :confidence, 0.5)).valid?
      assert EntityAttribute.changeset(%EntityAttribute{}, Map.put(base, :confidence, 1.0)).valid?

      refute EntityAttribute.changeset(%EntityAttribute{}, Map.put(base, :confidence, -0.1)).valid?
      refute EntityAttribute.changeset(%EntityAttribute{}, Map.put(base, :confidence, 1.1)).valid?
    end

    test "default confidence is 1.0" do
      attrs = %{
        entity_id: Ecto.UUID.generate(),
        key: "test",
        value: %{"a" => 1}
      }

      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      assert Ecto.Changeset.get_field(changeset, :confidence) == 1.0
    end

    test "value can store complex nested data" do
      attrs = %{
        entity_id: Ecto.UUID.generate(),
        key: "complex_attr",
        value: %{
          "level1" => %{
            "level2" => [1, 2, 3],
            "nested_map" => %{"key" => "value"}
          },
          "list" => ["a", "b", "c"]
        }
      }

      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      assert changeset.valid?
    end

    test "source field is optional" do
      attrs = %{
        entity_id: Ecto.UUID.generate(),
        key: "test",
        value: %{"a" => 1}
      }

      changeset = EntityAttribute.changeset(%EntityAttribute{}, attrs)
      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :source) == nil
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
