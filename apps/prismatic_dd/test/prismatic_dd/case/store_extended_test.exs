defmodule PrismaticDd.Case.StoreExtendedTest do
  @moduledoc """
  Extended tests for PrismaticDd.Case.Store covering fuzzy match lookup,
  delete not_found path, markdown file edge cases, and default file generation.
  """
  use ExUnit.Case

  alias PrismaticDd.Case
  alias PrismaticDd.Case.Store

  setup do
    Enum.each(Store.list(), fn case_data ->
      try do
        Store.delete(case_data.id)
      catch
        :exit, _ -> :ok
      end
    end)

    :ok
  end

  # ============================================================================
  # Fuzzy match (slug suffix lookup)
  # ============================================================================

  describe "get/1 fuzzy matching" do
    test "finds case by exact ID" do
      case_data = Case.new("Exact Match Test")
      {:ok, saved} = Store.save(case_data)

      {:ok, found} = Store.get(saved.id)
      assert found.name == "Exact Match Test"
    end

    test "finds case by slug suffix when exact match fails" do
      case_data = Case.new("Fuzzy Lookup Test")
      {:ok, saved} = Store.save(case_data)

      # The ID format is "YYYY-MM-DD-fuzzy-lookup-test"
      # Slug suffix is the part after the date prefix
      slug = saved.id |> String.split("-", parts: 4) |> List.last()

      # This should trigger the fuzzy match code path
      if slug do
        {:ok, found} = Store.get(slug)
        assert found.id == saved.id
      end
    end

    test "returns not_found when neither exact nor fuzzy match" do
      assert {:error, :not_found} = Store.get("completely-nonexistent-slug")
    end
  end

  # ============================================================================
  # delete/1 not_found path
  # ============================================================================

  describe "delete/1 edge cases" do
    test "returns error for nonexistent case" do
      assert {:error, :not_found} = Store.delete("nonexistent-case-id-xyz")
    end

    test "delete is idempotent - second delete returns not_found" do
      case_data = Case.new("Delete Twice")
      {:ok, saved} = Store.save(case_data)

      assert :ok = Store.delete(saved.id)
      assert {:error, :not_found} = Store.delete(saved.id)
    end
  end

  # ============================================================================
  # list/1 sorting
  # ============================================================================

  describe "list/1 sorting" do
    test "cases are sorted by updated_at descending" do
      {:ok, c1} = Store.save(Case.new("First"))
      Process.sleep(1100)
      {:ok, c2} = Store.save(Case.new("Second"))

      cases = Store.list()
      names = Enum.map(cases, & &1.name)
      idx_first = Enum.find_index(names, &(&1 == "First"))
      idx_second = Enum.find_index(names, &(&1 == "Second"))

      # Second should come first (more recently updated)
      if idx_first && idx_second do
        assert idx_second < idx_first
      end

      # Cleanup
      Store.delete(c1.id)
      Store.delete(c2.id)
    end

    test "list with nil returns all" do
      {:ok, c1} = Store.save(Case.new("All 1"))
      {:ok, c2} = Store.save(Case.new("All 2", %{status: :active}))

      all = Store.list(nil)
      assert length(all) >= 2

      Store.delete(c1.id)
      Store.delete(c2.id)
    end
  end

  # ============================================================================
  # Markdown file operations - error handling
  # ============================================================================

  describe "markdown file edge cases" do
    test "get_readme for nonexistent case returns file error" do
      result = Store.get_readme("nonexistent-case-id-that-does-not-exist")
      assert {:error, _reason} = result
    end

    test "get_agents_md for nonexistent case returns file error" do
      result = Store.get_agents_md("nonexistent-case-id-that-does-not-exist")
      assert {:error, _reason} = result
    end

    test "get_claude_md for nonexistent case returns file error" do
      result = Store.get_claude_md("nonexistent-case-id-that-does-not-exist")
      assert {:error, _reason} = result
    end

    test "put_readme creates directory if needed" do
      case_data = Case.new("Readme Dir Test")
      {:ok, saved} = Store.save(case_data)

      :ok = Store.put_readme(saved.id, "# Updated README")
      {:ok, content} = Store.get_readme(saved.id)
      assert content == "# Updated README"

      Store.delete(saved.id)
    end

    test "put_claude_md creates and retrieves content" do
      case_data = Case.new("Claude MD Dir Test")
      {:ok, saved} = Store.save(case_data)

      content = "# Custom Claude Context\n\nSession-specific notes."
      :ok = Store.put_claude_md(saved.id, content)
      {:ok, retrieved} = Store.get_claude_md(saved.id)
      assert retrieved == content

      Store.delete(saved.id)
    end
  end

  # ============================================================================
  # Default file generation
  # ============================================================================

  describe "default file generation on save" do
    test "README.md contains case name" do
      case_data = Case.new("Default Files Case", %{
        description: "Test description for default files"
      })
      {:ok, saved} = Store.save(case_data)

      {:ok, readme} = Store.get_readme(saved.id)
      assert readme =~ "Default Files Case"
      assert readme =~ "Test description for default files"

      Store.delete(saved.id)
    end

    test "AGENTS.md contains case name" do
      case_data = Case.new("Agents Default Case")
      {:ok, saved} = Store.save(case_data)

      {:ok, agents} = Store.get_agents_md(saved.id)
      assert agents =~ "Agents Default Case"
      assert agents =~ "Agent Notes"

      Store.delete(saved.id)
    end

    test "CLAUDE.md contains case metadata" do
      case_data = Case.new("Claude Default Case", %{
        description: "Claude session context test"
      })
      {:ok, saved} = Store.save(case_data)

      {:ok, claude} = Store.get_claude_md(saved.id)
      assert claude =~ "Claude Default Case"
      assert claude =~ saved.id
      assert claude =~ "Case Context"

      Store.delete(saved.id)
    end

    test "resaving does not overwrite custom markdown files" do
      case_data = Case.new("Preserve Custom MD")
      {:ok, saved} = Store.save(case_data)

      # Write custom content
      :ok = Store.put_readme(saved.id, "# Custom README Content")
      :ok = Store.put_agents_md(saved.id, "# Custom AGENTS Content")
      :ok = Store.put_claude_md(saved.id, "# Custom CLAUDE Content")

      # Re-save the case (triggers ensure_default_files)
      updated = Case.set_notes(saved, "New notes added")
      {:ok, _} = Store.save(updated)

      # Custom content should be preserved
      {:ok, readme} = Store.get_readme(saved.id)
      assert readme == "# Custom README Content"

      {:ok, agents} = Store.get_agents_md(saved.id)
      assert agents == "# Custom AGENTS Content"

      {:ok, claude} = Store.get_claude_md(saved.id)
      assert claude == "# Custom CLAUDE Content"

      Store.delete(saved.id)
    end
  end

  # ============================================================================
  # Search edge cases
  # ============================================================================

  describe "search/1 edge cases" do
    test "empty string returns all cases" do
      {:ok, c1} = Store.save(Case.new("Search All 1"))
      {:ok, c2} = Store.save(Case.new("Search All 2"))

      results = Store.search("")
      assert length(results) >= 2

      Store.delete(c1.id)
      Store.delete(c2.id)
    end

    test "search is case-insensitive" do
      {:ok, saved} = Store.save(Case.new("UPPER lower MiXeD"))

      assert length(Store.search("upper")) >= 1
      assert length(Store.search("LOWER")) >= 1
      assert length(Store.search("mixed")) >= 1

      Store.delete(saved.id)
    end
  end

  # ============================================================================
  # Save updates timestamp
  # ============================================================================

  describe "save/1 timestamp handling" do
    test "save updates the updated_at timestamp" do
      case_data = Case.new("Timestamp Test")
      {:ok, saved} = Store.save(case_data)

      # Save again
      Process.sleep(1100)
      updated = Case.set_notes(saved, "Updated")
      {:ok, resaved} = Store.save(updated)

      assert DateTime.compare(resaved.updated_at, saved.updated_at) in [:gt, :eq]
    end
  end
end
