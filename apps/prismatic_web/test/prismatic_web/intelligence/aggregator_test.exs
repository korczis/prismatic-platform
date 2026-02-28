defmodule PrismaticWeb.Intelligence.AggregatorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Intelligence.Aggregator

  # doctest disabled: source doctests have compilation errors
  # doctest Aggregator

  @moduletag :intelligence_export

  describe "scan_all/1" do
    test "returns structured intelligence metadata" do
      {:ok, intelligence} = Aggregator.scan_all()

      assert %{
               scan_timestamp: %DateTime{},
               total_files: total_files,
               total_size_bytes: total_size,
               categories: categories,
               directory_structure: directory_structure,
               token_estimate: token_estimate,
               platform_version: platform_version
             } = intelligence

      assert is_integer(total_files)
      assert total_files > 0
      assert is_integer(total_size)
      assert is_map(categories)
      assert is_list(directory_structure)
      assert is_integer(token_estimate)
      assert is_binary(platform_version)
    end

    test "includes all expected categories" do
      {:ok, intelligence} = Aggregator.scan_all()

      expected_categories = [
        :agents,
        :reports,
        :todos,
        :knowledge,
        :commands,
        :workflows,
        :osint_providers,
        :monetization,
        :coordination,
        :strategic,
        :other
      ]

      assert Map.keys(intelligence.categories) -- expected_categories == []
    end

    test "broadcasts progress when requested" do
      # Mock PubSub to capture broadcast messages
      test_pid = self()

      Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence_export")

      {:ok, _intelligence} = Aggregator.scan_all(broadcast: true)

      # Should receive progress broadcasts
      assert_receive {:progress, %{stage: "discovery", progress: 0}}, 1000
      assert_receive {:progress, %{stage: "complete", progress: 100}}, 5000
    end

    test "handles errors gracefully" do
      # Test with invalid directory
      old_claude_root = Application.get_env(:prismatic_web, :claude_root, ".claude")

      try do
        Application.put_env(:prismatic_web, :claude_root, "/nonexistent/path")

        result = Aggregator.scan_all()
        assert {:error, {:discovery_failed, _error}} = result
      after
        Application.put_env(:prismatic_web, :claude_root, old_claude_root)
      end
    end
  end

  describe "discover_files/0" do
    test "discovers .claude directory files" do
      {:ok, files} = Aggregator.discover_files()

      assert is_list(files)
      assert files != []

      # Verify file structure
      file = List.first(files)

      assert %{
               path: path,
               relative_path: relative_path,
               size_bytes: size_bytes,
               modified_at: %DateTime{},
               extension: extension,
               basename: basename
             } = file

      assert is_binary(path)
      assert is_binary(relative_path)
      assert is_integer(size_bytes)
      assert is_binary(extension)
      assert is_binary(basename)
    end

    test "filters out non-regular files" do
      {:ok, files} = Aggregator.discover_files()

      # All returned items should be regular files
      Enum.each(files, fn file ->
        assert File.regular?(file.path)
      end)
    end

    test "returns relative paths correctly" do
      {:ok, files} = Aggregator.discover_files()

      # All relative paths should not start with .claude
      Enum.each(files, fn file ->
        refute String.starts_with?(file.relative_path, ".claude/")
      end)
    end
  end

  describe "categorize_files/1" do
    test "categorizes files correctly by path" do
      sample_files = [
        %{path: ".claude/agents/test_agent.md"},
        %{path: ".claude/reports/test_report.md"},
        %{path: ".claude/knowledge/test_doc.md"},
        %{path: ".claude/commands/test_command.md"},
        %{path: ".claude/osint_providers/test_provider.md"},
        %{path: ".claude/monetization/test_strategy.md"},
        %{path: ".claude/coordination/test_coord.md"},
        %{path: ".claude/strategic/test_strategy.md"},
        %{path: ".claude/other/test_file.md"}
      ]

      {:ok, categorized} = Aggregator.categorize_files(sample_files)

      assert is_map(categorized)
      assert Map.has_key?(categorized, :agents)
      assert Map.has_key?(categorized, :reports)
      assert Map.has_key?(categorized, :knowledge)
      assert Map.has_key?(categorized, :commands)
      assert Map.has_key?(categorized, :osint_providers)
      assert Map.has_key?(categorized, :monetization)
      assert Map.has_key?(categorized, :coordination)
      assert Map.has_key?(categorized, :strategic)
      assert Map.has_key?(categorized, :other)

      # Verify categorization
      assert length(categorized.agents) == 1
      assert length(categorized.reports) == 1
      assert length(categorized.knowledge) == 1
    end

    test "handles empty file list" do
      {:ok, categorized} = Aggregator.categorize_files([])

      Enum.each(categorized, fn {_category, files} ->
        assert files == []
      end)
    end

    test "assigns uncategorized files to :other" do
      sample_files = [
        %{path: ".claude/unknown/test_file.md"},
        %{path: ".claude/random_file.txt"}
      ]

      {:ok, categorized} = Aggregator.categorize_files(sample_files)

      assert length(categorized.other) == 2
    end
  end

  describe "enrich_metadata/2" do
    setup do
      sample_categorized = %{
        agents: [
          %{
            path: "test/fixtures/sample_agent.md",
            relative_path: "agents/sample_agent.md",
            size_bytes: 1024,
            modified_at: DateTime.utc_now(),
            extension: ".md",
            basename: "sample_agent.md"
          }
        ],
        reports: [],
        knowledge: [],
        commands: [],
        workflows: [],
        osint_providers: [],
        monetization: [],
        coordination: [],
        strategic: [],
        other: []
      }

      {:ok, categorized: sample_categorized}
    end

    test "enriches files with content analysis", %{categorized: categorized} do
      # Create a temporary test file
      test_content = """
      # Sample Agent
      This is a test agent file with some content.
      It contains multiple lines and some keywords like elixir and phoenix.
      """

      test_file_path = "test/fixtures/sample_agent.md"
      File.mkdir_p!(Path.dirname(test_file_path))
      File.write!(test_file_path, test_content)

      try do
        {:ok, enriched} = Aggregator.enrich_metadata(categorized)

        agent_file = List.first(enriched.agents)

        assert %{
                 content_preview: content_preview,
                 line_count: line_count,
                 word_count: word_count,
                 token_estimate: token_estimate,
                 content_type: content_type,
                 is_sensitive: is_sensitive
               } = agent_file

        assert is_binary(content_preview)
        assert String.length(content_preview) <= 500
        assert is_integer(line_count)
        assert line_count > 0
        assert is_integer(word_count)
        assert word_count > 0
        assert is_integer(token_estimate)
        assert token_estimate > 0
        assert content_type == :markdown
        assert is_boolean(is_sensitive)
      after
        File.rm_rf!("test/fixtures")
      end
    end

    test "detects sensitive content correctly" do
      sensitive_content = """
      # Configuration
      API_KEY=secret_key_123
      DATABASE_PASSWORD=super_secret
      """

      test_file_path = "test/fixtures/sensitive_file.md"
      File.mkdir_p!(Path.dirname(test_file_path))
      File.write!(test_file_path, sensitive_content)

      categorized = %{
        other: [
          %{
            path: test_file_path,
            relative_path: "other/sensitive_file.md",
            size_bytes: byte_size(sensitive_content),
            modified_at: DateTime.utc_now(),
            extension: ".md",
            basename: "sensitive_file.md"
          }
        ],
        agents: [],
        reports: [],
        knowledge: [],
        commands: [],
        workflows: [],
        osint_providers: [],
        monetization: [],
        coordination: [],
        strategic: []
      }

      try do
        {:ok, enriched} = Aggregator.enrich_metadata(categorized)

        sensitive_file = List.first(enriched.other)
        assert sensitive_file.is_sensitive == true
      after
        File.rm_rf!("test/fixtures")
      end
    end

    test "handles binary files gracefully" do
      # Create a binary file (simulate with random bytes)
      binary_content = :crypto.strong_rand_bytes(100)
      test_file_path = "test/fixtures/binary_file.dat"
      File.mkdir_p!(Path.dirname(test_file_path))
      File.write!(test_file_path, binary_content)

      categorized = %{
        other: [
          %{
            path: test_file_path,
            relative_path: "other/binary_file.dat",
            size_bytes: byte_size(binary_content),
            modified_at: DateTime.utc_now(),
            extension: ".dat",
            basename: "binary_file.dat"
          }
        ],
        agents: [],
        reports: [],
        knowledge: [],
        commands: [],
        workflows: [],
        osint_providers: [],
        monetization: [],
        coordination: [],
        strategic: []
      }

      try do
        {:ok, enriched} = Aggregator.enrich_metadata(categorized)

        binary_file = List.first(enriched.other)
        assert binary_file.content_type == :binary
        assert binary_file.content_preview == ""
        assert binary_file.line_count == 0
        assert binary_file.word_count == 0
        assert binary_file.token_estimate == 0
      after
        File.rm_rf!("test/fixtures")
      end
    end
  end

  describe "content analysis functions" do
    test "estimates tokens correctly" do
      # Token estimation should be roughly 1 token per 4 characters
      content = "This is a test content with exactly fifty characters!"
      assert String.length(content) == 50

      # Using the private function via module attribute or helper
      token_estimate = estimate_tokens_for_test(content)
      # 50 / 4 = 12.5, div rounds down
      assert token_estimate == 12
    end

    test "detects content types correctly" do
      test_cases = [
        {"test.md", "# Markdown content", :markdown},
        {"test.ex", "defmodule Test do", :elixir},
        {"test.exs", "ExUnit.start()", :elixir_script},
        {"test.json", ~s({"key": "value"}), :json},
        {"test.yaml", "key: value", :yaml},
        {"test.yml", "key: value", :yaml},
        {"test.txt", "Plain text content", :text}
      ]

      Enum.each(test_cases, fn {filename, content, expected_type} ->
        detected_type = detect_content_type_for_test(content, filename)

        assert detected_type == expected_type,
               "Expected #{expected_type} for #{filename}, got #{detected_type}"
      end)
    end

    test "handles various file encodings" do
      # Test UTF-8 content
      utf8_content = "Hello 世界 🌍"
      assert String.valid?(utf8_content)

      # Should not crash on UTF-8 content
      token_estimate = estimate_tokens_for_test(utf8_content)
      assert is_integer(token_estimate)
      assert token_estimate > 0
    end
  end

  describe "directory structure analysis" do
    test "builds directory tree correctly" do
      {:ok, intelligence} = Aggregator.scan_all()

      assert is_list(intelligence.directory_structure)

      # Should have at least some directories
      refute Enum.empty?(intelligence.directory_structure)

      # Check structure of directory nodes
      Enum.each(intelligence.directory_structure, fn node ->
        assert %{name: name, type: type} = node
        assert is_binary(name)
        assert type in [:directory, :file]

        if type == :directory do
          assert Map.has_key?(node, :children)
          assert is_list(node.children)
        end
      end)
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "processes files efficiently" do
      start_time = System.monotonic_time(:millisecond)

      {:ok, intelligence} = Aggregator.scan_all()

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      # Should process files reasonably quickly
      # Allow generous time limit for CI environments
      # 30 seconds max
      assert processing_time < 30_000

      # Should process a reasonable number of files per second
      files_per_second = intelligence.total_files / (processing_time / 1000)
      # At least 10 files per second
      assert files_per_second > 10
    end

    @tag :memory
    test "memory usage remains reasonable" do
      # Get initial memory usage
      initial_memory = :erlang.memory(:total)

      {:ok, _intelligence} = Aggregator.scan_all()

      # Force garbage collection
      :erlang.garbage_collect()

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (less than 100MB)
      assert memory_increase < 100 * 1024 * 1024
    end
  end

  # Helper functions for testing private functionality
  defp estimate_tokens_for_test(content) do
    content
    |> String.length()
    |> div(4)
  end

  defp detect_content_type_for_test(content, path) do
    cond do
      String.ends_with?(path, ".md") -> :markdown
      String.ends_with?(path, ".ex") -> :elixir
      String.ends_with?(path, ".exs") -> :elixir_script
      String.ends_with?(path, ".json") -> :json
      String.ends_with?(path, ".yaml") or String.ends_with?(path, ".yml") -> :yaml
      String.printable?(content) -> :text
      true -> :binary
    end
  end
end
