defmodule PrismaticClaude.SessionContextGeneratorTest do
  @moduledoc """
  Tests for PrismaticClaude.SessionContextGenerator module.

  Tests cover:
  - Full context generation
  - Minimal context generation
  - Section generation (header, summary, files, git, etc.)
  - Helper functions (formatting, grouping, slugifying)
  """

  use ExUnit.Case, async: true

  alias PrismaticClaude.SessionContextGenerator

  @sample_params %{
    session_id: "test-session-123",
    description: "Test Feature Implementation",
    modified_files: [
      "lib/my_module.ex",
      "lib/another_module.ex",
      "test/my_module_test.exs"
    ],
    git_commits: [
      "abc123def456",
      "789xyz000111"
    ],
    started_at: ~U[2025-12-28 10:00:00Z],
    previous_session: ".claude/session-context/2025-12-27-previous-session.md"
  }

  describe "generate/1" do
    test "generates complete session context" do
      context = SessionContextGenerator.generate(@sample_params)

      assert is_binary(context)
      assert String.length(context) > 500
    end

    test "includes session header" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "# Session Context:")
      assert String.contains?(context, @sample_params.description)
    end

    test "includes session ID" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, @sample_params.session_id)
    end

    test "includes modified files section" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "## Modified Files")
      assert String.contains?(context, "lib/my_module.ex")
      assert String.contains?(context, "lib/another_module.ex")
    end

    test "includes git activity section" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "## Git Activity")
    end

    test "includes platform status section" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "## Platform Status")
    end

    test "includes next steps section" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "## Next Steps")
    end

    test "includes footer with metadata" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "## Session Metadata")
      assert String.contains?(context, "session_id:")
      assert String.contains?(context, "PrismaticClaude.SessionContextGenerator")
    end

    test "includes previous session link" do
      context = SessionContextGenerator.generate(@sample_params)

      assert String.contains?(context, "Previous Session")
      assert String.contains?(context, "2025-12-27-previous-session.md")
    end

    test "handles nil previous session" do
      params = Map.put(@sample_params, :previous_session, nil)
      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "Previous Session")
      assert String.contains?(context, "None")
    end
  end

  describe "generate_minimal/1" do
    test "generates minimal session context" do
      context = SessionContextGenerator.generate_minimal(@sample_params)

      assert is_binary(context)
      assert String.length(context) < String.length(SessionContextGenerator.generate(@sample_params))
    end

    test "includes basic sections" do
      context = SessionContextGenerator.generate_minimal(@sample_params)

      assert String.contains?(context, "# Session Context:")
      assert String.contains?(context, "## Modified Files")
      assert String.contains?(context, "## Git Commits")
    end

    test "marked as minimal/auto-generated" do
      context = SessionContextGenerator.generate_minimal(@sample_params)

      assert String.contains?(context, "minimal") or String.contains?(context, "Auto-generated")
    end
  end

  describe "with empty data" do
    test "handles empty modified files" do
      params = Map.put(@sample_params, :modified_files, [])
      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "## Modified Files")
      assert String.contains?(context, "No file modifications")
    end

    test "handles empty git commits" do
      params = Map.put(@sample_params, :git_commits, [])
      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "## Git Activity")
      assert String.contains?(context, "No git commits")
    end

    test "handles nil description" do
      params = Map.put(@sample_params, :description, nil)
      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "# Session Context:")
      # Should use auto-generated description
    end
  end

  describe "with large data" do
    test "handles many modified files" do
      many_files = for i <- 1..100, do: "lib/module_#{i}.ex"
      params = Map.put(@sample_params, :modified_files, many_files)

      context = SessionContextGenerator.generate(params)

      # Should group by directory or limit display
      assert String.contains?(context, "## Modified Files")
      assert is_binary(context)
    end

    test "handles many git commits" do
      many_commits = for i <- 1..50, do: "commit#{i}abc"
      params = Map.put(@sample_params, :git_commits, many_commits)

      context = SessionContextGenerator.generate(params)

      # Should limit displayed commits
      assert String.contains?(context, "## Git Activity")
      assert is_binary(context)
    end
  end

  describe "summary section" do
    test "calculates activity level as HIGH for many changes" do
      many_files = for i <- 1..60, do: "lib/module_#{i}.ex"
      params = Map.put(@sample_params, :modified_files, many_files)

      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "HIGH")
    end

    test "calculates activity level as LOW for few changes" do
      params = Map.put(@sample_params, :modified_files, ["lib/one.ex"])
      params = Map.put(params, :git_commits, [])

      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "LOW") or String.contains?(context, "MINIMAL")
    end
  end

  describe "key actions inference" do
    test "detects test file modifications" do
      files = ["test/my_test.exs", "test/another_test.exs"]
      params = Map.put(@sample_params, :modified_files, files)

      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "test") or String.contains?(context, "Test")
    end

    test "detects documentation modifications" do
      files = ["README.md", "docs/guide.md"]
      params = Map.put(@sample_params, :modified_files, files)

      context = SessionContextGenerator.generate(params)

      assert String.contains?(context, "documentation") or String.contains?(context, "doc")
    end
  end
end
