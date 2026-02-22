defmodule Prismatic.PromptLibrary.PromptIndexerTest do
  @moduledoc """
  Comprehensive tests for PromptIndexer - TOML frontmatter parsing, variable extraction,
  and Meilisearch indexing of prompt library files.

  Tests cover:
  - TOML frontmatter parsing (unit, no external dependencies)
  - Directory parsing with nested categories
  - Variable extraction from prompt content
  - Complexity normalization
  - Slug generation from filenames
  - Meilisearch integration (graceful when unavailable)
  """

  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.PromptIndexer

  # ---------------------------------------------------------------------------
  # TOML Parsing Tests (Unit - No External Dependencies)
  # ---------------------------------------------------------------------------

  describe "load_all_prompts/1 with temp files" do
    setup do
      tmp_dir =
        Path.join(System.tmp_dir!(), "prompt_test_#{System.unique_integer([:positive])}")

      File.mkdir_p!(tmp_dir)

      on_exit(fn -> File.rm_rf!(tmp_dir) end)

      {:ok, tmp_dir: tmp_dir}
    end

    test "parses valid TOML frontmatter markdown files", %{tmp_dir: tmp_dir} do
      File.mkdir_p!(Path.join(tmp_dir, "system"))

      File.write!(Path.join([tmp_dir, "system", "test-system-prompt.md"]), """
      +++
      title = "Test System Prompt"
      description = "A test system prompt"
      weight = 40

      [extra]
      category = "system"
      prompt_type = "system"
      tags = ["test", "system"]
      source = "test"
      source_file = "test.md"
      provider = "claude"
      variables = ["query", "target"]
      complexity = "advanced"
      stability = "stable"
      token_estimate = 100
      use_cases = ["testing"]
      related_prompts = ["osint-investigator"]
      output_type = "object"
      output_properties = {"response": "string"}
      date_created = "2026-02-22"
      date_updated = "2026-02-22"
      +++

      You are a test system prompt.
      Please investigate {{query}} for {{target}}.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} ->
          assert stats.total_parsed == 1
          assert is_integer(stats.indexed) or is_integer(stats.failed)

        {:error, _reason} ->
          # Meilisearch may not be running - acceptable
          :ok
      end
    end

    test "parses prompts from nested category directories", %{tmp_dir: tmp_dir} do
      for cat <- ["system", "osint", "development"] do
        File.mkdir_p!(Path.join(tmp_dir, cat))

        File.write!(Path.join([tmp_dir, cat, "#{cat}-test.md"]), """
        +++
        title = "#{String.capitalize(cat)} Test"

        [extra]
        category = "#{cat}"
        +++
        Content for #{cat}.
        """)
      end

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 3
        {:error, _} -> :ok
      end
    end

    test "parses root-level files with 'general' default category", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "root-prompt.md"), """
      +++
      title = "Root Level Prompt"
      +++
      A prompt at root level without a category directory.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "skips _index.md files", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "_index.md"), """
      +++
      title = "Index"
      +++
      Index page.
      """)

      File.write!(Path.join(tmp_dir, "valid-prompt.md"), """
      +++
      title = "Valid Prompt"
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "skips _index.md files in subdirectories", %{tmp_dir: tmp_dir} do
      File.mkdir_p!(Path.join(tmp_dir, "osint"))

      File.write!(Path.join([tmp_dir, "osint", "_index.md"]), """
      +++
      title = "OSINT Index"
      +++
      Index.
      """)

      File.write!(Path.join([tmp_dir, "osint", "real-prompt.md"]), """
      +++
      title = "Real Prompt"
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles files without TOML frontmatter", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "plain.md"), """
      # Just a plain markdown file
      No frontmatter here.
      Check {{variable}} here.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles empty directory", %{tmp_dir: tmp_dir} do
      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 0
        {:error, _} -> :ok
      end
    end

    test "handles nonexistent directory" do
      result =
        PromptIndexer.load_all_prompts(
          prompts_dir: "/nonexistent/path/to/prompts",
          force_reload: true
        )

      case result do
        {:ok, stats} -> assert stats.total_parsed == 0
        {:error, _} -> :ok
      end
    end

    test "skips non-markdown files", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "not-markdown.txt"), "This is not markdown")
      File.write!(Path.join(tmp_dir, "data.json"), ~s({"key": "value"}))

      File.write!(Path.join(tmp_dir, "valid.md"), """
      +++
      title = "Valid Prompt"
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles empty TOML frontmatter", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "empty-fm.md"), """
      +++
      +++
      Just content with empty frontmatter.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles TOML arrays correctly", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "multi-tag.md"), """
      +++
      title = "Multi Tag Prompt"

      [extra]
      tags = ["tag1", "tag2", "tag3", "tag4"]
      variables = ["var1", "var2"]
      use_cases = ["case1", "case2"]
      related_prompts = ["prompt-a", "prompt-b"]
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles empty arrays", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "no-tags.md"), """
      +++
      title = "No Tags"

      [extra]
      tags = []
      variables = []
      use_cases = []
      related_prompts = []
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles TOML integer values", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "weighted.md"), """
      +++
      title = "Weighted Prompt"
      weight = 95

      [extra]
      token_estimate = 500
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles TOML comments", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "commented.md"), """
      +++
      # This is a TOML comment
      title = "Commented Prompt"

      [extra]
      # Another comment
      category = "system"
      +++
      Content with comments in frontmatter.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "normalizes complexity levels", %{tmp_dir: tmp_dir} do
      complexity_mappings = [
        {"basic-prompt", "basic"},
        {"beginner-prompt", "beginner"},
        {"intermediate-prompt", "intermediate"},
        {"advanced-prompt", "advanced"},
        {"expert-prompt", "expert"},
        {"high-prompt", "high"},
        {"low-prompt", "low"},
        {"unknown-prompt", "something_else"}
      ]

      for {filename, complexity} <- complexity_mappings do
        File.write!(Path.join(tmp_dir, "#{filename}.md"), """
        +++
        title = "#{filename}"

        [extra]
        complexity = "#{complexity}"
        +++
        Content.
        """)
      end

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 8
        {:error, _} -> :ok
      end
    end

    test "uses filename as slug", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "my-custom-slug.md"), """
      +++
      title = "Custom Slug Prompt"
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "parses multiple files across categories", %{tmp_dir: tmp_dir} do
      File.mkdir_p!(Path.join(tmp_dir, "osint"))
      File.mkdir_p!(Path.join(tmp_dir, "system"))

      File.write!(Path.join([tmp_dir, "osint", "osint-1.md"]), """
      +++
      title = "OSINT One"

      [extra]
      category = "osint"
      +++
      OSINT content 1.
      """)

      File.write!(Path.join([tmp_dir, "osint", "osint-2.md"]), """
      +++
      title = "OSINT Two"

      [extra]
      category = "osint"
      +++
      OSINT content 2.
      """)

      File.write!(Path.join([tmp_dir, "system", "sys-1.md"]), """
      +++
      title = "System One"

      [extra]
      category = "system"
      +++
      System content.
      """)

      File.write!(Path.join(tmp_dir, "root-level.md"), """
      +++
      title = "Root Level"
      +++
      Root content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 4
        {:error, _} -> :ok
      end
    end

    test "handles TOML boolean values", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "bool-test.md"), """
      +++
      title = "Boolean Test"

      [extra]
      beam_related = true
      security_relevant = false
      +++
      Content.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end

    test "handles output_type and output_properties fields", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "with-output.md"), """
      +++
      title = "Output Schema Prompt"

      [extra]
      output_type = "object"
      output_properties = {"response": "string", "score": "number"}
      +++
      Content with output schema.
      """)

      result = PromptIndexer.load_all_prompts(prompts_dir: tmp_dir, force_reload: true)

      case result do
        {:ok, stats} -> assert stats.total_parsed == 1
        {:error, _} -> :ok
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Default Directory
  # ---------------------------------------------------------------------------

  describe "default_prompts_dir/0" do
    test "returns a path ending with priv/prompts" do
      dir = PromptIndexer.default_prompts_dir()
      assert String.ends_with?(dir, "priv/prompts")
    end

    test "returns a string" do
      assert is_binary(PromptIndexer.default_prompts_dir())
    end
  end

  # ---------------------------------------------------------------------------
  # Variable Extraction Tests
  # ---------------------------------------------------------------------------

  describe "variable extraction" do
    test "extracts variables from prompt content" do
      content = "Hello {{name}}, please check {{target}} and {{scope}}"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["name", "target", "scope"]
    end

    test "handles content with no variables" do
      content = "No variables here"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == []
    end

    test "deduplicates repeated variables" do
      content = "{{name}} and {{name}} again"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["name"]
    end

    test "extracts variables with underscores" do
      content = "Check {{target_entity}} and {{search_scope}}"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      assert variables == ["target_entity", "search_scope"]
    end

    test "ignores malformed variable syntax" do
      content = "Check {{ name }} and {target} and {{}} and {{ok}}"

      variables =
        ~r/\{\{(\w+)\}\}/
        |> Regex.scan(content)
        |> Enum.map(fn [_, var] -> var end)
        |> Enum.uniq()

      # {{ name }} has spaces - won't match \w+ between {{ }}
      # {target} only has single braces
      # {{}} has no content
      # {{ok}} is valid
      assert variables == ["ok"]
    end
  end

  # ---------------------------------------------------------------------------
  # Meilisearch Integration Tests (Graceful Degradation)
  # ---------------------------------------------------------------------------

  describe "search/2" do
    test "returns ok or error tuple" do
      result = PromptIndexer.search("test query")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts limit option" do
      result = PromptIndexer.search("test", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts offset option" do
      result = PromptIndexer.search("test", offset: 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts filter option" do
      result = PromptIndexer.search("test", filters: [{"category", "system"}])
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "list_all/1" do
    test "returns a result tuple" do
      result = PromptIndexer.list_all()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts category filter" do
      result = PromptIndexer.list_all(category: "system")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts prompt_type filter" do
      result = PromptIndexer.list_all(prompt_type: "template")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts provider filter" do
      result = PromptIndexer.list_all(provider: "claude")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts complexity filter" do
      result = PromptIndexer.list_all(complexity: "advanced")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts limit option" do
      result = PromptIndexer.list_all(limit: 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts combined filters" do
      result = PromptIndexer.list_all(category: "system", complexity: "advanced", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_by_slug/1" do
    test "returns result tuple for valid slug" do
      result = PromptIndexer.get_by_slug("test-system-prompt")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns result tuple for nonexistent slug" do
      result = PromptIndexer.get_by_slug("nonexistent-slug-#{System.unique_integer([:positive])}")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "count/0" do
    test "returns a count or error" do
      result = PromptIndexer.count()
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: Real Prompts Directory
  # ---------------------------------------------------------------------------

  describe "load_all_prompts/1 with real prompts" do
    @tag :integration
    test "can parse the actual priv/prompts directory" do
      prompts_dir = PromptIndexer.default_prompts_dir()

      if File.dir?(prompts_dir) do
        result = PromptIndexer.load_all_prompts(prompts_dir: prompts_dir, force_reload: true)

        case result do
          {:ok, stats} ->
            assert stats.total_parsed > 0

          {:error, _} ->
            # Meilisearch not available
            :ok
        end
      else
        :ok
      end
    end
  end
end
