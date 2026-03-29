defmodule PrismaticDd.Schemas.DataroomDocumentTest do
  @moduledoc """
  Tests for DataroomDocument Ecto schema.
  TACH: Test coverage for apps/prismatic_dd/lib/prismatic_dd/schemas/dataroom_document.ex
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Schemas.DataroomDocument

  describe "categories/0" do
    test "returns 8 standard categories" do
      assert length(DataroomDocument.categories()) == 8
      assert "legal" in DataroomDocument.categories()
    end
  end

  describe "complete?/1" do
    test "true for approved" do
      assert DataroomDocument.complete?(%DataroomDocument{status: "approved"})
    end

    test "false for missing" do
      refute DataroomDocument.complete?(%DataroomDocument{status: "missing"})
    end
  end

  describe "changeset/2" do
    test "requires title, category, deal_id" do
      changeset = DataroomDocument.changeset(%DataroomDocument{}, %{})
      refute changeset.valid?
    end

    test "validates category" do
      cs = DataroomDocument.changeset(%DataroomDocument{}, %{title: "T", category: "bad", deal_id: Ecto.UUID.generate()})
      refute cs.valid?
    end
  end
end
