defmodule Mix.Tasks.Glossary.ExportTest do
  @moduledoc """
  Tests for mix glossary.export task.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Glossary.GlossaryIndexer

  describe "parse_glossary_directory/1 (public API used by export)" do
    setup do
      tmp_dir =
        Path.join(System.tmp_dir!(), "glossary_export_test_#{System.unique_integer([:positive])}")

      File.mkdir_p!(tmp_dir)
      on_exit(fn -> File.rm_rf!(tmp_dir) end)
      {:ok, tmp_dir: tmp_dir}
    end

    test "produces valid JSON-encodable maps", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "test-term.md"), """
      +++
      title = "Test Term"

      [extra]
      description = "A test term for export"
      category = "testing"
      tags = ["test", "export"]
      +++
      Content body here.
      """)

      {:ok, terms} = GlossaryIndexer.parse_glossary_directory(tmp_dir)

      assert length(terms) == 1
      assert {:ok, _json} = Jason.encode(terms)
    end

    test "exported terms have expected schema fields", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "schema-check.md"), """
      +++
      title = "Schema Check"

      [extra]
      description = "Verifying schema"
      category = "test"
      domain = "testing"
      complexity = "beginner"
      tags = ["schema"]
      +++
      Body content.
      """)

      {:ok, [term]} = GlossaryIndexer.parse_glossary_directory(tmp_dir)

      assert term["id"] == "schema-check"
      assert term["title"] == "Schema Check"
      assert term["description"] == "Verifying schema"
      assert term["category"] == "test"
      assert term["domain"] == "testing"
      assert term["complexity"] == "beginner"
      assert term["tags"] == ["schema"]
      assert is_binary(term["content"])
      assert is_integer(term["content_length"])
      assert is_binary(term["indexed_at"])
    end

    test "handles multiple files correctly", %{tmp_dir: tmp_dir} do
      for name <- ["alpha", "beta", "gamma"] do
        File.write!(Path.join(tmp_dir, "#{name}.md"), """
        +++
        title = "#{name}"

        [extra]
        description = "Term #{name}"
        +++
        Content for #{name}.
        """)
      end

      {:ok, terms} = GlossaryIndexer.parse_glossary_directory(tmp_dir)

      assert length(terms) == 3
      ids = Enum.map(terms, & &1["id"]) |> Enum.sort()
      assert ids == ["alpha", "beta", "gamma"]
    end

    test "returns empty list for empty directory", %{tmp_dir: tmp_dir} do
      {:ok, terms} = GlossaryIndexer.parse_glossary_directory(tmp_dir)
      assert terms == []
    end

    test "returns empty list for nonexistent directory" do
      {:ok, terms} = GlossaryIndexer.parse_glossary_directory("/nonexistent/dir")
      assert terms == []
    end
  end

  describe "bundled JSON format" do
    setup do
      tmp_dir =
        Path.join(System.tmp_dir!(), "glossary_json_test_#{System.unique_integer([:positive])}")

      File.mkdir_p!(tmp_dir)
      on_exit(fn -> File.rm_rf!(tmp_dir) end)
      {:ok, tmp_dir: tmp_dir}
    end

    test "terms can be round-tripped through JSON encode/decode", %{tmp_dir: tmp_dir} do
      File.write!(Path.join(tmp_dir, "roundtrip.md"), """
      +++
      title = "Roundtrip Test"
      weight = 42

      [extra]
      description = "Testing JSON roundtrip"
      tags = ["json", "roundtrip"]
      beam_related = true
      security_relevant = false
      +++
      Some content here.
      """)

      {:ok, [term]} = GlossaryIndexer.parse_glossary_directory(tmp_dir)

      json = Jason.encode!(term)
      decoded = Jason.decode!(json)

      assert decoded["id"] == term["id"]
      assert decoded["title"] == term["title"]
      assert decoded["description"] == term["description"]
      assert decoded["tags"] == term["tags"]
      assert decoded["weight"] == term["weight"]
      assert decoded["beam_related"] == term["beam_related"]
    end
  end
end
