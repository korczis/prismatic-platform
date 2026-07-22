defmodule Prismatic.Evidence.Reference.Schemas.EdgeSchemaTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Reference.Schemas.EdgeSchema

  defp base_attrs(overrides \\ %{}) do
    Map.merge(
      %{edge_type: :cites, source_id: Ecto.UUID.generate(), target_id: Ecto.UUID.generate()},
      overrides
    )
  end

  describe "changeset/2" do
    test "valid with required fields, derives inverse_edge_type from the registry" do
      changeset = EdgeSchema.changeset(%EdgeSchema{}, base_attrs())
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :inverse_edge_type) == :cited_by
    end

    test "invalid without edge_type" do
      changeset =
        EdgeSchema.changeset(%EdgeSchema{}, %{
          source_id: Ecto.UUID.generate(),
          target_id: Ecto.UUID.generate()
        })

      refute changeset.valid?
      assert %{edge_type: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid without source_id or target_id" do
      changeset = EdgeSchema.changeset(%EdgeSchema{}, %{edge_type: :cites})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert %{source_id: ["can't be blank"]} = errors
      assert %{target_id: ["can't be blank"]} = errors
    end

    test "invalid with an unregistered edge_type — Ecto.Enum rejects the cast before validate_edge_type runs" do
      changeset = EdgeSchema.changeset(%EdgeSchema{}, base_attrs(%{edge_type: :not_a_real_type}))
      refute changeset.valid?
      assert %{edge_type: [_ | _]} = errors_on(changeset)
    end

    test "derives a different inverse_edge_type for a different edge_type" do
      changeset = EdgeSchema.changeset(%EdgeSchema{}, base_attrs(%{edge_type: :parent_of}))
      assert Ecto.Changeset.get_change(changeset, :inverse_edge_type) == :child_of
    end

    test "accepts optional fields" do
      changeset =
        EdgeSchema.changeset(
          %EdgeSchema{},
          base_attrs(%{label: "supports", confidence: 0.5, scope: "app:x"})
        )

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :label) == "supports"
      assert Ecto.Changeset.get_change(changeset, :confidence) == 0.5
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
