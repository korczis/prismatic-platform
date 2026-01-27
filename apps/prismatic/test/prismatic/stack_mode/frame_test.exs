defmodule Prismatic.StackMode.FrameTest do
  @moduledoc """
  Comprehensive tests for Prismatic.StackMode.Frame struct.

  Tests cover:
  - Frame creation with valid parameters
  - Frame creation with invalid parameters (edge cases)
  - Checkpoint tag management
  - Immutability contract verification
  - Output formatting functions

  ## Test Coverage Target: 100%
  """

  use ExUnit.Case, async: true

  alias Prismatic.StackMode.Frame

  # ============================================================================
  # Frame Creation - Valid Cases
  # ============================================================================

  describe "new/4 with valid parameters" do
    test "creates frame with minimal required fields" do
      assert {:ok, frame} = Frame.new(0, "User query", "Assistant response")

      assert frame.frame_id == 0
      assert frame.user_summary == "User query"
      assert frame.assistant_summary == "Assistant response"
      assert frame.assumptions == []
      assert frame.decisions == []
      assert frame.bifurcation_markers == []
      assert frame.checkpoint_tags == []
      assert %DateTime{} = frame.created_at
    end

    test "creates frame with all optional fields" do
      opts = [
        assumptions: ["Assumption 1", "Assumption 2"],
        decisions: ["Decision 1"],
        bifurcation_markers: ["BIFURCATION: test"]
      ]

      assert {:ok, frame} = Frame.new(5, "Query", "Response", opts)

      assert frame.frame_id == 5
      assert frame.assumptions == ["Assumption 1", "Assumption 2"]
      assert frame.decisions == ["Decision 1"]
      assert frame.bifurcation_markers == ["BIFURCATION: test"]
    end

    test "creates frame with empty optional lists" do
      opts = [
        assumptions: [],
        decisions: [],
        bifurcation_markers: []
      ]

      assert {:ok, frame} = Frame.new(0, "Q", "R", opts)
      assert frame.assumptions == []
      assert frame.decisions == []
      assert frame.bifurcation_markers == []
    end

    test "creates frame with frame_id 0" do
      assert {:ok, frame} = Frame.new(0, "First frame", "First response")
      assert frame.frame_id == 0
    end

    test "creates frame with large frame_id" do
      assert {:ok, frame} = Frame.new(999_999, "Large ID", "Response")
      assert frame.frame_id == 999_999
    end

    test "creates frame with unicode content" do
      assert {:ok, frame} = Frame.new(0, "Uživatel se zeptal", "Odpověď s 日本語")
      assert frame.user_summary == "Uživatel se zeptal"
      assert frame.assistant_summary == "Odpověď s 日本語"
    end

    test "creates frame with multiline summaries" do
      user = "Line 1\nLine 2"
      assistant = "Response line 1\nResponse line 2\nResponse line 3"

      assert {:ok, frame} = Frame.new(0, user, assistant)
      assert frame.user_summary == user
      assert frame.assistant_summary == assistant
    end

    test "created_at is set to current time" do
      before = DateTime.utc_now()
      {:ok, frame} = Frame.new(0, "Q", "R")
      after_time = DateTime.utc_now()

      assert DateTime.compare(frame.created_at, before) in [:gt, :eq]
      assert DateTime.compare(frame.created_at, after_time) in [:lt, :eq]
    end
  end

  # ============================================================================
  # Frame Creation - Invalid Cases
  # ============================================================================

  describe "new/4 with invalid parameters" do
    test "rejects negative frame_id" do
      assert {:error, :invalid_frame_id} = Frame.new(-1, "Q", "R")
      assert {:error, :invalid_frame_id} = Frame.new(-100, "Q", "R")
    end

    test "rejects non-integer frame_id" do
      assert {:error, :invalid_frame_id} = Frame.new("0", "Q", "R")
      assert {:error, :invalid_frame_id} = Frame.new(1.5, "Q", "R")
      assert {:error, :invalid_frame_id} = Frame.new(nil, "Q", "R")
      assert {:error, :invalid_frame_id} = Frame.new(:zero, "Q", "R")
    end

    test "rejects empty user_summary" do
      assert {:error, :invalid_user_summary} = Frame.new(0, "", "R")
    end

    test "rejects non-string user_summary" do
      assert {:error, :invalid_user_summary} = Frame.new(0, nil, "R")
      assert {:error, :invalid_user_summary} = Frame.new(0, 123, "R")
      assert {:error, :invalid_user_summary} = Frame.new(0, [:list], "R")
    end

    test "rejects empty assistant_summary" do
      assert {:error, :invalid_assistant_summary} = Frame.new(0, "Q", "")
    end

    test "rejects non-string assistant_summary" do
      assert {:error, :invalid_assistant_summary} = Frame.new(0, "Q", nil)
      assert {:error, :invalid_assistant_summary} = Frame.new(0, "Q", 456)
      assert {:error, :invalid_assistant_summary} = Frame.new(0, "Q", %{})
    end

    test "rejects non-list assumptions" do
      assert {:error, :invalid_assumptions} = Frame.new(0, "Q", "R", assumptions: "not a list")
      assert {:error, :invalid_assumptions} = Frame.new(0, "Q", "R", assumptions: 123)
    end

    test "rejects assumptions with non-string elements" do
      assert {:error, :invalid_assumptions} = Frame.new(0, "Q", "R", assumptions: [1, 2, 3])
      assert {:error, :invalid_assumptions} = Frame.new(0, "Q", "R", assumptions: ["valid", 123])
    end

    test "rejects non-list decisions" do
      assert {:error, :invalid_decisions} = Frame.new(0, "Q", "R", decisions: "not a list")
    end

    test "rejects decisions with non-string elements" do
      assert {:error, :invalid_decisions} = Frame.new(0, "Q", "R", decisions: [:atom])
    end

    test "rejects non-list bifurcation_markers" do
      assert {:error, :invalid_bifurcation_markers} =
               Frame.new(0, "Q", "R", bifurcation_markers: "string")
    end

    test "rejects bifurcation_markers with non-string elements" do
      assert {:error, :invalid_bifurcation_markers} =
               Frame.new(0, "Q", "R", bifurcation_markers: [nil])
    end
  end

  # ============================================================================
  # new!/4 - Bang version
  # ============================================================================

  describe "new!/4" do
    test "returns frame on success" do
      frame = Frame.new!(0, "Query", "Response")
      assert %Frame{} = frame
      assert frame.frame_id == 0
    end

    test "raises ArgumentError on invalid frame_id" do
      assert_raise ArgumentError, "invalid_frame_id", fn ->
        Frame.new!(-1, "Q", "R")
      end
    end

    test "raises ArgumentError on invalid user_summary" do
      assert_raise ArgumentError, "invalid_user_summary", fn ->
        Frame.new!(0, "", "R")
      end
    end

    test "raises ArgumentError on invalid assistant_summary" do
      assert_raise ArgumentError, "invalid_assistant_summary", fn ->
        Frame.new!(0, "Q", "")
      end
    end

    test "raises ArgumentError on invalid assumptions" do
      assert_raise ArgumentError, "invalid_assumptions", fn ->
        Frame.new!(0, "Q", "R", assumptions: [123])
      end
    end
  end

  # ============================================================================
  # Checkpoint Tag Management
  # ============================================================================

  describe "add_checkpoint_tag/2" do
    test "adds tag to empty checkpoint_tags" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      assert {:ok, tagged} = Frame.add_checkpoint_tag(frame, "milestone-1")
      assert "milestone-1" in tagged.checkpoint_tags
    end

    test "adds multiple tags" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      {:ok, frame} = Frame.add_checkpoint_tag(frame, "tag-1")
      {:ok, frame} = Frame.add_checkpoint_tag(frame, "tag-2")

      assert "tag-1" in frame.checkpoint_tags
      assert "tag-2" in frame.checkpoint_tags
    end

    test "rejects duplicate tag" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      {:ok, tagged} = Frame.add_checkpoint_tag(frame, "duplicate")
      assert {:error, :tag_exists} = Frame.add_checkpoint_tag(tagged, "duplicate")
    end

    test "rejects empty tag" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      assert {:error, :invalid_tag} = Frame.add_checkpoint_tag(frame, "")
    end

    test "rejects non-string tag" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      assert {:error, :invalid_tag} = Frame.add_checkpoint_tag(frame, nil)
      assert {:error, :invalid_tag} = Frame.add_checkpoint_tag(frame, 123)
      assert {:error, :invalid_tag} = Frame.add_checkpoint_tag(frame, :atom)
    end

    test "preserves other frame fields" do
      {:ok, frame} = Frame.new(0, "Query", "Response", assumptions: ["A1"])
      {:ok, tagged} = Frame.add_checkpoint_tag(frame, "test")

      assert tagged.frame_id == 0
      assert tagged.user_summary == "Query"
      assert tagged.assistant_summary == "Response"
      assert tagged.assumptions == ["A1"]
    end
  end

  describe "has_checkpoint_tag?/2" do
    test "returns true for existing tag" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      {:ok, tagged} = Frame.add_checkpoint_tag(frame, "exists")
      assert Frame.has_checkpoint_tag?(tagged, "exists")
    end

    test "returns false for non-existing tag" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      refute Frame.has_checkpoint_tag?(frame, "nonexistent")
    end

    test "returns false for empty checkpoint_tags" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      refute Frame.has_checkpoint_tag?(frame, "any")
    end
  end

  # ============================================================================
  # Immutability Contract
  # ============================================================================

  describe "immutable?/1" do
    test "always returns true" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      assert Frame.immutable?(frame) == true
    end

    test "returns true for frames with all fields" do
      {:ok, frame} =
        Frame.new(0, "Q", "R",
          assumptions: ["A"],
          decisions: ["D"],
          bifurcation_markers: ["B"]
        )

      assert Frame.immutable?(frame) == true
    end
  end

  # ============================================================================
  # Validation
  # ============================================================================

  describe "validate/1" do
    test "returns :ok for valid frame" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      assert :ok = Frame.validate(frame)
    end

    test "returns :ok for frame with all fields" do
      {:ok, frame} =
        Frame.new(0, "Q", "R",
          assumptions: ["A1", "A2"],
          decisions: ["D1"],
          bifurcation_markers: ["B1"]
        )

      assert :ok = Frame.validate(frame)
    end

    test "returns error for manually constructed invalid frame" do
      invalid_frame = %Frame{
        frame_id: -1,
        user_summary: "Q",
        assistant_summary: "R",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_frame_id} = Frame.validate(invalid_frame)
    end

    test "returns error for frame with empty user_summary" do
      # Manually construct invalid frame (bypassing new/4)
      invalid_frame = %Frame{
        frame_id: 0,
        user_summary: "",
        assistant_summary: "R",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_user_summary} = Frame.validate(invalid_frame)
    end

    test "returns error for frame with empty assistant_summary" do
      invalid_frame = %Frame{
        frame_id: 0,
        user_summary: "Q",
        assistant_summary: "",
        created_at: DateTime.utc_now()
      }

      assert {:error, :invalid_assistant_summary} = Frame.validate(invalid_frame)
    end
  end

  # ============================================================================
  # Output Formatting
  # ============================================================================

  describe "summary_line/1" do
    test "formats basic frame" do
      {:ok, frame} = Frame.new(0, "User query", "Assistant response")
      assert Frame.summary_line(frame) == "Frame 0: User query → Assistant response"
    end

    test "truncates long user_summary" do
      long_summary = String.duplicate("a", 100)
      {:ok, frame} = Frame.new(0, long_summary, "Short")

      line = Frame.summary_line(frame)
      assert String.contains?(line, "...")
      assert String.length(line) < 150
    end

    test "truncates long assistant_summary" do
      {:ok, frame} = Frame.new(0, "Short", String.duplicate("b", 100))

      line = Frame.summary_line(frame)
      assert String.contains?(line, "...")
    end

    test "preserves short summaries exactly" do
      {:ok, frame} = Frame.new(5, "Short query", "Short response")
      assert Frame.summary_line(frame) == "Frame 5: Short query → Short response"
    end
  end

  describe "full_details/1" do
    test "includes all frame fields" do
      {:ok, frame} =
        Frame.new(3, "User asked about X", "Explained X in detail",
          assumptions: ["Assumption 1", "Assumption 2"],
          decisions: ["Decision to proceed"],
          bifurcation_markers: ["BIFURCATION: choice"]
        )

      details = Frame.full_details(frame)

      assert String.contains?(details, "Frame ID: 3")
      assert String.contains?(details, "User asked about X")
      assert String.contains?(details, "Explained X in detail")
      assert String.contains?(details, "Assumption 1")
      assert String.contains?(details, "Assumption 2")
      assert String.contains?(details, "Decision to proceed")
      assert String.contains?(details, "BIFURCATION: choice")
    end

    test "shows (none) for empty lists" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      details = Frame.full_details(frame)

      assert String.contains?(details, "(none)")
    end

    test "includes checkpoint tags" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      {:ok, tagged} = Frame.add_checkpoint_tag(frame, "important-point")

      details = Frame.full_details(tagged)
      assert String.contains?(details, "important-point")
    end

    test "includes created_at timestamp" do
      {:ok, frame} = Frame.new(0, "Q", "R")
      details = Frame.full_details(frame)

      # Should contain ISO 8601 format
      assert details =~ ~r/Created: \d{4}-\d{2}-\d{2}T/
    end
  end

  # ============================================================================
  # Edge Cases
  # ============================================================================

  describe "edge cases" do
    test "handles very long content" do
      long_content = String.duplicate("x", 10_000)
      assert {:ok, frame} = Frame.new(0, long_content, long_content)
      assert String.length(frame.user_summary) == 10_000
    end

    test "handles special characters" do
      special = "Special chars: <>&\"'`\n\t\r"
      assert {:ok, frame} = Frame.new(0, special, special)
      assert frame.user_summary == special
    end

    test "handles empty assumptions list in opts" do
      assert {:ok, frame} = Frame.new(0, "Q", "R", assumptions: [])
      assert frame.assumptions == []
    end

    test "ignores unknown options" do
      assert {:ok, frame} = Frame.new(0, "Q", "R", unknown_opt: "value")
      assert frame.frame_id == 0
    end
  end
end
