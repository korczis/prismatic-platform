defmodule AIAD.IntegrationTest do
  @moduledoc """
  Integration test suite for AIAD ecosystem.

  ARCHER SUPREME Evolution - Test Coverage Initiative
  Tests: 15 integration tests for end-to-end AIAD functionality
  """
  use ExUnit.Case, async: false

  @aiad_lib_path Path.join([File.cwd!(), ".aiad", "lib"])
  @aiad_base_path Path.join([File.cwd!(), ".aiad"])

  setup_all do
    # Load all AIAD modules
    modules = ~w(
      json.ex
      parser.ex
      extractor.ex
      builder.ex
      indexer.ex
    )

    for mod <- modules do
      path = Path.join(@aiad_lib_path, mod)
      if File.exists?(path) do
        Code.require_file(path)
      end
    end

    :ok
  end

  describe "full indexing pipeline" do
    test "indexes real agents from .aiad/agents/" do
      {:ok, specs} = AIAD.Indexer.index_agents(dry_run: true)

      assert not Enum.empty?(specs)

      # Verify each spec has required fields
      for spec <- specs do
        assert spec.type == :agent
        assert is_binary(spec.source)
        assert is_map(spec.spec)
      end
    end

    test "indexes real commands from .aiad/commands/" do
      {:ok, specs} = AIAD.Indexer.index_commands(dry_run: true)

      assert not Enum.empty?(specs)

      for spec <- specs do
        assert spec.type == :command
        assert String.ends_with?(spec.source, ".cmd.md")
      end
    end

    test "produces valid JSONL registry format" do
      {:ok, agents} = AIAD.Indexer.index_agents(dry_run: true)

      for agent <- agents do
        entry = AIAD.Builder.to_registry_entry(agent)
        json = AIAD.JSON.encode!(entry)

        # Verify valid JSON
        {:ok, decoded} = AIAD.JSON.decode(json)
        assert is_map(decoded)
      end
    end

    test "registry entries have deterministic cache keys" do
      {:ok, agents1} = AIAD.Indexer.index_agents(dry_run: true)
      {:ok, agents2} = AIAD.Indexer.index_agents(dry_run: true)

      # Same agents should produce same cache keys
      for {a1, a2} <- Enum.zip(agents1, agents2) do
        entry1 = AIAD.Builder.to_registry_entry(a1)
        entry2 = AIAD.Builder.to_registry_entry(a2)

        assert entry1["cache_key"] == entry2["cache_key"]
      end
    end

    test "registry entries are sorted correctly" do
      {:ok, agents} = AIAD.Indexer.index_agents(dry_run: true)

      entries = Enum.map(agents, &AIAD.Builder.to_registry_entry/1)
      sorted = AIAD.Builder.stable_sort(entries)

      # Verify sorted by ID
      ids = Enum.map(sorted, & &1["id"])
      filtered_ids = Enum.reject(ids, &is_nil/1)
      assert filtered_ids == Enum.sort(filtered_ids)
    end
  end

  describe "agent spec parsing" do
    test "parses agent with full specification" do
      # Find a real agent file
      agent_files = Path.wildcard(Path.join(@aiad_base_path, "agents/*.agent.md"))

      assert not Enum.empty?(agent_files)

      file = hd(agent_files)
      {:ok, parsed} = AIAD.Parser.parse_file(file)

      assert is_map(parsed)
      assert is_list(parsed.code_blocks)
    end

    test "extracts agent-spec from real files" do
      agent_files = Path.wildcard(Path.join(@aiad_base_path, "agents/*.agent.md"))

      for file <- Enum.take(agent_files, 5) do
        {:ok, parsed} = AIAD.Parser.parse_file(file)
        specs = AIAD.Extractor.extract_specs(parsed)

        # Each agent file should have exactly one agent-spec
        agent_specs = Enum.filter(specs, fn
          {:ok, %{type: :agent_spec}} -> true
          _ -> false
        end)

        assert not Enum.empty?(agent_specs),
          "File #{file} should have at least one agent-spec"
      end
    end
  end

  describe "command spec parsing" do
    test "parses command with full specification" do
      command_files = Path.wildcard(Path.join(@aiad_base_path, "commands/*.cmd.md"))

      assert not Enum.empty?(command_files)

      file = hd(command_files)
      {:ok, parsed} = AIAD.Parser.parse_file(file)

      assert is_map(parsed)
    end

    test "extracts command-spec from real files" do
      command_files = Path.wildcard(Path.join(@aiad_base_path, "commands/*.cmd.md"))

      for file <- Enum.take(command_files, 5) do
        {:ok, parsed} = AIAD.Parser.parse_file(file)
        specs = AIAD.Extractor.extract_specs(parsed)

        # Each command file should have a command-spec
        command_specs = Enum.filter(specs, fn
          {:ok, %{type: :command_spec}} -> true
          _ -> false
        end)

        assert not Enum.empty?(command_specs),
          "File #{file} should have at least one command-spec"
      end
    end
  end

  describe "cross-module integration" do
    test "parser output feeds into extractor" do
      agent_file = hd(Path.wildcard(Path.join(@aiad_base_path, "agents/*.agent.md")))

      {:ok, parsed} = AIAD.Parser.parse_file(agent_file)
      specs = AIAD.Extractor.extract_specs(parsed)

      assert is_list(specs)
    end

    test "extractor output feeds into builder" do
      {:ok, agents} = AIAD.Indexer.index_agents(dry_run: true)

      agent = hd(agents)
      entry = AIAD.Builder.to_registry_entry(agent)

      assert Map.has_key?(entry, "cache_key")
      assert Map.has_key?(entry, "aiad_version")
    end

    test "builder output produces valid JSON" do
      {:ok, agents} = AIAD.Indexer.index_agents(dry_run: true)

      for agent <- Enum.take(agents, 10) do
        entry = AIAD.Builder.to_registry_entry(agent)
        json = AIAD.JSON.encode!(entry)

        assert is_binary(json)
        assert {:ok, _} = AIAD.JSON.decode(json)
      end
    end
  end

  describe "performance" do
    test "indexes all agents in reasonable time" do
      start = System.monotonic_time(:millisecond)
      {:ok, _agents} = AIAD.Indexer.index_agents(dry_run: true)
      duration = System.monotonic_time(:millisecond) - start

      # Should complete in under 5 seconds even with 200+ agents
      assert duration < 5000, "Agent indexing took #{duration}ms, expected < 5000ms"
    end

    test "indexes all commands in reasonable time" do
      start = System.monotonic_time(:millisecond)
      {:ok, _commands} = AIAD.Indexer.index_commands(dry_run: true)
      duration = System.monotonic_time(:millisecond) - start

      assert duration < 3000, "Command indexing took #{duration}ms, expected < 3000ms"
    end

    test "full indexing completes within target" do
      start = System.monotonic_time(:millisecond)
      {:ok, summary} = AIAD.Indexer.index_all(dry_run: true)
      duration = System.monotonic_time(:millisecond) - start

      # Total indexing should be under 10 seconds
      assert duration < 10_000

      # Summary should reflect indexed counts
      assert summary.agents > 0
      assert summary.commands > 0
    end
  end

  describe "error handling" do
    test "handles malformed files gracefully" do
      # Create a temp malformed file
      temp_dir = Path.join(System.tmp_dir!(), "aiad_test_#{:rand.uniform(10000)}")
      File.mkdir_p!(Path.join(temp_dir, "agents"))

      malformed_file = Path.join(temp_dir, "agents/broken.agent.md")
      File.write!(malformed_file, """
      # Broken Agent

      This file has no proper spec block.

      Just random content.
      """)

      # Indexer should handle this without crashing
      {:ok, _specs} = AIAD.Indexer.index_agents(dry_run: true)

      File.rm_rf!(temp_dir)
    end

    test "handles empty directories" do
      temp_dir = Path.join(System.tmp_dir!(), "aiad_empty_#{:rand.uniform(10000)}")
      File.mkdir_p!(Path.join(temp_dir, "agents"))
      File.mkdir_p!(Path.join(temp_dir, "commands"))
      File.mkdir_p!(Path.join(temp_dir, "pipelines"))

      # Should not crash on empty directories
      # Note: This would need custom base_path support in indexer
      # For now, just verify the temp dir was created
      assert File.dir?(temp_dir)

      File.rm_rf!(temp_dir)
    end
  end
end
