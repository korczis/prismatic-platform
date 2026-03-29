defmodule PrismaticDd.Dataroom.DocumentsTest do
  @moduledoc """
  Tests for DD Dataroom document management.
  """

  use ExUnit.Case, async: false

  alias PrismaticDd.Schemas.DataroomDocument

  describe "DataroomDocument schema" do
    test "categories/0 returns standard M&A categories" do
      categories = DataroomDocument.categories()
      assert "legal" in categories
      assert "financial" in categories
      assert "tax" in categories
      assert "technical" in categories
      assert "hr" in categories
      assert "commercial" in categories
      assert "compliance" in categories
      assert "corporate" in categories
      assert length(categories) == 8
    end

    test "statuses/0 returns valid statuses" do
      statuses = DataroomDocument.statuses()
      assert "missing" in statuses
      assert "approved" in statuses
      assert "expired" in statuses
      assert length(statuses) == 7
    end

    test "complete?/1 returns true for uploaded/under_review/approved" do
      assert DataroomDocument.complete?(%DataroomDocument{status: "uploaded"})
      assert DataroomDocument.complete?(%DataroomDocument{status: "under_review"})
      assert DataroomDocument.complete?(%DataroomDocument{status: "approved"})
    end

    test "complete?/1 returns false for missing/requested/in_progress/expired" do
      refute DataroomDocument.complete?(%DataroomDocument{status: "missing"})
      refute DataroomDocument.complete?(%DataroomDocument{status: "requested"})
      refute DataroomDocument.complete?(%DataroomDocument{status: "in_progress"})
      refute DataroomDocument.complete?(%DataroomDocument{status: "expired"})
    end

    test "changeset validates required fields" do
      changeset = DataroomDocument.changeset(%DataroomDocument{}, %{})
      refute changeset.valid?
      errors = errors_on(changeset)
      assert errors[:title]
      assert errors[:category]
      assert errors[:deal_id]
    end

    test "changeset validates category inclusion" do
      changeset =
        DataroomDocument.changeset(%DataroomDocument{}, %{
          title: "Test",
          category: "invalid",
          deal_id: Ecto.UUID.generate()
        })

      assert %{category: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates status inclusion" do
      changeset =
        DataroomDocument.changeset(%DataroomDocument{}, %{
          title: "Test",
          category: "legal",
          deal_id: Ecto.UUID.generate(),
          status: "invalid"
        })

      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "changeset validates version must be positive" do
      changeset =
        DataroomDocument.changeset(%DataroomDocument{}, %{
          title: "Test",
          category: "legal",
          deal_id: Ecto.UUID.generate(),
          version: 0
        })

      assert %{version: _} = errors_on(changeset)
    end

    test "changeset accepts valid document" do
      changeset =
        DataroomDocument.changeset(%DataroomDocument{}, %{
          title: "Articles of Association",
          title_local: "Stanovy spolecnosti",
          category: "legal",
          deal_id: Ecto.UUID.generate(),
          status: "missing",
          responsible_person: "Jan Novak",
          tags: ["critical", "founding"]
        })

      assert changeset.valid?
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
