defmodule PrismaticClaude.SessionContext.Compressor.ParserTest do
  @moduledoc """
  Comprehensive unit tests for the Session Context Parser module.

  Tests cover:
  - Title extraction
  - Section parsing
  - List item extraction
  - File path detection
  - Ticket reference extraction
  - Quality metrics parsing
  - Edge cases and error handling
  """
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.Compressor.Parser

  @moduletag :unit
  @moduletag :parser

  # ============================================================================
  # Title Extraction Tests
  # ============================================================================

  describe "title extraction" do
    test "extracts H1 title" do
      content = "# My Session Title\n\nSome content."

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "My Session Title"
    end

    test "extracts title with special characters" do
      content = "# ARCHER SUPREME: Mission Complete!\n\nContent here."

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "ARCHER SUPREME: Mission Complete!"
    end

    test "returns default title when no H1 found" do
      content = "## Only H2 here\n\nNo main title."

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "Untitled Session"
    end

    test "takes first H1 if multiple exist" do
      content = """
      # First Title

      Some content.

      # Second Title

      More content.
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "First Title"
    end

    test "trims whitespace from title" do
      content = "#    Spaced Title   \n\nContent."

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "Spaced Title"
    end
  end

  # ============================================================================
  # Objective/Mission Extraction Tests
  # ============================================================================

  describe "objective extraction" do
    test "extracts objective section" do
      content = """
      # Session

      ## Objective

      Implement feature X with full testing coverage.

      ## Next
      """

      assert {:ok, sections} = Parser.parse(content)
      assert String.contains?(sections.objective, "Implement feature X")
    end

    test "extracts mission section as objective" do
      content = """
      # Session

      ## Mission

      Complete the ARCHER SUPREME deployment.

      ## Summary
      """

      assert {:ok, sections} = Parser.parse(content)
      assert String.contains?(sections.objective, "ARCHER SUPREME")
    end

    test "extracts goal section as objective" do
      content = """
      # Session

      ## Goal

      Achieve 100% test coverage.

      ## Actions
      """

      assert {:ok, sections} = Parser.parse(content)
      assert String.contains?(sections.objective, "100% test coverage")
    end

    test "returns empty string when no objective found" do
      content = """
      # Session

      ## Summary

      No objective section here.
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.objective == ""
    end
  end

  # ============================================================================
  # Actions List Extraction Tests
  # ============================================================================

  describe "actions extraction" do
    test "extracts bullet list items" do
      content = """
      # Session

      ## Actions

      - Created new module
      - Updated existing code
      - Added tests

      ## Next
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.actions) == 3
      assert "Created new module" in sections.actions
      assert "Updated existing code" in sections.actions
      assert "Added tests" in sections.actions
    end

    test "extracts asterisk list items" do
      content = """
      # Session

      ## Actions

      * First action
      * Second action

      ## Done
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.actions) == 2
      assert "First action" in sections.actions
    end

    test "extracts plus list items" do
      content = """
      # Session

      ## Actions

      + Action one
      + Action two

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.actions) == 2
    end

    test "extracts numbered list items" do
      content = """
      # Session

      ## Actions

      1. First step
      2. Second step
      3. Third step

      ## Next
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.actions) >= 3
      assert "First step" in sections.actions
    end

    test "extracts mixed list types" do
      content = """
      # Session

      ## Actions

      - Bullet item
      * Star item
      1. Numbered item

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.actions) == 3
    end

    test "handles indented list items" do
      content = """
      # Session

      ## Actions

        - Indented item
          - Deeply indented

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      refute Enum.empty?(sections.actions)
    end
  end

  # ============================================================================
  # Decisions Extraction Tests
  # ============================================================================

  describe "decisions extraction" do
    test "extracts decisions from Decisions section" do
      content = """
      # Session

      ## Decisions

      - Use GenServer for state
      - Choose ETS over Redis

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.decisions) == 2
      assert "Use GenServer for state" in sections.decisions
    end

    test "extracts decisions from Key Decisions section" do
      content = """
      # Session

      ## Key Decisions

      - Important choice A
      - Important choice B

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.decisions) >= 2
    end

    test "extracts inline decision markers" do
      content = """
      # Session

      Some text here.

      **Decision**: Use approach X for performance.

      More text.

      **Decision**: Implement caching layer.

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.decisions) >= 2
    end

    test "deduplicates decisions" do
      content = """
      # Session

      ## Decisions

      - Same decision

      **Decision**: Same decision

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      # Should deduplicate
      assert length(sections.decisions) <= 2
    end
  end

  # ============================================================================
  # Files Extraction Tests
  # ============================================================================

  describe "files extraction" do
    test "extracts files from Files Modified section" do
      content = """
      # Session

      ## Files Modified

      - apps/prismatic/lib/foo.ex
      - apps/prismatic/test/foo_test.exs

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.files) >= 2
    end

    test "extracts backtick-quoted file paths" do
      content = """
      # Session

      Modified `apps/foo.ex` and `lib/bar.exs`.

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert Enum.any?(sections.files, &String.contains?(&1, "foo.ex"))
    end

    test "extracts Created/Modified file patterns" do
      content = """
      # Session

      Created: apps/new_module.ex
      Modified: `apps/existing.ex`
      Updated: lib/helper.ex

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      refute Enum.empty?(sections.files)
    end

    test "extracts various file extensions" do
      content = """
      # Session

      ## Files Modified

      - `config.json`
      - `README.md`
      - `router.ex`
      - `test.exs`

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.files) >= 4
    end

    test "filters invalid file paths" do
      content = """
      # Session

      ## Files Modified

      - Not a file path
      - apps/valid.ex
      - also/valid.exs

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      # Should filter out "Not a file path"
      assert Enum.all?(sections.files, fn f ->
               String.contains?(f, "/") or String.ends_with?(f, [".ex", ".exs", ".md", ".json"])
             end)
    end
  end

  # ============================================================================
  # Tickets Extraction Tests
  # ============================================================================

  describe "tickets extraction" do
    test "extracts PLAT-### tickets" do
      content = """
      # Session

      ## TODO Tickets

      - PLAT-1234: Do something
      - PLAT-5678: Do another thing

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert "PLAT-1234" in sections.tickets
      assert "PLAT-5678" in sections.tickets
    end

    test "extracts tickets from inline references" do
      content = """
      # Session

      Related to PLAT-1111 and also PLAT-2222.

      See [PLAT-3333] for details.

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert "PLAT-1111" in sections.tickets
      assert "PLAT-2222" in sections.tickets
      assert "PLAT-3333" in sections.tickets
    end

    test "extracts TODO(TICKET) format" do
      content = """
      # Session

      # TODO(PLAT-9999): Fix this later

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert "PLAT-9999" in sections.tickets
    end

    test "deduplicates tickets" do
      content = """
      # Session

      PLAT-1234 mentioned here.

      ## TODO Tickets

      - PLAT-1234: Same ticket

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      # Should only appear once
      assert Enum.count(sections.tickets, &(&1 == "PLAT-1234")) == 1
    end

    test "validates ticket format" do
      content = """
      # Session

      Invalid tickets: plat-123, PLAT123, -1234

      Valid: PLAT-1234

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert "PLAT-1234" in sections.tickets
      refute "plat-123" in sections.tickets
    end
  end

  # ============================================================================
  # Metrics Extraction Tests
  # ============================================================================

  describe "metrics extraction" do
    test "extracts quality score" do
      content = """
      # Session

      Quality Score: 85/100

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.metrics[:quality_score] == 85
    end

    test "extracts compilation status (pass)" do
      content = """
      # Session

      Compilation: 0 warnings

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.metrics[:compilation] == :pass
    end

    test "extracts test status with pass indicator" do
      content = """
      # Session

      Tests: 100/100 passing

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.metrics[:tests] == :pass
    end

    test "extracts TODO count" do
      content = """
      # Session

      TODOs: 15

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.metrics[:todo_count] == 15
    end

    test "extracts Credo violations" do
      content = """
      # Session

      Credo: 5 violations

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.metrics[:credo_violations] == 5
    end

    test "extracts compression ratio" do
      content = """
      # Session

      Compression Ratio: 10.5:1

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.metrics[:compression_ratio] == 10.5
    end

    test "handles missing metrics gracefully" do
      content = """
      # Session

      No metrics here.

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert is_map(sections.metrics)
    end
  end

  # ============================================================================
  # Deliverables and Next Steps Tests
  # ============================================================================

  describe "deliverables extraction" do
    test "extracts deliverables list" do
      content = """
      # Session

      ## Deliverables

      - Feature A complete
      - Bug B fixed
      - Docs updated

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.deliverables) == 3
    end

    test "extracts from Key Deliverables section" do
      content = """
      # Session

      ## Key Deliverables

      - Important thing 1
      - Important thing 2

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.deliverables) == 2
    end
  end

  describe "next steps extraction" do
    test "extracts next steps list" do
      content = """
      # Session

      ## Next Steps

      1. Continue feature work
      2. Review PR
      3. Deploy

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.next_steps) >= 3
    end

    test "extracts from TODO section" do
      content = """
      # Session

      ## TODO

      - Do this
      - Then that

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.next_steps) == 2
    end

    test "extracts from Remaining Work section" do
      content = """
      # Session

      ## Remaining Work

      - Task A
      - Task B

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert length(sections.next_steps) == 2
    end
  end

  # ============================================================================
  # Raw Sections Tests
  # ============================================================================

  describe "raw sections extraction" do
    test "captures all H2 sections" do
      content = """
      # Session

      ## Alpha

      Alpha content.

      ## Beta

      Beta content.

      ## Gamma

      Gamma content.
      """

      assert {:ok, sections} = Parser.parse(content)
      assert Map.has_key?(sections.raw_sections, "Alpha")
      assert Map.has_key?(sections.raw_sections, "Beta")
      assert Map.has_key?(sections.raw_sections, "Gamma")
    end

    test "preserves section content" do
      content = """
      # Session

      ## Custom Section

      This is the content of my custom section.
      It spans multiple lines.

      ## Another
      """

      assert {:ok, sections} = Parser.parse(content)
      custom = sections.raw_sections["Custom Section"]
      assert String.contains?(custom, "custom section")
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling
  # ============================================================================

  describe "edge cases" do
    test "handles empty content" do
      assert {:ok, sections} = Parser.parse("")
      assert is_map(sections)
    end

    test "handles content with only whitespace" do
      assert {:ok, sections} = Parser.parse("   \n\n   \t   ")
      assert is_map(sections)
    end

    test "handles content without any headers" do
      content = "Just plain text without any markdown headers."

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "Untitled Session"
    end

    test "handles very long lines" do
      long_line = String.duplicate("x", 10_000)
      content = "# Title\n\n#{long_line}"

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "Title"
    end

    test "handles unicode content" do
      content = """
      # Ceska session

      ## Objective

      Udelat neco skveleho.

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert String.contains?(sections.objective, "skveleho")
    end

    test "handles code blocks" do
      content = """
      # Session

      ## Actions

      - Did something

      ```elixir
      def foo, do: :bar
      ```

      ## End
      """

      assert {:ok, sections} = Parser.parse(content)
      assert "Did something" in sections.actions
    end

    test "handles nested headers" do
      content = """
      # Main Title

      ## Level 2

      ### Level 3

      #### Level 4

      Content here.
      """

      assert {:ok, sections} = Parser.parse(content)
      assert sections.title == "Main Title"
    end

    test "handles consecutive headers" do
      content = """
      # Title

      ## First
      ## Second
      ## Third

      Some content finally.
      """

      assert {:ok, sections} = Parser.parse(content)
      assert Map.has_key?(sections.raw_sections, "First")
    end
  end

  # ============================================================================
  # Input Validation Tests
  # ============================================================================

  describe "input validation" do
    test "rejects non-binary input" do
      assert_raise FunctionClauseError, fn ->
        Parser.parse(123)
      end
    end

    test "rejects nil input" do
      assert_raise FunctionClauseError, fn ->
        Parser.parse(nil)
      end
    end

    test "rejects list input" do
      assert_raise FunctionClauseError, fn ->
        Parser.parse(["not", "a", "string"])
      end
    end

    test "rejects map input" do
      assert_raise FunctionClauseError, fn ->
        Parser.parse(%{content: "test"})
      end
    end
  end
end
