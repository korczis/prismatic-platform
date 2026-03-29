defmodule PrismaticDd.Dataroom.ChecklistTest do
  @moduledoc """
  Tests for DD Dataroom checklist template and computation.
  """

  use ExUnit.Case, async: true

  alias PrismaticDd.Dataroom.Checklist
  alias PrismaticDd.Schemas.DataroomDocument

  describe "standard_checklist/0" do
    test "returns non-empty list" do
      checklist = Checklist.standard_checklist()
      assert is_list(checklist)
      assert length(checklist) > 0
    end

    test "all entries have required fields" do
      checklist = Checklist.standard_checklist()

      for entry <- checklist do
        assert Map.has_key?(entry, :title), "Missing :title in #{inspect(entry)}"
        assert Map.has_key?(entry, :category), "Missing :category in #{inspect(entry)}"
        assert is_binary(entry.title)
        assert entry.title != ""
      end
    end

    test "all categories are valid DataroomDocument categories" do
      valid_categories = DataroomDocument.categories()
      checklist = Checklist.standard_checklist()

      for entry <- checklist do
        assert entry.category in valid_categories,
               "Invalid category '#{entry.category}' in entry: #{entry.title}"
      end
    end

    test "covers all 8 standard categories" do
      checklist = Checklist.standard_checklist()
      categories = checklist |> Enum.map(& &1.category) |> Enum.uniq() |> Enum.sort()

      expected = Enum.sort(DataroomDocument.categories())
      assert categories == expected
    end

    test "provides Czech localization for all entries" do
      checklist = Checklist.standard_checklist()

      for entry <- checklist do
        assert Map.has_key?(entry, :title_local),
               "Missing :title_local for: #{entry.title}"

        assert is_binary(entry.title_local)
        assert entry.title_local != ""
      end
    end

    test "provides subcategory for all entries" do
      checklist = Checklist.standard_checklist()

      for entry <- checklist do
        assert Map.has_key?(entry, :subcategory),
               "Missing :subcategory for: #{entry.title}"
      end
    end

    test "has at least 30 items" do
      checklist = Checklist.standard_checklist()
      assert length(checklist) >= 30
    end

    test "each category has at least 3 items" do
      checklist = Checklist.standard_checklist()
      by_category = Enum.group_by(checklist, & &1.category)

      for {category, items} <- by_category do
        assert length(items) >= 3,
               "Category '#{category}' has only #{length(items)} items (minimum 3)"
      end
    end
  end
end
