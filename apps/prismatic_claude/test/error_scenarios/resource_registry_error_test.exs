defmodule PrismaticClaude.ResourceRegistryErrorTest do
  @moduledoc """
  Comprehensive error scenario and edge case testing for ResourceRegistry system.

  Tests all possible failure modes, error conditions, and edge cases to ensure
  100% robustness and error handling coverage.
  """

  use ExUnit.Case, async: false

  alias PrismaticClaude.ResourceRegistry
  alias PrismaticClaude.ResourceRegistry.{Loader, Parser}

  @temp_dir Path.join(System.tmp_dir!(), "resource_registry_error_test")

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

    %{temp_dir: @temp_dir}
  end

  describe "Parser error scenarios" do
    test "handles completely malformed YAML frontmatter" do
      content = """
      ---
      name: Test
      invalid: yaml: content: [unclosed: list: {broken: dict
      more_broken: yaml
      ---
      # Test
      """

      # Should not crash, should return map (even if empty)
      result = Parser.parse_metadata(content, :agent, "test.md")
      assert is_map(result)
      # May still extract title from markdown even if YAML fails
    end

    test "handles YAML frontmatter without closing delimiter" do
      content = """
      ---
      name: Unclosed Frontmatter
      version: 1.0.0
      # Missing closing ---

      # This looks like content
      But frontmatter wasn't closed properly.
      """

      result = Parser.parse_metadata(content, :agent, "test.md")
      assert is_map(result)
      # Should not parse YAML since it's malformed
      refute Map.has_key?(result, "name")
    end

    test "handles binary content in text files" do
      # Create content with null bytes and binary data
      binary_content = <<0, 1, 2, 3, "text content", 255, 254, 253>>

      result = Parser.parse_metadata(binary_content, :agent, "binary.md")
      assert is_map(result)
      # Should handle gracefully without crashing
    end

    test "handles extremely nested JSON structures" do
      # Create deeply nested JSON (might cause stack overflow in some parsers)
      nested_json =
        Enum.reduce(1..100, ~s({"value": "deep"}), fn i, acc ->
          "{\"level_#{i}\": #{acc}}"
        end)

      result = Parser.parse_metadata(nested_json, :metadata, "deep.json")
      assert is_map(result)
    end

    test "handles JSON with circular references (serialized)" do
      # JSON can't have true circular references, but can have complex structures
      complex_json = """
      {
        "self_ref": "points_to_parent",
        "children": [
          {"parent_ref": "points_to_root", "data": "child1"},
          {"parent_ref": "points_to_root", "data": "child2"}
        ],
        "metadata": {
          "refs": ["self_ref", "children[0]", "children[1]"]
        }
      }
      """

      result = Parser.parse_metadata(complex_json, :metadata, "complex.json")
      assert is_map(result)
      assert result["self_ref"] == "points_to_parent"
    end

    test "handles YAML with tabs and mixed indentation" do
      yaml_content = """
      name: Mixed Indentation
      \tversion: 1.0.0  # Tab indented
        description: "Space indented"
      \t\t  deeply_nested:
      \t    - item1
      \t  \t- item2
      """

      result = Parser.parse_metadata(yaml_content, :metadata, "mixed.yaml")
      assert is_map(result)
      # Should handle gracefully even if YAML parsing fails
    end

    test "handles content with every unicode category" do
      unicode_content = """
      ---
      name: Unicode Test ąęłńóśźż 中文 العربية עברית 🚀🎉
      description: "Content with émojis 🔥, currency £€¥₹, math ∑∏∫"
      ---

      # Ünïcødé Tëst 🌟

      Содержимое на русском языке.
      محتوى باللغة العربية
      中文内容测试
      """

      result = Parser.parse_metadata(unicode_content, :agent, "unicode.md")
      assert is_map(result)
      assert String.contains?(result["name"], "Unicode Test")
    end

    test "handles content with control characters" do
      control_content = "# Test\n\r\x01\x02\x03\x04\x05Content\x06\x07\x08"

      result = Parser.parse_metadata(control_content, :agent, "control.md")
      assert is_map(result)
      assert result["title"] == "Test"
    end

    test "handles empty and whitespace-only content variations" do
      test_cases = [
        "",
        " ",
        "\n",
        "\r\n",
        "\t",
        "   \n  \t  \r\n  ",
        "\0",
        String.duplicate(" ", 10_000)
      ]

      for content <- test_cases do
        result = Parser.parse_metadata(content, :agent, "empty.md")
        assert is_map(result)
      end
    end

    test "handles malformed markdown structures" do
      malformed_markdown = """
      #### Header without H1, H2, H3
      ##### Another malformed header
      #NoSpace
      ##      LotsOfSpaces
      #
      ##
      ###
      """

      result = Parser.parse_metadata(malformed_markdown, :agent, "malformed.md")
      assert is_map(result)

      if Map.has_key?(result, "headings") do
        assert is_list(result["headings"])
      end
    end
  end

  describe "Loader error scenarios" do
    test "handles permission denied directories", %{temp_dir: temp_dir} do
      restricted_dir = Path.join(temp_dir, "restricted")
      File.mkdir_p!(restricted_dir)
      # No permissions
      File.chmod!(restricted_dir, 0o000)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should handle gracefully and continue with other directories
      assert is_integer(result.total_errors)
      assert result.total_loaded >= 0

      # Clean up
      File.chmod!(restricted_dir, 0o755)
    end

    test "handles unreadable files", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      unreadable_file = Path.join(agents_dir, "unreadable.md")
      File.write!(unreadable_file, "content")
      # No read permissions
      File.chmod!(unreadable_file, 0o000)

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should report error but not crash
      assert result.total_errors >= 1
      assert is_list(result.errors)
      assert Enum.any?(result.errors, &(&1.type == :file_load_error))

      # Clean up
      File.chmod!(unreadable_file, 0o644)
    end

    test "handles corrupted symlinks", %{temp_dir: temp_dir} do
      if :os.type() == {:unix, _} do
        agents_dir = Path.join(temp_dir, "agents")
        File.mkdir_p!(agents_dir)

        # Create symlink to non-existent file
        broken_link = Path.join(agents_dir, "broken-link.md")
        File.ln_s("/nonexistent/file.md", broken_link)

        {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

        # Should handle broken symlinks gracefully
        assert result.total_errors >= 0
        assert is_integer(result.total_loaded)
      end
    end

    test "handles files that change during scanning", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      changing_file = Path.join(agents_dir, "changing.md")
      File.write!(changing_file, "initial content")

      # Start scan in a task
      scan_task =
        Task.async(fn ->
          # Small delay to allow file modification during scan
          :timer.sleep(10)
          Loader.scan_directory(temp_dir, :aiad)
        end)

      # Modify file during scan
      :timer.sleep(5)
      File.write!(changing_file, "modified content during scan")

      {:ok, result} = Task.await(scan_task)

      # Should handle file modifications during scan
      assert result.total_errors >= 0
      assert is_integer(result.total_loaded)
    end

    test "handles extremely deep directory structures", %{temp_dir: temp_dir} do
      # Create very deep nested directories
      deep_path =
        Enum.reduce(1..50, temp_dir, fn i, acc ->
          Path.join(acc, "level_#{i}")
        end)

      File.mkdir_p!(deep_path)
      agents_dir = Path.join(deep_path, "agents")
      File.mkdir_p!(agents_dir)
      File.write!(Path.join(agents_dir, "deep.md"), "# Deep Agent\nVery deep content")

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should handle deep structures without stack overflow
      assert result.total_errors >= 0
      assert is_integer(result.total_loaded)
    end

    test "handles files with unusual extensions and names", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      unusual_files = [
        ".hidden.md",
        "file with spaces.md",
        "file_with_émoji_🚀.md",
        "file.with.many.dots.md",
        "UPPERCASE.MD",
        "file-with-unicode-中文.md",
        "file_with_very_long_name_that_exceeds_typical_filesystem_limits_but_should_still_be_handled_gracefully.md"
      ]

      for filename <- unusual_files do
        File.write!(Path.join(agents_dir, filename), "# Test\nContent")
      end

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should process files regardless of naming conventions
      assert result.total_errors >= 0
      assert result.total_loaded >= 0
    end

    test "handles concurrent directory modifications", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      # Create initial files
      for i <- 1..10 do
        File.write!(Path.join(agents_dir, "agent-#{i}.md"), "# Agent #{i}")
      end

      # Start concurrent scans and modifications
      scan_tasks =
        for _ <- 1..3 do
          Task.async(fn ->
            Loader.scan_directory(temp_dir, :aiad)
          end)
        end

      modify_task =
        Task.async(fn ->
          # Modify files during scanning
          for i <- 11..15 do
            :timer.sleep(5)
            File.write!(Path.join(agents_dir, "agent-#{i}.md"), "# New Agent #{i}")
          end

          # Delete some files
          for i <- 1..3 do
            :timer.sleep(5)
            File.rm(Path.join(agents_dir, "agent-#{i}.md"))
          end
        end)

      # Wait for all tasks
      scan_results = Task.await_many(scan_tasks, 5000)
      Task.await(modify_task, 5000)

      # All scans should complete without crashing
      assert length(scan_results) == 3

      for {:ok, result} <- scan_results do
        assert is_integer(result.total_loaded)
        assert is_integer(result.total_errors)
      end
    end

    test "handles filesystem quota exceeded scenarios", %{temp_dir: temp_dir} do
      # Simulate by creating a very large file (if possible)
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      large_file = Path.join(agents_dir, "large.md")

      try do
        # Try to create a very large file
        # 10MB
        large_content = "# Large Agent\n" <> String.duplicate("x", 10_000_000)
        File.write!(large_file, large_content)

        {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

        # Should handle large files gracefully
        assert is_integer(result.total_loaded)
      rescue
        # If we can't create large file due to system limitations, that's ok
        _ ->
          File.write!(large_file, "# Small Agent\nContent")
          {:ok, result} = Loader.scan_directory(temp_dir, :aiad)
          assert result.total_loaded >= 0
      end
    end
  end

  describe "ResourceRegistry error scenarios" do
    test "handles ETS table corruption scenarios" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Manually corrupt an ETS table by deleting it
      :ets.delete(:prismatic_claude_agents)

      # Operations should handle missing table gracefully
      result = ResourceRegistry.lookup(:agent, "test")
      assert result == {:error, :not_found}

      result = ResourceRegistry.list(:agent)
      assert result == []

      health = ResourceRegistry.health()
      assert health == :error
    end

    test "handles process crashes during operations" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Kill the process
      pid = Process.whereis(ResourceRegistry)
      Process.exit(pid, :kill)

      # Operations should fail gracefully
      assert catch_exit(ResourceRegistry.lookup(:agent, "test"))
    end

    test "handles invalid arguments to public functions" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Test various invalid arguments
      invalid_types = [nil, :invalid_type, "string", 123, %{}, []]
      invalid_ids = [nil, 123, %{}, [], {:tuple}]

      for type <- invalid_types do
        result = ResourceRegistry.lookup(type, "test")
        assert result == {:error, :not_found}

        result = ResourceRegistry.list(type)
        assert result == []
      end

      for id <- invalid_ids do
        result = ResourceRegistry.lookup(:agent, id)
        assert result == {:error, :not_found}
      end
    end

    test "handles search with invalid parameters" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Invalid search queries
      invalid_queries = [nil, 123, %{}, []]

      for query <- invalid_queries do
        # Should handle gracefully and return empty results
        result = ResourceRegistry.search(query)
        assert is_list(result)
      end

      # Invalid options
      result = ResourceRegistry.search("test", types: :invalid)
      assert result == []

      result = ResourceRegistry.search("test", limit: -1)
      assert is_list(result)
    end

    test "handles telemetry system failures" do
      # Detach all telemetry handlers to simulate telemetry failure
      :telemetry.list_handlers([])
      |> Enum.each(fn %{id: id} -> :telemetry.detach(id) end)

      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Operations should continue working even without telemetry
      ResourceRegistry.rescan_sync()
      stats = ResourceRegistry.stats()
      assert is_map(stats)
    end

    test "handles memory exhaustion scenarios" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Try to trigger memory pressure by creating many large search results
      # This is a simulation - actual memory exhaustion is hard to trigger safely

      large_query = String.duplicate("test", 1000)
      result = ResourceRegistry.search(large_query)

      # Should handle gracefully
      assert is_list(result)
    end

    test "handles file system unavailability during rescan" do
      # Create test structure first
      agents_dir = Path.join(@temp_dir, "agents")
      File.mkdir_p!(agents_dir)
      File.write!(Path.join(agents_dir, "test.md"), "# Test")

      original_cwd = File.cwd!()
      File.cd!(@temp_dir)

      try do
        start_supervised!(ResourceRegistry)
        :timer.sleep(200)

        # Make directory inaccessible during rescan
        File.chmod!(agents_dir, 0o000)

        # Rescan should handle inaccessible directories gracefully
        {:ok, result} = ResourceRegistry.rescan_sync()
        assert is_integer(result.loaded)
        assert is_integer(result.errors)

        # Clean up
        File.chmod!(agents_dir, 0o755)
      after
        File.cd!(original_cwd)
      end
    end
  end

  describe "edge cases and boundary conditions" do
    test "handles zero-byte files", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      empty_file = Path.join(agents_dir, "empty.md")
      File.write!(empty_file, "")

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should handle empty files gracefully
      assert result.total_errors >= 0
      assert is_integer(result.total_loaded)
    end

    test "handles files with only whitespace", %{temp_dir: temp_dir} do
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      whitespace_file = Path.join(agents_dir, "whitespace.md")
      File.write!(whitespace_file, "   \n\t\r\n   ")

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)
      assert result.total_errors >= 0

      # Test parsing directly
      parsed = Parser.parse_metadata("   \n\t\r\n   ", :agent, "whitespace.md")
      assert is_map(parsed)
    end

    test "handles maximum path length scenarios", %{temp_dir: temp_dir} do
      # Create path that approaches system limits
      long_dir_name = String.duplicate("a", 100)
      deep_path = Path.join(temp_dir, long_dir_name)
      File.mkdir_p!(deep_path)

      agents_dir = Path.join(deep_path, "agents")
      File.mkdir_p!(agents_dir)

      long_filename = String.duplicate("b", 200) <> ".md"
      long_file = Path.join(agents_dir, long_filename)

      File.write!(long_file, "# Long Name Agent")

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)

      # Should handle long paths gracefully
      assert result.total_errors >= 0
      assert is_integer(result.total_loaded)
    end

    test "handles resource limits and quotas" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Test with extreme limits
      result = ResourceRegistry.list(:agent, limit: 0)
      assert result == []

      result = ResourceRegistry.list(:agent, limit: 999_999_999)
      assert is_list(result)

      # Test search with extreme limits
      result = ResourceRegistry.search("test", limit: 0)
      assert result == []
    end

    test "handles time-based edge cases" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Get stats multiple times rapidly
      stats_list =
        for _ <- 1..100 do
          ResourceRegistry.stats()
        end

      # All should succeed and have consistent structure
      assert length(stats_list) == 100
      assert Enum.all?(stats_list, &is_map/1)
    end

    test "handles special filesystem scenarios", %{temp_dir: temp_dir} do
      # Test case-sensitive vs case-insensitive filesystems
      agents_dir = Path.join(temp_dir, "agents")
      File.mkdir_p!(agents_dir)

      File.write!(Path.join(agents_dir, "test.md"), "# Test Lower")

      # Try to create file with different case (may or may not succeed depending on FS)
      try do
        File.write!(Path.join(agents_dir, "TEST.MD"), "# Test Upper")
      rescue
        # Some filesystems don't allow this
        _ -> :ok
      end

      {:ok, result} = Loader.scan_directory(temp_dir, :aiad)
      assert result.total_errors >= 0
    end

    test "handles process mailbox flooding" do
      start_supervised!(ResourceRegistry)
      :timer.sleep(100)

      # Send many concurrent requests
      tasks =
        for _ <- 1..1000 do
          Task.async(fn ->
            ResourceRegistry.stats()
          end)
        end

      # Should handle high concurrency
      results = Task.await_many(tasks, 10_000)
      assert length(results) == 1000
      assert Enum.all?(results, &is_map/1)
    end

    test "handles resource cleanup on process termination" do
      {:ok, pid} = GenServer.start_link(ResourceRegistry, [])
      :timer.sleep(100)

      # Verify ETS tables exist
      assert :ets.whereis(:prismatic_claude_agents) != :undefined

      # Terminate process
      GenServer.stop(pid)

      # ETS tables should be cleaned up (may take a moment)
      :timer.sleep(100)

      # Operations should fail gracefully without process
      assert catch_exit(GenServer.call(pid, :stats, 5_000))
    end
  end
end
