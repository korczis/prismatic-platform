defmodule Prismatic.Evidence.Reference.Schemas.AliasSchemaTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Reference.Schemas.AliasSchema

  describe "changeset/2" do
    test "valid with alias and node_id" do
      changeset =
        AliasSchema.changeset(%AliasSchema{}, %{alias: "old-name", node_id: Ecto.UUID.generate()})

      assert changeset.valid?
      assert Ecto.Changeset.get_field(changeset, :scope) == "global"
    end

    test "invalid without alias" do
      changeset = AliasSchema.changeset(%AliasSchema{}, %{node_id: Ecto.UUID.generate()})
      refute changeset.valid?
      assert %{alias: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid without node_id" do
      changeset = AliasSchema.changeset(%AliasSchema{}, %{alias: "old-name"})
      refute changeset.valid?
      assert %{node_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "accepts an explicit scope" do
      changeset =
        AliasSchema.changeset(%AliasSchema{}, %{
          alias: "old-name",
          node_id: Ecto.UUID.generate(),
          scope: "app:prismatic_web"
        })

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :scope) == "app:prismatic_web"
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
