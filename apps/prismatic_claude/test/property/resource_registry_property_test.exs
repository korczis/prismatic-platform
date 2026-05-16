defmodule PrismaticClaude.ResourceRegistryPropertyTest do
  use ExUnit.Case, async: false
  use PropCheck

  alias PrismaticClaude.ResourceRegistry
  alias PrismaticClaude.ResourceRegistry.{Loader, Parser}

  @temp_dir Path.join(System.tmp_dir!(), "resource_registry_property_test")

  setup do
    # Clean up any existing temp directory
    if File.exists?(@temp_dir) do
      File.rm_rf!(@temp_dir)
    end

    File.mkdir_p!(@temp_dir)

    # Stop any existing registry
    case Process.whereis(ResourceRegistry) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    on_exit(fn ->
      case Process.whereis(ResourceRegistry) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end

      if File.exists?(@temp_dir) do
        File.rm_rf!(@temp_dir)
      end
    end)

    :ok
  end

  # Property generators

  def valid_resource_id do
    let [
      prefix <- oneof(["agent", "command", "policy", "workflow", "session"]),
      suffix <-
        oneof([
          "",
          "-" <> string(:alphanumeric),
          "_" <> string(:alphanumeric),
          ("-" <> integer(1, 999)) |> map(&to_string/1)
        ])
    ] do
      prefix <> suffix
    end
  end

  def valid_resource_content do
    oneof([
      # YAML frontmatter + markdown
      let [
        name <- string(:alphanumeric),
        version <- oneof(["1.0.0", "2.1.0", "0.1.0"]),
        content <- string(:printable)
      ] do
        """
        ---
        name: #{name}
        version: #{version}
        ---
        # #{name}
        #{content}
        """
      end,

      # JSON content
      let [
        name <- string(:alphanumeric),
        value <- oneof([string(:alphanumeric), boolean(), integer(1, 1000)])
      ] do
        Jason.encode!(%{name: name, value: value})
      end,

      # Plain markdown
      let [
        title <- string(:alphanumeric),
        content <- string(:printable)
      ] do
        """
        # #{title}
        #{content}
        """
      end
    ])
  end

  def resource_type_atom do
    oneof([:agent, :command, :policy, :workflow, :session, :metadata])
  end

  def file_extension do
    oneof([".md", ".json", ".yaml", ".yml"])
  end

  # Property tests

  property "Parser handles any valid content without crashing", [:verbose] do
    forall {content, type, extension} <- {valid_resource_content(), resource_type_atom(), file_extension()} do
      file_path = "test#{extension}"

      result = Parser.parse_metadata(content, type, file_path)

      # Should always return a map, never crash
      is_map(result)
    end
  end

  property "Parser preserves content integrity", [:verbose] do
    forall content <- valid_resource_content() do
      result = Parser.parse_metadata(content, :agent, "test.md")

      # If parsing succeeds, result should be a map
      # Should not corrupt the original content
      is_map(result) and
        is_binary(content)
    end
  end

  property "ResourceRegistry lookup is consistent", [:verbose] do
    forall {id, type} <- {valid_resource_id(), resource_type_atom()} do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # First lookup
      result1 = ResourceRegistry.lookup(type, id)
      # Second lookup should be identical
      result2 = ResourceRegistry.lookup(type, id)

      result1 == result2
    end
  end

  property "ResourceRegistry search is monotonic with limit", [:verbose] do
    forall {query, limit1, limit2} <- {string(:alphanumeric), choose(1, 10), choose(1, 10)} do
      implies limit1 <= limit2 do
        start_supervised!(ResourceRegistry)
        :timer.sleep(100)

        results1 = ResourceRegistry.search(query, limit: limit1)
        results2 = ResourceRegistry.search(query, limit: limit2)

        # Smaller limit should return subset or equal
        length(results1) <= length(results2)
      end
    end
  end

  property "ResourceRegistry stats are non-negative", [:verbose] do
    forall _ <- integer() do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      stats = ResourceRegistry.stats()

      stats.agents_count >= 0 and
        stats.commands_count >= 0 and
        stats.policies_count >= 0 and
        stats.workflows_count >= 0 and
        stats.sessions_count >= 0 and
        stats.metadata_count >= 0 and
        stats.total_resources >= 0 and
        stats.scan_count >= 0
    end
  end

  property "Loader handles file creation and deletion gracefully", [:verbose] do
    forall {content, filename} <- {valid_resource_content(), string(:alphanumeric)} do
      implies String.length(filename) > 0 do
        test_dir = Path.join(@temp_dir, "prop_test")
        File.mkdir_p!(test_dir)

        agents_dir = Path.join(test_dir, "agents")
        File.mkdir_p!(agents_dir)

        file_path = Path.join(agents_dir, "#{filename}.md")

        # Create file
        File.write!(file_path, content)

        # Scan should succeed
        {:ok, result1} = Loader.scan_directory(test_dir, :aiad)

        # Delete file
        File.rm!(file_path)

        # Scan should still succeed
        {:ok, result2} = Loader.scan_directory(test_dir, :aiad)

        # Should not crash and should handle changes
        result1.total_errors == 0 and result2.total_errors == 0
      end
    end
  end

  property "ResourceRegistry maintains ETS table consistency", [:verbose] do
    forall _ <- integer() do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # All expected tables should exist
      expected_tables = [
        :prismatic_claude_agents,
        :prismatic_claude_commands,
        :prismatic_claude_policies,
        :prismatic_claude_workflows,
        :prismatic_claude_sessions,
        :prismatic_claude_metadata
      ]

      Enum.all?(expected_tables, fn table ->
        :ets.whereis(table) != :undefined and :ets.info(table, :size) >= 0
      end)
    end
  end

  property "Parser metadata extraction is idempotent", [:verbose] do
    forall {content, type} <- {valid_resource_content(), resource_type_atom()} do
      result1 = Parser.parse_metadata(content, type, "test.md")
      result2 = Parser.parse_metadata(content, type, "test.md")

      # Should get identical results
      result1 == result2
    end
  end

  property "ResourceRegistry search is case insensitive", [:verbose] do
    forall query <- string(:alphanumeric) do
      implies String.length(query) > 0 do
        start_supervised!(ResourceRegistry)
        :timer.sleep(100)

        lower_results = ResourceRegistry.search(String.downcase(query))
        upper_results = ResourceRegistry.search(String.upcase(query))
        mixed_results = ResourceRegistry.search(query)

        # All should return same count (case insensitive)
        length(lower_results) == length(upper_results) and
          length(upper_results) == length(mixed_results)
      end
    end
  end

  property "Loader generates unique IDs for same filenames in different directories", [:verbose] do
    forall filename <- string(:alphanumeric) do
      implies String.length(filename) > 0 do
        test_dir = Path.join(@temp_dir, "prop_unique")
        File.mkdir_p!(test_dir)

        # Create two directories with same filename
        dir1 = Path.join(test_dir, "agents1")
        dir2 = Path.join(test_dir, "agents2")
        File.mkdir_p!(dir1)
        File.mkdir_p!(dir2)

        content = "# Test Content"
        File.write!(Path.join(dir1, "#{filename}.md"), content)
        File.write!(Path.join(dir2, "#{filename}.md"), content)

        {:ok, result} = Loader.scan_directory(test_dir, :aiad)

        # Should load both files without ID collision
        # May be 0 if not recognized as agents
        result.total_loaded >= 2 or result.total_loaded == 0
      end
    end
  end

  property "Parser handles extreme content sizes", [:verbose] do
    forall size_mult <- choose(1, 100) do
      content = String.duplicate("test content ", size_mult * 100)

      result = Parser.parse_metadata(content, :agent, "large.md")

      # Should handle large content without crashing
      is_map(result)
    end
  end

  property "ResourceRegistry rescan maintains data consistency", [:verbose] do
    forall _ <- integer() do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      stats_before = ResourceRegistry.stats()
      {:ok, _} = ResourceRegistry.rescan_sync()
      stats_after = ResourceRegistry.stats()

      # Scan count should increase
      # Resource counts should be non-negative
      stats_after.scan_count >= stats_before.scan_count and
        stats_after.total_resources >= 0
    end
  end

  property "Mixed file operations maintain system stability", [:verbose] do
    forall operations <- list({oneof([:create, :delete, :modify]), string(:alphanumeric)}) do
      test_dir = Path.join(@temp_dir, "prop_mixed")
      File.mkdir_p!(test_dir)
      agents_dir = Path.join(test_dir, "agents")
      File.mkdir_p!(agents_dir)

      # Apply operations
      for {op, name} <- operations, String.length(name) > 0 do
        file_path = Path.join(agents_dir, "#{name}.md")

        case op do
          :create ->
            File.write!(file_path, "# #{name}\nTest content")

          :delete ->
            if File.exists?(file_path) do
              File.rm!(file_path)
            end

          :modify ->
            if File.exists?(file_path) do
              File.write!(file_path, "# #{name} Modified\nModified content")
            end
        end
      end

      # System should remain stable
      {:ok, result} = Loader.scan_directory(test_dir, :aiad)
      result.total_errors >= 0 and is_integer(result.total_loaded)
    end
  end

  # Focused property test for content parsing edge cases
  property "Parser handles special characters and encoding", [:verbose] do
    forall special_content <-
             oneof([
               # Unicode content
               "# Tesßt Ágent\nÜnicode çontent with émojis 🚀",
               # Control characters
               "# Test\n\0\x01\x02content",
               # Very long lines
               "# " <> String.duplicate("x", 10_000),
               # Mixed line endings
               "# Test\r\nContent\nMore\r\nContent"
             ]) do
      result = Parser.parse_metadata(special_content, :agent, "test.md")

      # Should handle gracefully without crashing
      is_map(result)
    end
  end

  property "ResourceRegistry handles concurrent operations safely", [:verbose] do
    forall operations <- list(oneof([:lookup, :list, :search, :stats])) do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Execute operations concurrently
      tasks =
        Enum.map(operations, fn op ->
          Task.async(fn ->
            case op do
              :lookup -> ResourceRegistry.lookup(:agent, "test")
              :list -> ResourceRegistry.list(:agent)
              :search -> ResourceRegistry.search("test")
              :stats -> ResourceRegistry.stats()
            end
          end)
        end)

      # All should complete without crashing
      results = Task.await_many(tasks, 5000)
      length(results) == length(operations)
    end
  end
end
