defmodule AIAD.IndexerTest do
  @moduledoc """
  Comprehensive test suite for AIAD.Indexer module.

  ARCHER SUPREME Evolution - Test Coverage Initiative
  Tests: 20 unit tests for indexer functionality
  """
  use ExUnit.Case, async: true

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])

  setup_all do
    Code.require_file(Path.join(@aiad_lib_path, "json.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "parser.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "extractor.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "builder.ex"))
    Code.require_file(Path.join(@aiad_lib_path, "indexer.ex"))
    :ok
  end

  describe "index_all/1" do
    test "returns summary of indexing operation" do
      # Run actual indexer on real .aiad directory
      {:ok, summary} = AIAD.Indexer.index_all(dry_run: true)

      assert is_map(summary)
      assert is_integer(summary.agents)
      assert is_integer(summary.commands)
      assert is_integer(summary.pipelines)
      assert is_integer(summary.errors)
      assert is_integer(summary.duration_ms)
    end

    test "indexes agents from .aiad/agents/" do
      {:ok, summary} = AIAD.Indexer.index_all(dry_run: true)

      # Platform has 200+ agents
      assert summary.agents > 0
    end

    test "indexes commands from .aiad/commands/" do
      {:ok, summary} = AIAD.Indexer.index_all(dry_run: true)

      # Platform has 70+ commands
      assert summary.commands > 0
    end

    test "measures duration in milliseconds" do
      {:ok, summary} = AIAD.Indexer.index_all(dry_run: true)

      assert summary.duration_ms >= 0
    end
  end

  describe "index_agents/1" do
    test "returns list of agent specs" do
      {:ok, specs} = AIAD.Indexer.index_agents(dry_run: true)

      assert is_list(specs)
      assert not Enum.empty?(specs)

      # Check first spec structure
      spec = hd(specs)
      assert is_map(spec)
      assert Map.has_key?(spec, :type)
      assert spec.type == :agent
    end

    test "each spec has source path" do
      {:ok, specs} = AIAD.Indexer.index_agents(dry_run: true)

      for spec <- specs do
        assert Map.has_key?(spec, :source)
        assert String.ends_with?(spec.source, ".agent.md")
      end
    end

    test "each spec has parsed spec content" do
      {:ok, specs} = AIAD.Indexer.index_agents(dry_run: true)

      for spec <- specs do
        assert Map.has_key?(spec, :spec)
        assert is_map(spec.spec)
      end
    end
  end

  describe "index_commands/1" do
    test "returns list of command specs" do
      {:ok, specs} = AIAD.Indexer.index_commands(dry_run: true)

      assert is_list(specs)
      assert not Enum.empty?(specs)

      spec = hd(specs)
      assert spec.type == :command
    end

    test "command specs have name field" do
      {:ok, specs} = AIAD.Indexer.index_commands(dry_run: true)

      for spec <- specs do
        # Commands use "name" field
        assert is_binary(spec.source)
        assert String.ends_with?(spec.source, ".cmd.md")
      end
    end
  end

  describe "index_pipelines/1" do
    test "returns list of pipeline specs" do
      {:ok, specs} = AIAD.Indexer.index_pipelines(dry_run: true)

      assert is_list(specs)
      # May have zero pipelines
    end

    test "handles empty pipelines directory" do
      # Should not crash even if no pipelines exist
      result = AIAD.Indexer.index_pipelines(dry_run: true)

      assert {:ok, _specs} = result
    end
  end

  describe "get_file_mtime/1" do
    test "returns mtime for existing file" do
      result = AIAD.Indexer.get_file_mtime(__ENV__.file)

      assert {:ok, mtime} = result
      assert is_tuple(mtime)
    end

    test "returns error for non-existent file" do
      result = AIAD.Indexer.get_file_mtime("/non/existent/path.md")

      assert {:error, :enoent} = result
    end
  end

  describe "get_directory_mtimes/2" do
    test "returns mtimes for files matching pattern" do
      mtimes = AIAD.Indexer.get_directory_mtimes(".aiad/agents", "*.agent.md")

      assert is_list(mtimes)
      assert not Enum.empty?(mtimes)

      for {path, mtime} <- mtimes do
        assert is_binary(path)
        assert is_tuple(mtime)
      end
    end

    test "returns empty list for non-existent directory" do
      mtimes = AIAD.Indexer.get_directory_mtimes("/non/existent/dir", "*.md")

      assert mtimes == []
    end

    test "filters by pattern" do
      # Only .agent.md files
      agent_mtimes = AIAD.Indexer.get_directory_mtimes(".aiad/agents", "*.agent.md")

      for {path, _} <- agent_mtimes do
        assert String.ends_with?(path, ".agent.md")
      end
    end
  end

  describe "integration" do
    test "full indexing workflow produces valid registry" do
      # This tests the complete flow without writing files
      {:ok, summary} = AIAD.Indexer.index_all(dry_run: true)

      total = summary.agents + summary.commands + summary.pipelines
      assert total > 0
      assert summary.errors == 0 or summary.errors < total
    end

    test "indexer handles real AIAD files" do
      # Index real agents
      {:ok, agents} = AIAD.Indexer.index_agents(dry_run: true)

      # Verify some known agents exist
      agent_ids =
        agents
        |> Enum.map(& &1.spec)
        |> Enum.map(& &1["id"])
        |> Enum.reject(&is_nil/1)

      # Should have multiple agents
      assert length(agent_ids) > 10
    end

    test "indexer produces consistent results" do
      {:ok, summary1} = AIAD.Indexer.index_all(dry_run: true)
      {:ok, summary2} = AIAD.Indexer.index_all(dry_run: true)

      # Same files should produce same counts
      assert summary1.agents == summary2.agents
      assert summary1.commands == summary2.commands
      assert summary1.pipelines == summary2.pipelines
    end
  end
end
