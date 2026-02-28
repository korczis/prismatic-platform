defmodule Mix.Tasks.Promo.GlossaryDataTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Promo.GlossaryData

  @moduletag :promo

  describe "extract_frontmatter/1" do
    test "extracts title and description from TOML frontmatter" do
      content = """
      +++
      title = "Actor Model"
      description = "Concurrent computation model where actors are the universal primitives."
      weight = 40
      +++

      ## Definition
      The actor model is a mathematical model.
      """

      assert {:ok, "Actor Model",
              "Concurrent computation model where actors are the universal primitives.", _body} =
               GlossaryData.extract_frontmatter(content)
    end

    test "handles empty description" do
      content = """
      +++
      title = "Some Term"
      description = ""
      weight = 30
      +++

      First paragraph of body.
      """

      assert {:ok, "Some Term", "", _body} = GlossaryData.extract_frontmatter(content)
    end

    test "handles missing description field" do
      content = """
      +++
      title = "No Desc Term"
      weight = 30
      +++

      Body text here.
      """

      assert {:ok, "No Desc Term", "", _body} = GlossaryData.extract_frontmatter(content)
    end

    test "returns error for invalid frontmatter" do
      assert :error = GlossaryData.extract_frontmatter("No frontmatter here")
    end

    test "handles description with escaped quotes" do
      content = """
      +++
      title = "Test Term"
      description = "A term with special chars and -- dashes."
      +++

      Body.
      """

      assert {:ok, "Test Term", "A term with special chars and -- dashes.", _} =
               GlossaryData.extract_frontmatter(content)
    end

    test "handles multiline frontmatter with extra fields" do
      content = """
      +++
      title = "Complex Term"
      description = "Short desc."
      weight = 40

      [extra]
      category = "test"
      tags = ["a", "b"]
      +++

      Body content.
      """

      assert {:ok, "Complex Term", "Short desc.", _} =
               GlossaryData.extract_frontmatter(content)
    end
  end

  describe "extract_toml_value/2" do
    test "extracts simple string value" do
      fm = ~s(title = "Hello World"\ndescription = "A description")
      assert "Hello World" == GlossaryData.extract_toml_value(fm, "title")
      assert "A description" == GlossaryData.extract_toml_value(fm, "description")
    end

    test "returns empty string for missing key" do
      assert "" == GlossaryData.extract_toml_value("title = \"Hi\"", "description")
    end

    test "handles values with special characters" do
      fm = "title = \"ACID Atomicity Consistency Isolation Durability\""

      assert "ACID Atomicity Consistency Isolation Durability" ==
               GlossaryData.extract_toml_value(fm, "title")
    end

    test "handles values with dashes" do
      fm = ~s(description = "Actor model -- universal primitives.")

      assert "Actor model -- universal primitives." ==
               GlossaryData.extract_toml_value(fm, "description")
    end
  end

  describe "extract_first_paragraph/1" do
    test "extracts first non-heading paragraph" do
      body = """

      ## Section Header

      This is the first paragraph with some text.

      This is the second paragraph.
      """

      assert "This is the first paragraph with some text." ==
               GlossaryData.extract_first_paragraph(body)
    end

    test "strips markdown links" do
      body = """

      ## Header

      The [actor model](@/glossary/actor-model.md) is a computation model.
      """

      assert "The actor model is a computation model." ==
               GlossaryData.extract_first_paragraph(body)
    end

    test "strips bold and italic markers" do
      body = """

      ## Header

      The **actor model** is an *important* concept.
      """

      assert "The actor model is an important concept." ==
               GlossaryData.extract_first_paragraph(body)
    end

    test "skips code blocks" do
      body = """

      ```elixir
      defmodule Foo do
      end
      ```

      Actual paragraph here.
      """

      assert "Actual paragraph here." == GlossaryData.extract_first_paragraph(body)
    end

    test "returns empty string for empty body" do
      assert "" == GlossaryData.extract_first_paragraph("")
    end

    test "skips horizontal rules" do
      body = """

      ---

      Real paragraph.
      """

      assert "Real paragraph." == GlossaryData.extract_first_paragraph(body)
    end
  end

  describe "truncate/2" do
    test "returns string unchanged if within limit" do
      assert "short" == GlossaryData.truncate("short", 200)
    end

    test "truncates long strings with ellipsis" do
      long = String.duplicate("a", 250)
      result = GlossaryData.truncate(long, 200)
      assert String.length(result) == 203
      assert String.ends_with?(result, "...")
    end

    test "handles empty string" do
      assert "" == GlossaryData.truncate("", 200)
    end

    test "handles exact boundary" do
      exact = String.duplicate("a", 200)
      assert exact == GlossaryData.truncate(exact, 200)
    end
  end

  describe "escape_js/1" do
    test "escapes single quotes" do
      assert "it\\'s a test" == GlossaryData.escape_js("it's a test")
    end

    test "escapes backslashes" do
      assert "path\\\\to\\\\thing" == GlossaryData.escape_js("path\\to\\thing")
    end

    test "replaces newlines with spaces" do
      assert "line one line two" == GlossaryData.escape_js("line one\nline two")
    end

    test "removes carriage returns" do
      assert "line one" == GlossaryData.escape_js("line one\r")
    end

    test "handles combined escaping" do
      assert "it\\'s a\\\\b line" == GlossaryData.escape_js("it's a\\b\nline")
    end
  end

  describe "generate_js/1" do
    test "generates valid JavaScript object" do
      entries = [
        {"actor-model", %{title: "Actor Model", description: "A computation model."}},
        {"elixir", %{title: "Elixir", description: "A functional language."}}
      ]

      js = GlossaryData.generate_js(entries)
      assert String.starts_with?(js, "window.__GLOSSARY_DATA__ = {\n")
      assert String.ends_with?(js, "\n};\n")
      assert js =~ "'actor-model': { title: 'Actor Model', description: 'A computation model.' }"
      assert js =~ "'elixir': { title: 'Elixir', description: 'A functional language.' }"
    end

    test "handles empty entries list" do
      js = GlossaryData.generate_js([])
      assert js == "window.__GLOSSARY_DATA__ = {\n\n};\n"
    end

    test "escapes special characters in output" do
      entries = [
        {"test", %{title: "It's a Test", description: "Has 'quotes' and \\backslash"}}
      ]

      js = GlossaryData.generate_js(entries)
      assert js =~ "It\\'s a Test"
      assert js =~ "Has \\'quotes\\' and \\\\backslash"
    end
  end

  describe "parse_glossary_file/1" do
    setup do
      tmp_dir = System.tmp_dir!()
      test_dir = Path.join(tmp_dir, "glossary_test_#{System.unique_integer([:positive])}")
      File.mkdir_p!(test_dir)
      on_exit(fn -> File.rm_rf!(test_dir) end)
      {:ok, dir: test_dir}
    end

    test "parses file with full frontmatter", %{dir: dir} do
      path = Path.join(dir, "test-term.md")

      File.write!(path, """
      +++
      title = "Test Term"
      description = "A test description for the term."
      weight = 30
      +++

      ## Overview
      Body content here.
      """)

      assert {"test-term", %{title: "Test Term", description: "A test description for the term."}} =
               GlossaryData.parse_glossary_file(path)
    end

    test "falls back to first paragraph when description is empty", %{dir: dir} do
      path = Path.join(dir, "no-desc.md")

      File.write!(path, """
      +++
      title = "No Description"
      description = ""
      weight = 30
      +++

      ## Overview

      This is the first paragraph that should be used as fallback.

      Second paragraph.
      """)

      {slug, data} = GlossaryData.parse_glossary_file(path)
      assert slug == "no-desc"
      assert data.title == "No Description"
      assert data.description == "This is the first paragraph that should be used as fallback."
    end

    test "falls back to first paragraph when description is missing", %{dir: dir} do
      path = Path.join(dir, "missing-desc.md")

      File.write!(path, """
      +++
      title = "Missing Description"
      weight = 30
      +++

      ## Overview

      Fallback paragraph content here.
      """)

      {_slug, data} = GlossaryData.parse_glossary_file(path)
      assert data.description == "Fallback paragraph content here."
    end

    test "returns nil for invalid file", %{dir: dir} do
      path = Path.join(dir, "invalid.md")
      File.write!(path, "No frontmatter at all")
      assert nil == GlossaryData.parse_glossary_file(path)
    end
  end

  describe "parse_glossary_dir/1" do
    setup do
      tmp_dir = System.tmp_dir!()
      test_dir = Path.join(tmp_dir, "glossary_dir_test_#{System.unique_integer([:positive])}")
      File.mkdir_p!(test_dir)
      on_exit(fn -> File.rm_rf!(test_dir) end)
      {:ok, dir: test_dir}
    end

    test "parses all markdown files in directory", %{dir: dir} do
      File.write!(Path.join(dir, "alpha.md"), """
      +++
      title = "Alpha"
      description = "First entry."
      +++
      Body.
      """)

      File.write!(Path.join(dir, "beta.md"), """
      +++
      title = "Beta"
      description = "Second entry."
      +++
      Body.
      """)

      entries = GlossaryData.parse_glossary_dir(dir)
      assert length(entries) == 2
      assert [{"alpha", %{title: "Alpha"}}, {"beta", %{title: "Beta"}}] = entries
    end

    test "excludes _index.md", %{dir: dir} do
      File.write!(Path.join(dir, "_index.md"), """
      +++
      title = "Index"
      description = "Should be excluded."
      +++
      """)

      File.write!(Path.join(dir, "term.md"), """
      +++
      title = "Term"
      description = "Should be included."
      +++
      Body.
      """)

      entries = GlossaryData.parse_glossary_dir(dir)
      assert length(entries) == 1
      assert [{"term", _}] = entries
    end

    test "sorts entries alphabetically", %{dir: dir} do
      for name <- ["zebra", "alpha", "middle"] do
        File.write!(Path.join(dir, "#{name}.md"), """
        +++
        title = "#{String.capitalize(name)}"
        description = "Entry for #{name}."
        +++
        Body.
        """)
      end

      entries = GlossaryData.parse_glossary_dir(dir)
      slugs = Enum.map(entries, fn {slug, _} -> slug end)
      assert slugs == ["alpha", "middle", "zebra"]
    end

    test "skips invalid files gracefully", %{dir: dir} do
      File.write!(Path.join(dir, "valid.md"), """
      +++
      title = "Valid"
      description = "Good entry."
      +++
      Body.
      """)

      File.write!(Path.join(dir, "invalid.md"), "No frontmatter")

      entries = GlossaryData.parse_glossary_dir(dir)
      assert length(entries) == 1
      assert [{"valid", _}] = entries
    end

    test "returns empty list for empty directory", %{dir: dir} do
      assert [] == GlossaryData.parse_glossary_dir(dir)
    end
  end

  describe "integration: actual glossary directory" do
    @tag :integration
    test "parses real glossary files from promo site" do
      glossary_dir = Path.join(File.cwd!(), "sites/promo/content/glossary")

      if File.dir?(glossary_dir) do
        entries = GlossaryData.parse_glossary_dir(glossary_dir)

        assert length(entries) > 500,
               "Expected 500+ glossary entries, got #{length(entries)}"

        with_desc = Enum.count(entries, fn {_, data} -> data.description != "" end)

        assert with_desc > 550,
               "Expected 550+ entries with descriptions, got #{with_desc}"

        Enum.each(entries, fn {slug, data} ->
          assert data.title != "",
                 "Entry #{slug} has empty title"

          assert is_binary(data.description),
                 "Entry #{slug} description is not a string"
        end)

        js = GlossaryData.generate_js(entries)
        assert String.starts_with?(js, "window.__GLOSSARY_DATA__")
        assert String.contains?(js, "'elixir':")
        assert String.contains?(js, "'actor-model':")
      end
    end
  end
end
