defmodule AIAD.MergeStrategyTest do
  use ExUnit.Case, async: true
  doctest AIAD.MergeStrategy

  alias AIAD.MergeStrategy

  describe "overwrite/2" do
    test "returns incoming content, ignores existing" do
      existing = "OLD CONTENT"
      incoming = "NEW CONTENT"

      assert {:ok, result} = MergeStrategy.overwrite(existing, incoming)
      assert result == incoming
    end

    test "works with empty strings" do
      assert {:ok, ""} = MergeStrategy.overwrite("existing", "")
      assert {:ok, "new"} = MergeStrategy.overwrite("", "new")
    end

    test "works with multiline content" do
      existing = "Line 1\nLine 2\nLine 3"
      incoming = "New Line 1\nNew Line 2"

      assert {:ok, result} = MergeStrategy.overwrite(existing, incoming)
      assert result == incoming
    end
  end

  describe "preserve/2" do
    test "returns existing content, ignores incoming" do
      existing = "OLD CONTENT"
      incoming = "NEW CONTENT"

      assert {:ok, result} = MergeStrategy.preserve(existing, incoming)
      assert result == existing
    end

    test "works with empty strings" do
      assert {:ok, "existing"} = MergeStrategy.preserve("existing", "")
      assert {:ok, ""} = MergeStrategy.preserve("", "new")
    end
  end

  describe "merge_sections/2" do
    test "merges sections from both documents" do
      existing = """
      # Header 1

      Existing content 1

      ## Section A

      Existing section A

      ## Section B

      Existing section B
      """

      incoming = """
      # Header 1

      New content 1

      ## Section A

      New section A

      ## Section C

      New section C
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      # Should have Header 1, Section A (updated), Section B (preserved), Section C (new)
      assert merged =~ "# Header 1"
      assert merged =~ "New content 1"
      assert merged =~ "## Section A"
      assert merged =~ "New section A"
      assert merged =~ "## Section B"
      assert merged =~ "Existing section B"
      assert merged =~ "## Section C"
      assert merged =~ "New section C"
    end

    test "preserves existing sections not in incoming" do
      existing = """
      ## Overview

      Existing overview

      ## Architecture

      Existing architecture

      ## Implementation

      Existing implementation
      """

      incoming = """
      ## Overview

      New overview
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      # Overview updated, Architecture and Implementation preserved
      assert merged =~ "New overview"
      assert merged =~ "## Architecture"
      assert merged =~ "Existing architecture"
      assert merged =~ "## Implementation"
      assert merged =~ "Existing implementation"
    end

    test "adds new sections from incoming" do
      existing = """
      ## Section 1

      Content 1
      """

      incoming = """
      ## Section 1

      Updated content 1

      ## Section 2

      New content 2

      ## Section 3

      New content 3
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      assert merged =~ "Updated content 1"
      assert merged =~ "## Section 2"
      assert merged =~ "New content 2"
      assert merged =~ "## Section 3"
      assert merged =~ "New content 3"
    end

    test "handles different header levels" do
      existing = """
      # Level 1

      L1 content

      ## Level 2

      L2 content

      ### Level 3

      L3 content
      """

      incoming = """
      # Level 1

      New L1

      ## Level 2

      New L2

      #### Level 4

      New L4
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      assert merged =~ "# Level 1"
      assert merged =~ "New L1"
      assert merged =~ "## Level 2"
      assert merged =~ "New L2"
      assert merged =~ "### Level 3"
      assert merged =~ "L3 content"
      assert merged =~ "#### Level 4"
      assert merged =~ "New L4"
    end

    test "handles preamble (content before first header)" do
      existing = """
      This is preamble content.

      ## First Section

      Section content
      """

      incoming = """
      New preamble content.

      ## First Section

      New section content
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      assert merged =~ "New preamble content"
      assert merged =~ "## First Section"
      assert merged =~ "New section content"
    end

    test "handles empty incoming (all sections preserved)" do
      existing = """
      ## Section 1

      Content 1

      ## Section 2

      Content 2
      """

      incoming = ""

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      # All existing sections preserved
      assert merged =~ "## Section 1"
      assert merged =~ "Content 1"
      assert merged =~ "## Section 2"
      assert merged =~ "Content 2"
    end

    test "handles empty existing (all incoming sections added)" do
      existing = ""

      incoming = """
      ## Section 1

      Content 1

      ## Section 2

      Content 2
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      # All incoming sections added
      assert merged =~ "## Section 1"
      assert merged =~ "Content 1"
      assert merged =~ "## Section 2"
      assert merged =~ "Content 2"
    end

    test "real-world CLAUDE.md merge example" do
      existing = """
      # CLAUDE.md - My Project

      ## Overview

      This is my existing project with custom configuration.

      ## Architecture

      My custom architecture details.

      ## Custom Section

      This is specific to my project and should be preserved.
      """

      incoming = """
      # CLAUDE.md - My Project

      ## Overview

      Generated overview from AIAD injection.

      ## Architecture

      Standard AIAD architecture template.

      ## Development Workflow

      New section added by AIAD.
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      # Incoming sections updated
      assert merged =~ "Generated overview from AIAD injection"
      assert merged =~ "Standard AIAD architecture template"

      # Custom section preserved
      assert merged =~ "## Custom Section"
      assert merged =~ "This is specific to my project and should be preserved"

      # New section added
      assert merged =~ "## Development Workflow"
      assert merged =~ "New section added by AIAD"
    end
  end

  describe "interactive/3" do
    test "calls resolver function with existing and incoming" do
      existing = "EXISTING"
      incoming = "INCOMING"

      resolver = fn ex, inc ->
        assert ex == existing
        assert inc == incoming
        {:ok, "RESOLVED"}
      end

      assert {:ok, "RESOLVED"} = MergeStrategy.interactive(existing, incoming, resolver)
    end

    test "returns resolver result" do
      resolver = fn _existing, incoming ->
        {:ok, String.upcase(incoming)}
      end

      assert {:ok, "UPPERCASE"} = MergeStrategy.interactive("old", "uppercase", resolver)
    end

    test "propagates resolver errors" do
      resolver = fn _existing, _incoming ->
        {:error, :resolver_failed}
      end

      assert {:error, :resolver_failed} = MergeStrategy.interactive("old", "new", resolver)
    end

    test "custom conflict resolution logic" do
      # Resolver that picks longer content
      resolver = fn existing, incoming ->
        result =
          if byte_size(existing) > byte_size(incoming) do
            existing
          else
            incoming
          end

        {:ok, result}
      end

      assert {:ok, "longer content"} =
               MergeStrategy.interactive("short", "longer content", resolver)

      assert {:ok, "longer content"} =
               MergeStrategy.interactive("longer content", "short", resolver)
    end
  end

  describe "detect_conflict/2" do
    test "returns :no_conflict for identical content" do
      content = "SAME CONTENT"

      assert :no_conflict = MergeStrategy.detect_conflict(content, content)
    end

    test "returns {:conflict, details} for different content" do
      existing = "OLD CONTENT"
      incoming = "NEW CONTENT"

      assert {:conflict, details} = MergeStrategy.detect_conflict(existing, incoming)

      assert details.existing_size == byte_size(existing)
      assert details.incoming_size == byte_size(incoming)
      assert details.existing_lines == 1
      assert details.incoming_lines == 1
    end

    test "calculates line counts correctly" do
      existing = "Line 1\nLine 2\nLine 3"
      incoming = "Line 1\nLine 2"

      assert {:conflict, details} = MergeStrategy.detect_conflict(existing, incoming)

      assert details.existing_lines == 3
      assert details.incoming_lines == 2
    end

    test "handles empty strings" do
      assert {:conflict, details} = MergeStrategy.detect_conflict("", "content")
      assert details.existing_size == 0
      assert details.incoming_size == 7

      assert {:conflict, details} = MergeStrategy.detect_conflict("content", "")
      assert details.existing_size == 7
      assert details.incoming_size == 0
    end
  end

  describe "section parsing edge cases" do
    test "handles consecutive headers without content" do
      markdown = """
      ## Header 1

      ## Header 2

      ## Header 3

      Content 3
      """

      {:ok, merged} = MergeStrategy.merge_sections(markdown, "")

      assert merged =~ "## Header 1"
      assert merged =~ "## Header 2"
      assert merged =~ "## Header 3"
      assert merged =~ "Content 3"
    end

    test "handles headers with special characters" do
      existing = """
      ## Section with-dashes

      Content

      ## Section (with parens)

      Content

      ## Section: with colon

      Content
      """

      incoming = """
      ## Section with-dashes

      New content
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      assert merged =~ "New content"
      assert merged =~ "## Section (with parens)"
      assert merged =~ "## Section: with colon"
    end

    test "handles nested code blocks in sections" do
      existing = """
      ## Code Example

      Here is some code:

      ```elixir
      defmodule Test do
        def hello, do: :world
      end
      ```

      More text.
      """

      incoming = """
      ## Code Example

      New code example:

      ```elixir
      defmodule NewTest do
        def hello, do: :new_world
      end
      ```
      """

      {:ok, merged} = MergeStrategy.merge_sections(existing, incoming)

      assert merged =~ "New code example"
      assert merged =~ "NewTest"
      assert merged =~ ":new_world"
    end
  end

  describe "integration: strategy comparison" do
    test "all four strategies produce different results for same input" do
      existing = """
      ## Section 1

      Existing content 1

      ## Section 2

      Existing content 2
      """

      incoming = """
      ## Section 1

      New content 1

      ## Section 3

      New content 3
      """

      # Overwrite: returns incoming only
      {:ok, overwrite_result} = MergeStrategy.overwrite(existing, incoming)
      assert overwrite_result == incoming

      # Preserve: returns existing only
      {:ok, preserve_result} = MergeStrategy.preserve(existing, incoming)
      assert preserve_result == existing

      # Merge sections: intelligent merge
      {:ok, merge_result} = MergeStrategy.merge_sections(existing, incoming)
      assert merge_result =~ "New content 1"
      assert merge_result =~ "Existing content 2"
      assert merge_result =~ "New content 3"

      # Interactive: custom logic
      resolver = fn _ex, inc -> {:ok, String.upcase(inc)} end
      {:ok, interactive_result} = MergeStrategy.interactive(existing, incoming, resolver)
      assert interactive_result == String.upcase(incoming)

      # All different
      assert overwrite_result != preserve_result
      assert overwrite_result != merge_result
      assert preserve_result != merge_result
      assert merge_result != interactive_result
    end
  end
end
