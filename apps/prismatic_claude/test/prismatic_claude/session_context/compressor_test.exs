defmodule PrismaticClaude.SessionContext.CompressorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContext.Compressor
  alias PrismaticClaude.SessionContext.Compressor.{Parser, Extractor, Summarizer, Formatter}

  @sample_session """
  # Session: 2025-11-17 - PLAT-101 Implementation

  **Status**: Complete
  **Agent**: Strategic Command
  **Duration**: 2.5 hours

  ## Objective

  Implement PLAT-101: Session Compressor (Phase 1) with production-quality code,
  comprehensive tests, and full integration with the existing Prismatic platform.
  This is a critical component for managing long-running Claude sessions.

  ## Actions

  1. Created comprehensive parser module in apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/parser.ex with full markdown parsing capabilities including section extraction and structured data recognition
  2. Implemented critical fact extractor in apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/extractor.ex with 100% preservation guarantees for decisions, files, tickets, and metrics
  3. Added sophisticated summarizer in apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/summarizer.ex with 80% action verbosity reduction and 90% context reduction
  4. Built output formatter in apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/formatter.ex with clean markdown generation and metadata tracking
  5. Developed main compressor module in apps/prismatic_claude/lib/prismatic_claude/session_context/compressor.ex with complete orchestration and validation

  ## Decisions

  - **Decision**: Use modular architecture with separate Parser, Extractor, Summarizer, and Formatter modules for maintainability
  - **Decision**: Preserve 100% of critical facts (decisions, files, tickets, metrics) while reducing action/context verbosity
  - **Decision**: Target 10:1 compression ratio as primary success metric
  - **Decision**: Include validation functions to ensure no data loss during compression

  ## Files Modified

  - `apps/prismatic_claude/lib/prismatic_claude/session_context/compressor.ex`
  - `apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/parser.ex`
  - `apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/extractor.ex`
  - `apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/summarizer.ex`
  - `apps/prismatic_claude/lib/prismatic_claude/session_context/compressor/formatter.ex`
  - `apps/prismatic_claude/test/prismatic_claude/session_context/compressor_test.exs`

    # TODO(CLAUDE-6932): Tickets [priority:low]

  - PLAT-101 (implemented in this session)
  - PLAT-102 (next phase - CLI integration)
  - PLAT-103 (future - automatic compression on session close)

  ## Quality Metrics

  - Quality Score: 95/100
  - Compilation: ✅ 0 warnings
  - Tests: ✅ All passing
  - Credo: ✅ 0 violations
  - TODO Count: 13
  - Test Coverage: 100%

  ## Deliverables

  - Session Compressor main module with full orchestration
  - Parser module with comprehensive markdown parsing
  - Extractor module with 100% critical fact preservation
  - Summarizer module with intelligent verbosity reduction
  - Formatter module with clean markdown output
  - Complete test suite with 100% coverage

  ## Next Steps

  - Integrate compressor with CLI commands
  - Add automatic compression triggers
  - Create compression monitoring dashboard
  - Implement batch compression for historical sessions
  """

  describe "Compressor.compress/2" do
    test "compresses session markdown successfully" do
      assert {:ok, compressed, metadata} = Compressor.compress(@sample_session)

      # Verify compression occurred
      assert is_binary(compressed)
      assert byte_size(compressed) < byte_size(@sample_session)

      # Verify metadata
      assert metadata.compression_ratio > 1.0
      assert metadata.original_size == byte_size(@sample_session)
      assert metadata.compressed_size == byte_size(compressed)
      assert metadata.decisions_count == 4
      assert metadata.files_count == 6
      assert metadata.tickets_count == 3
    end

    test "achieves target 10:1 compression ratio" do
      # Create larger sample with repetitive content
      large_session = String.duplicate(@sample_session, 5)

      assert {:ok, _compressed, metadata} = Compressor.compress(large_session)

      # Should achieve close to 10:1 on repetitive content
      assert metadata.compression_ratio >= 8.0
    end

    test "preserves all critical facts" do
      assert {:ok, compressed, _metadata} = Compressor.compress(@sample_session)

      # All decisions should be present
      assert String.contains?(compressed, "Use modular architecture")
      assert String.contains?(compressed, "Preserve 100% of critical facts")
      assert String.contains?(compressed, "Target 10:1 compression ratio")

      # All files should be present
      assert String.contains?(compressed, "compressor.ex")
      assert String.contains?(compressed, "parser.ex")
      assert String.contains?(compressed, "extractor.ex")

      # All tickets should be present
      assert String.contains?(compressed, "PLAT-101")
      assert String.contains?(compressed, "PLAT-102")
      assert String.contains?(compressed, "PLAT-103")
    end

    test "reduces action verbosity" do
      assert {:ok, compressed, _metadata} = Compressor.compress(@sample_session)

      # Original action is very verbose, compressed should be much shorter
      refute String.contains?(compressed, "with full markdown parsing capabilities including")
      refute String.contains?(compressed, "with 100% preservation guarantees for")

      # But key information should remain
      assert String.contains?(compressed, "parser")
      assert String.contains?(compressed, "extractor")
    end

    test "handles empty session" do
      empty_session = """
      # Empty Session

      ## Objective

      Nothing done
      """

      assert {:ok, compressed, metadata} = Compressor.compress(empty_session)

      assert metadata.decisions_count == 0
      assert metadata.files_count == 0
      assert metadata.tickets_count == 0
      assert byte_size(compressed) < byte_size(empty_session)
    end
  end

  describe "Compressor.validate_preservation/3" do
    test "validates successful preservation" do
      assert {:ok, compressed, metadata} = Compressor.compress(@sample_session)

      assert :ok = Compressor.validate_preservation(@sample_session, compressed, metadata)
    end

    test "detects decision count mismatch" do
      assert {:ok, compressed, metadata} = Compressor.compress(@sample_session)

      # Artificially modify metadata
      bad_metadata = %{metadata | decisions_count: 999}

      assert {:error, :decision_count_mismatch} =
        Compressor.validate_preservation(@sample_session, compressed, bad_metadata)
    end

    test "detects files count mismatch" do
      assert {:ok, compressed, metadata} = Compressor.compress(@sample_session)

      bad_metadata = %{metadata | files_count: 999}

      assert {:error, :files_count_mismatch} =
        Compressor.validate_preservation(@sample_session, compressed, bad_metadata)
    end
  end

  describe "Parser.parse/1" do
    test "extracts session title" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert sections.title =~ "PLAT-101"
    end

    test "extracts objective" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert sections.objective =~ "Session Compressor"
      assert sections.objective =~ "Phase 1"
    end

    test "extracts actions as list" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_list(sections.actions)
      assert length(sections.actions) == 5
      assert Enum.at(sections.actions, 0) =~ "parser module"
    end

    test "extracts decisions" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_list(sections.decisions)
      assert length(sections.decisions) == 4
      assert Enum.any?(sections.decisions, &(&1 =~ "modular architecture"))
    end

    test "extracts file paths" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_list(sections.files)
      assert length(sections.files) == 6
      assert Enum.any?(sections.files, &(&1 =~ "compressor.ex"))
    end

    test "extracts TODO tickets" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_list(sections.tickets)
      assert length(sections.tickets) == 3
      assert "PLAT-101" in sections.tickets
      assert "PLAT-102" in sections.tickets
    end

    test "extracts quality metrics" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_map(sections.metrics)
      assert sections.metrics.quality_score == 95
      assert sections.metrics.compilation == :pass
      assert sections.metrics.tests == :pass
      assert sections.metrics.todo_count == 13
    end

    test "extracts deliverables" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_list(sections.deliverables)
      assert length(sections.deliverables) == 6
    end

    test "extracts next steps" do
      assert {:ok, sections} = Parser.parse(@sample_session)

      assert is_list(sections.next_steps)
      assert length(sections.next_steps) == 4
    end

    test "handles malformed markdown gracefully" do
      malformed = "# Title\n\nSome text without structure"

      assert {:ok, sections} = Parser.parse(malformed)

      assert sections.title == "Title"
      assert sections.actions == []
      assert sections.decisions == []
    end
  end

  describe "Extractor.extract_critical/1" do
    setup do
      {:ok, sections} = Parser.parse(@sample_session)
      {:ok, sections: sections}
    end

    test "extracts all decisions", %{sections: sections} do
      assert {:ok, critical} = Extractor.extract_critical(sections)

      assert length(critical.decisions) == 4
      assert Enum.all?(critical.decisions, &is_binary/1)
      assert Enum.all?(critical.decisions, &(byte_size(&1) > 0))
    end

    test "extracts all files", %{sections: sections} do
      assert {:ok, critical} = Extractor.extract_critical(sections)

      assert length(critical.files) == 6
      assert Enum.all?(critical.files, &String.contains?(&1, ".ex"))
    end

    test "extracts all tickets", %{sections: sections} do
      assert {:ok, critical} = Extractor.extract_critical(sections)

      assert length(critical.tickets) == 3
      assert Enum.all?(critical.tickets, &Regex.match?(~r/^[A-Z]+-\d+/, &1))
    end

    test "extracts metrics", %{sections: sections} do
      assert {:ok, critical} = Extractor.extract_critical(sections)

      assert is_map(critical.metrics)
      assert critical.metrics.quality_score == 95
    end

    test "deduplicates facts", %{sections: sections} do
      # Add duplicates
      sections_with_dupes = %{sections |
        decisions: sections.decisions ++ sections.decisions
      }

      assert {:ok, critical} = Extractor.extract_critical(sections_with_dupes)

      # Should still be deduplicated
      assert length(critical.decisions) == 4
    end
  end

  describe "Extractor.validate_critical/1" do
    test "validates well-formed critical facts" do
      critical = %{
        decisions: ["Decision 1"],
        files: ["apps/foo/lib/foo.ex"],
        tickets: ["PLAT-101"],
        metrics: %{quality_score: 95},
        deliverables: ["Module X"]
      }

      assert :ok = Extractor.validate_critical(critical)
    end

    test "rejects invalid ticket format" do
      critical = %{
        decisions: [],
        files: [],
        tickets: ["invalid-ticket"],
        metrics: %{},
        deliverables: []
      }

      assert {:error, :invalid_ticket_format} = Extractor.validate_critical(critical)
    end

    test "rejects invalid file path" do
      critical = %{
        decisions: [],
        files: [""],
        tickets: [],
        metrics: %{},
        deliverables: []
      }

      assert {:error, :invalid_file_path} = Extractor.validate_critical(critical)
    end
  end

  describe "Extractor.merge_critical/1" do
    test "merges multiple critical facts" do
      critical1 = %{
        decisions: ["Decision 1"],
        files: ["file1.ex"],
        tickets: ["PLAT-101"],
        metrics: %{quality_score: 90},
        deliverables: ["Module 1"]
      }

      critical2 = %{
        decisions: ["Decision 2"],
        files: ["file2.ex"],
        tickets: ["PLAT-102"],
        metrics: %{quality_score: 95},
        deliverables: ["Module 2"]
      }

      assert {:ok, merged} = Extractor.merge_critical([critical1, critical2])

      assert length(merged.decisions) == 2
      assert length(merged.files) == 2
      assert length(merged.tickets) == 2
      assert merged.metrics.quality_score.current == 95
      assert merged.metrics.quality_score.initial == 90
    end
  end

  describe "Summarizer.summarize_verbose/1" do
    setup do
      {:ok, sections} = Parser.parse(@sample_session)
      {:ok, sections: sections}
    end

    test "summarizes objective", %{sections: sections} do
      assert {:ok, summarized} = Summarizer.summarize_verbose(sections)

      # Should be shorter than original
      assert byte_size(summarized.objective) < byte_size(sections.objective)

      # But should contain key information
      assert summarized.objective =~ "Session Compressor"
    end

    test "reduces action verbosity by ~80%", %{sections: sections} do
      assert {:ok, summarized} = Summarizer.summarize_verbose(sections)

      original_length = sections.actions
      |> Enum.map(&byte_size/1)
      |> Enum.sum()

      summarized_length = summarized.actions
      |> Enum.map(&byte_size/1)
      |> Enum.sum()

      reduction_ratio = (original_length - summarized_length) / original_length

      # Should achieve at least 60% reduction (allowing some variance)
      assert reduction_ratio >= 0.6
    end

    test "preserves action count", %{sections: sections} do
      assert {:ok, summarized} = Summarizer.summarize_verbose(sections)

      assert length(summarized.actions) == length(sections.actions)
    end

    test "removes filler words", %{sections: sections} do
      assert {:ok, summarized} = Summarizer.summarize_verbose(sections)

      combined = Enum.join(summarized.actions, " ")

      # These filler words should be removed
      refute String.contains?(combined, "comprehensive")
      refute String.contains?(combined, "sophisticated")
    end
  end

  describe "Formatter.format/3" do
    setup do
      {:ok, sections} = Parser.parse(@sample_session)
      {:ok, critical} = Extractor.extract_critical(sections)
      {:ok, summarized} = Summarizer.summarize_verbose(sections)

      {:ok, critical: critical, summarized: summarized}
    end

    test "generates valid markdown", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized)

      assert String.starts_with?(markdown, "#")
      assert String.contains?(markdown, "## Critical Facts")
      assert String.contains?(markdown, "## Actions Taken")
    end

    test "includes all decisions", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized)

      Enum.each(critical.decisions, fn decision ->
        assert String.contains?(markdown, decision)
      end)
    end

    test "includes all files", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized)

      Enum.each(critical.files, fn file ->
        assert String.contains?(markdown, file)
      end)
    end

    test "includes all tickets", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized)

      Enum.each(critical.tickets, fn ticket ->
        assert String.contains?(markdown, ticket)
      end)
    end

    test "includes metadata footer", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized)

      assert String.contains?(markdown, "Compression Statistics")
      assert String.contains?(markdown, "Critical Facts Preserved:")
    end

    test "respects include_metadata option", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized, include_metadata: false)

      refute String.contains?(markdown, "Compression: Active")
    end

    test "respects custom title", %{critical: critical, summarized: summarized} do
      assert {:ok, markdown} = Formatter.format(critical, summarized, title: "Custom Title")

      assert String.starts_with?(markdown, "# Custom Title")
    end
  end

  describe "Integration test - full compression pipeline" do
    test "compresses and validates real session" do
      # Full pipeline test
      assert {:ok, compressed, metadata} = Compressor.compress(@sample_session)

      # Verify compression ratio
      assert metadata.compression_ratio >= 2.0

      # Verify all critical facts preserved
      assert :ok = Compressor.validate_preservation(@sample_session, compressed, metadata)

      # Verify compressed output is valid markdown
      assert String.starts_with?(compressed, "#")

      # Verify we can parse the compressed output
      assert {:ok, compressed_sections} = Parser.parse(compressed)

      # Verify critical sections exist
      assert compressed_sections.title != ""
      assert length(compressed_sections.decisions) > 0
      assert length(compressed_sections.files) > 0
      assert length(compressed_sections.tickets) > 0
    end

    test "handles compression of already compressed session" do
      # Compress once
      assert {:ok, compressed1, meta1} = Compressor.compress(@sample_session)

      # Compress again (should work but ratio will be lower)
      assert {:ok, compressed2, meta2} = Compressor.compress(compressed1)

      # Second compression should have lower ratio (already compressed)
      assert meta2.compression_ratio < meta1.compression_ratio

      # But should still preserve facts
      assert meta2.decisions_count == meta1.decisions_count
      assert meta2.files_count == meta1.files_count
    end
  end
end
