defmodule Prismatic.Evidence.Reference.Schemas.NodeSchemaTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Reference.Schemas.NodeSchema

  describe "changeset/2" do
    test "valid with required fields only" do
      changeset =
        NodeSchema.changeset(%NodeSchema{}, %{canonical_id: "doc.a", kind: :document, title: "A"})

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == nil
    end

    test "invalid without canonical_id" do
      changeset = NodeSchema.changeset(%NodeSchema{}, %{kind: :document, title: "A"})
      refute changeset.valid?
      assert %{canonical_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid without kind" do
      changeset = NodeSchema.changeset(%NodeSchema{}, %{canonical_id: "doc.a", title: "A"})
      refute changeset.valid?
      assert %{kind: ["can't be blank"]} = errors_on(changeset)
    end

    test "invalid with an unregistered kind" do
      changeset =
        NodeSchema.changeset(%NodeSchema{}, %{
          canonical_id: "doc.a",
          kind: :not_a_kind,
          title: "A"
        })

      refute changeset.valid?
    end

    test "invalid with an empty canonical_id" do
      changeset =
        NodeSchema.changeset(%NodeSchema{}, %{canonical_id: "", kind: :document, title: "A"})

      refute changeset.valid?
    end

    test "accepts optional fields" do
      changeset =
        NodeSchema.changeset(%NodeSchema{}, %{
          canonical_id: "doc.a",
          kind: :document,
          title: "A",
          summary: "s",
          scope: "app:x",
          owner: "team",
          status: :deprecated,
          source_path: "lib/a.ex"
        })

      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :status) == :deprecated
    end
  end

  describe "kinds/0 and statuses/0" do
    test "expose the registered enum values" do
      assert :document in NodeSchema.kinds()
      assert :active in NodeSchema.statuses()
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
