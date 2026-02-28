defmodule PrismaticAcademy.AIContentGeneratorTest do
  @moduledoc """
  Comprehensive tests for PrismaticAcademy.AIContentGenerator.

  Covers content generation across all target types, user levels, and formats,
  as well as example generation, learning paths, cache invalidation, and error cases.

  Note: These tests are NOT async because the ContentCache GenServer uses a
  named ETS table (:prismatic_academy_content_cache) that is shared state.
  """

  use ExUnit.Case, async: false

  alias PrismaticAcademy.AIContentGenerator
  alias PrismaticAcademy.AIContentGenerator.ContentCache
  alias PrismaticAcademy.LearnTarget

  setup do
    # Stop any existing ContentCache to avoid table ownership issues
    stop_cache_safely()

    # Brief pause to allow cleanup
    Process.sleep(10)

    {:ok, _pid} = ContentCache.start_link([])

    on_exit(fn ->
      stop_cache_safely()
    end)

    :ok
  end

  defp stop_cache_safely do
    case GenServer.whereis(ContentCache) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 5_000)
        catch
          :exit, _ -> :ok
        end
    end
  end

  # =========================================================================
  # generate_content/4 - Core generation
  # =========================================================================

  describe "generate_content/4 basic operation" do
    test "returns {:ok, content} with expected structure for glossary target" do
      target = LearnTarget.new(:glossary, "risk-scoring")
      assert {:ok, result} = AIContentGenerator.generate_content(target, :beginner, :tutorial)

      assert is_binary(result.title)
      assert is_binary(result.content)
      assert is_map(result.metadata)
      assert result.metadata.target_type == :glossary
      assert result.metadata.slug == "risk-scoring"
      assert result.metadata.user_level == :beginner
      assert result.metadata.format == :tutorial
      assert result.metadata.cache_hit == false
      assert is_integer(result.metadata.generation_time_ms)
      assert result.metadata.generation_time_ms >= 0
      assert is_integer(result.metadata.word_count)
      assert result.metadata.word_count > 0
      assert is_integer(result.metadata.section_count)
      assert result.metadata.section_count > 0
      assert %DateTime{} = result.metadata.generated_at
    end

    test "title reflects target type and slug" do
      target = LearnTarget.new(:glossary, "risk-scoring")
      {:ok, result} = AIContentGenerator.generate_content(target, :beginner, :tutorial)

      assert String.contains?(result.title, "Risk Scoring")
    end

    test "content is non-empty markdown" do
      target = LearnTarget.new(:concept, "evidence-synthesis")
      {:ok, result} = AIContentGenerator.generate_content(target, :intermediate, :reference)

      assert String.contains?(result.content, "#")
      assert String.length(result.content) > 100
    end

    test "default context parameter is empty map" do
      target = LearnTarget.new(:glossary, "test-term")
      assert {:ok, _result} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
    end

    test "custom context with focus_area adds focus section" do
      target = LearnTarget.new(:glossary, "test-term")
      context = %{focus_area: "security analysis"}

      {:ok, result} =
        AIContentGenerator.generate_content(target, :intermediate, :tutorial, context)

      assert String.contains?(result.content, "security analysis")
    end
  end

  describe "generate_content/4 across all target types" do
    for type <- [:glossary, :case, :lab, :prompt, :api_endpoint, :concept, :pattern, :algorithm] do
      test "generates content for #{type} type" do
        target = LearnTarget.new(unquote(type), "test-slug")

        assert {:ok, result} =
                 AIContentGenerator.generate_content(target, :intermediate, :tutorial)

        assert result.metadata.target_type == unquote(type)
        assert is_binary(result.title)
        assert String.length(result.content) > 0
      end
    end
  end

  describe "generate_content/4 across all user levels" do
    for level <- [:beginner, :intermediate, :advanced] do
      test "generates content for #{level} level" do
        target = LearnTarget.new(:glossary, "test-slug")

        assert {:ok, result} =
                 AIContentGenerator.generate_content(target, unquote(level), :tutorial)

        assert result.metadata.user_level == unquote(level)
      end
    end
  end

  describe "generate_content/4 across all formats" do
    for format <- [:tutorial, :reference, :interactive, :quick_start] do
      test "generates content in #{format} format" do
        target = LearnTarget.new(:glossary, "test-slug")

        assert {:ok, result} =
                 AIContentGenerator.generate_content(target, :beginner, unquote(format))

        assert result.metadata.format == unquote(format)
      end
    end

    test "tutorial format includes 'What You'll Learn' section" do
      target = LearnTarget.new(:glossary, "test-slug")
      {:ok, result} = AIContentGenerator.generate_content(target, :beginner, :tutorial)

      assert String.contains?(result.content, "What You'll Learn")
    end

    test "reference format includes 'Quick Reference' section" do
      target = LearnTarget.new(:glossary, "test-slug")
      {:ok, result} = AIContentGenerator.generate_content(target, :beginner, :reference)

      assert String.contains?(result.content, "Quick Reference")
    end

    test "interactive format includes 'Validation' section" do
      target = LearnTarget.new(:glossary, "test-slug")
      {:ok, result} = AIContentGenerator.generate_content(target, :beginner, :interactive)

      assert String.contains?(result.content, "Validation")
    end

    test "quick_start format includes 'Quick Start' in title and 'Fastest Path' section" do
      target = LearnTarget.new(:glossary, "test-slug")
      {:ok, result} = AIContentGenerator.generate_content(target, :beginner, :quick_start)

      assert String.contains?(result.content, "Quick Start")
      assert String.contains?(result.content, "Fastest Path")
    end
  end

  describe "generate_content/4 caching behavior" do
    test "second call returns cache_hit: true" do
      target = LearnTarget.new(:glossary, "cache-test")

      {:ok, first} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      assert first.metadata.cache_hit == false

      {:ok, second} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      assert second.metadata.cache_hit == true
    end

    test "cached content preserves title and content" do
      target = LearnTarget.new(:concept, "caching-test")

      {:ok, first} = AIContentGenerator.generate_content(target, :intermediate, :reference)
      {:ok, second} = AIContentGenerator.generate_content(target, :intermediate, :reference)

      assert first.title == second.title
      assert first.content == second.content
    end

    test "different levels produce different cache entries" do
      target = LearnTarget.new(:glossary, "level-cache-test")

      {:ok, beginner} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      {:ok, advanced} = AIContentGenerator.generate_content(target, :advanced, :tutorial)

      assert beginner.metadata.cache_hit == false
      assert advanced.metadata.cache_hit == false
      assert beginner.title != advanced.title
    end

    test "different formats produce different cache entries" do
      target = LearnTarget.new(:glossary, "format-cache-test")

      {:ok, tutorial} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      {:ok, reference} = AIContentGenerator.generate_content(target, :beginner, :reference)

      assert tutorial.metadata.cache_hit == false
      assert reference.metadata.cache_hit == false
      assert tutorial.content != reference.content
    end
  end

  # =========================================================================
  # generate_examples/2
  # =========================================================================

  describe "generate_examples/2" do
    test "returns {:ok, example_set} with expected structure" do
      target = LearnTarget.new(:api_endpoint, "perimeter-discover")
      assert {:ok, result} = AIContentGenerator.generate_examples(target, :beginner)

      assert is_list(result.examples)
      assert result.complexity_level == :beginner
      assert result.target_type == :api_endpoint
      assert result.total_examples == length(result.examples)
    end

    test "beginner level returns 2 examples" do
      target = LearnTarget.new(:glossary, "test-term")
      {:ok, result} = AIContentGenerator.generate_examples(target, :beginner)

      assert result.total_examples == 2
    end

    test "intermediate level returns 3 examples" do
      target = LearnTarget.new(:glossary, "test-term")
      {:ok, result} = AIContentGenerator.generate_examples(target, :intermediate)

      assert result.total_examples == 3
    end

    test "advanced level returns 4 examples" do
      target = LearnTarget.new(:glossary, "test-term")
      {:ok, result} = AIContentGenerator.generate_examples(target, :advanced)

      assert result.total_examples == 4
    end

    test "each example has title, code, and explanation fields" do
      target = LearnTarget.new(:pattern, "observer")
      {:ok, result} = AIContentGenerator.generate_examples(target, :intermediate)

      for example <- result.examples do
        assert is_binary(example.title)
        assert is_binary(example.code)
        assert is_binary(example.explanation)
        assert String.length(example.title) > 0
        assert String.length(example.code) > 0
        assert String.length(example.explanation) > 0
      end
    end

    test "api_endpoint examples contain curl commands for beginner" do
      target = LearnTarget.new(:api_endpoint, "health-check")
      {:ok, result} = AIContentGenerator.generate_examples(target, :beginner)

      first_example = List.first(result.examples)
      assert String.contains?(first_example.code, "curl")
    end

    for type <- [:glossary, :case, :lab, :prompt, :api_endpoint, :concept, :pattern, :algorithm] do
      test "generates examples for #{type} type" do
        target = LearnTarget.new(unquote(type), "example-slug")
        assert {:ok, result} = AIContentGenerator.generate_examples(target, :intermediate)

        assert result.target_type == unquote(type)
        assert result.total_examples > 0
      end
    end
  end

  # =========================================================================
  # generate_learning_path/2
  # =========================================================================

  describe "generate_learning_path/2" do
    test "returns {:ok, learning_path} with expected structure" do
      targets = [
        LearnTarget.new(:glossary, "risk-scoring"),
        LearnTarget.new(:pattern, "evidence-synthesis")
      ]

      assert {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      assert is_binary(path.path_id)
      assert String.starts_with?(path.path_id, "path_")
      assert is_binary(path.title)
      assert is_binary(path.description)
      assert is_list(path.steps)
      assert length(path.steps) == 2
      assert is_integer(path.total_estimated_minutes)
      assert path.total_estimated_minutes > 0
      assert is_list(path.difficulty_progression)
      assert length(path.difficulty_progression) == 2
    end

    test "returns {:error, :empty_targets} for empty list" do
      assert {:error, :empty_targets} = AIContentGenerator.generate_learning_path([], %{})
    end

    test "steps have correct order numbers" do
      targets = [
        LearnTarget.new(:glossary, "a"),
        LearnTarget.new(:concept, "b"),
        LearnTarget.new(:pattern, "c")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})
      orders = Enum.map(path.steps, & &1.order)
      assert orders == [1, 2, 3]
    end

    test "steps include learning_objectives" do
      targets = [LearnTarget.new(:glossary, "test-objective")]
      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      step = List.first(path.steps)
      assert is_list(step.learning_objectives)
      assert length(step.learning_objectives) > 0
    end

    test "steps include estimated_minutes" do
      targets = [LearnTarget.new(:case, "complex-case")]
      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      step = List.first(path.steps)
      assert is_integer(step.estimated_minutes)
      assert step.estimated_minutes > 0
    end

    test "total_estimated_minutes is sum of step durations" do
      targets = [
        LearnTarget.new(:glossary, "a"),
        LearnTarget.new(:case, "b")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})
      step_total = path.steps |> Enum.map(& &1.estimated_minutes) |> Enum.sum()
      assert path.total_estimated_minutes == step_total
    end

    test "user_profile level affects estimated durations" do
      targets = [LearnTarget.new(:algorithm, "sorting")]

      {:ok, beginner_path} =
        AIContentGenerator.generate_learning_path(targets, %{level: :beginner})

      {:ok, advanced_path} =
        AIContentGenerator.generate_learning_path(targets, %{level: :advanced})

      beginner_time = List.first(beginner_path.steps).estimated_minutes
      advanced_time = List.first(advanced_path.steps).estimated_minutes

      # Beginners take longer than advanced users
      assert beginner_time > advanced_time
    end

    test "targets are sorted by complexity (glossary before algorithm)" do
      targets = [
        LearnTarget.new(:algorithm, "complex-algo"),
        LearnTarget.new(:glossary, "simple-term")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      first_step = List.first(path.steps)
      assert first_step.target.type == :glossary
    end

    test "single-type path title contains type name" do
      targets = [
        LearnTarget.new(:glossary, "term-a"),
        LearnTarget.new(:glossary, "term-b")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})
      assert String.contains?(path.title, "Glossary")
    end

    test "multi-type path title contains 'Related Topics'" do
      targets = [
        LearnTarget.new(:glossary, "term"),
        LearnTarget.new(:pattern, "observer")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})
      assert String.contains?(path.title, "Related Topics")
    end

    test "description includes level label and target count" do
      targets = [
        LearnTarget.new(:glossary, "a"),
        LearnTarget.new(:concept, "b")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{level: :beginner})
      assert String.contains?(path.description, "Beginner")
      assert String.contains?(path.description, "2 topics")
    end

    test "single-target description uses singular 'topic'" do
      targets = [LearnTarget.new(:glossary, "only")]
      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})
      assert String.contains?(path.description, "1 topic")
      refute String.contains?(path.description, "1 topics")
    end

    test "difficulty progression contains valid levels" do
      targets = [
        LearnTarget.new(:glossary, "a"),
        LearnTarget.new(:algorithm, "b"),
        LearnTarget.new(:case, "c")
      ]

      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})

      for difficulty <- path.difficulty_progression do
        assert difficulty in [:beginner, :intermediate, :advanced]
      end
    end

    test "path_id is unique between calls" do
      targets = [LearnTarget.new(:glossary, "unique-test")]

      {:ok, path1} = AIContentGenerator.generate_learning_path(targets, %{})
      {:ok, path2} = AIContentGenerator.generate_learning_path(targets, %{})

      assert path1.path_id != path2.path_id
    end

    test "default user level is intermediate when not specified" do
      targets = [LearnTarget.new(:glossary, "default-level")]
      {:ok, path} = AIContentGenerator.generate_learning_path(targets, %{})
      assert String.contains?(path.description, "Intermediate")
    end
  end

  # =========================================================================
  # invalidate_cache/1
  # =========================================================================

  describe "invalidate_cache/1" do
    test "returns :ok" do
      target = LearnTarget.new(:glossary, "invalidate-test")
      assert :ok = AIContentGenerator.invalidate_cache(target)
    end

    test "removes cached content so next call is a cache miss" do
      target = LearnTarget.new(:glossary, "invalidate-hit-test")

      {:ok, first} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      assert first.metadata.cache_hit == false

      {:ok, cached} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      assert cached.metadata.cache_hit == true

      :ok = AIContentGenerator.invalidate_cache(target)

      {:ok, after_invalidation} =
        AIContentGenerator.generate_content(target, :beginner, :tutorial)

      assert after_invalidation.metadata.cache_hit == false
    end

    test "invalidates all level and format combinations" do
      target = LearnTarget.new(:glossary, "full-invalidation-test")

      # Populate cache for two different combinations
      {:ok, _} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      {:ok, _} = AIContentGenerator.generate_content(target, :advanced, :reference)

      # Verify they are cached
      {:ok, cached1} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      {:ok, cached2} = AIContentGenerator.generate_content(target, :advanced, :reference)
      assert cached1.metadata.cache_hit == true
      assert cached2.metadata.cache_hit == true

      # Invalidate
      :ok = AIContentGenerator.invalidate_cache(target)

      # Verify cache miss for both
      {:ok, fresh1} = AIContentGenerator.generate_content(target, :beginner, :tutorial)
      {:ok, fresh2} = AIContentGenerator.generate_content(target, :advanced, :reference)
      assert fresh1.metadata.cache_hit == false
      assert fresh2.metadata.cache_hit == false
    end
  end
end

defmodule PrismaticAcademy.AIContentGenerator.ContentCacheTest do
  @moduledoc """
  Comprehensive tests for PrismaticAcademy.AIContentGenerator.ContentCache.

  Tests ETS-backed caching with TTL expiration, put/get operations, statistics,
  concurrent access, and cleanup behavior.

  These tests are NOT async because they share the named ETS table and GenServer.
  """

  use ExUnit.Case, async: false

  alias PrismaticAcademy.AIContentGenerator.ContentCache

  setup do
    # Stop any existing ContentCache to avoid table ownership issues
    stop_cache_safely()

    # Brief pause to allow cleanup
    Process.sleep(10)

    {:ok, pid} = ContentCache.start_link([])

    on_exit(fn ->
      stop_cache_safely()
    end)

    %{cache_pid: pid}
  end

  defp stop_cache_safely do
    case GenServer.whereis(ContentCache) do
      nil ->
        :ok

      pid ->
        try do
          GenServer.stop(pid, :normal, 5_000)
        catch
          :exit, _ -> :ok
        end
    end
  end

  # =========================================================================
  # put/3 and get/1
  # =========================================================================

  describe "put/2 and get/1 basic operations" do
    test "put returns :ok" do
      assert :ok = ContentCache.put("test-key", %{data: "value"})
    end

    test "get returns {:ok, value} for existing key" do
      ContentCache.put("existing", %{title: "Test"})
      assert {:ok, %{title: "Test"}} = ContentCache.get("existing")
    end

    test "get returns :miss for nonexistent key" do
      assert :miss = ContentCache.get("nonexistent-key-abc123")
    end

    test "put overwrites existing value" do
      ContentCache.put("overwrite", %{version: 1})
      ContentCache.put("overwrite", %{version: 2})

      {:ok, result} = ContentCache.get("overwrite")
      assert result.version == 2
    end

    test "multiple keys stored independently" do
      ContentCache.put("key-a", %{name: "A"})
      ContentCache.put("key-b", %{name: "B"})

      assert {:ok, %{name: "A"}} = ContentCache.get("key-a")
      assert {:ok, %{name: "B"}} = ContentCache.get("key-b")
    end

    test "stores complex nested map values" do
      value = %{
        title: "Complex",
        metadata: %{nested: true, depth: 3},
        items: [1, 2, 3]
      }

      ContentCache.put("complex", value)
      {:ok, retrieved} = ContentCache.get("complex")

      assert retrieved == value
    end
  end

  # =========================================================================
  # TTL expiration
  # =========================================================================

  describe "TTL expiration behavior" do
    test "entry expires after custom TTL" do
      # Use a very short TTL (50ms)
      ContentCache.put("short-lived", %{data: "ephemeral"}, 50)

      # Should be available immediately
      assert {:ok, _} = ContentCache.get("short-lived")

      # Wait for expiration
      Process.sleep(60)

      # Should be expired
      assert :miss = ContentCache.get("short-lived")
    end

    test "entry is available before TTL expires" do
      ContentCache.put("long-lived", %{data: "persistent"}, 5_000)

      # Check immediately
      assert {:ok, %{data: "persistent"}} = ContentCache.get("long-lived")

      # Check after short wait
      Process.sleep(10)
      assert {:ok, %{data: "persistent"}} = ContentCache.get("long-lived")
    end

    test "expired entry triggers lazy deletion on read" do
      ContentCache.put("lazy-delete", %{data: "test"}, 30)

      Process.sleep(40)

      # First get should trigger deletion and return :miss
      assert :miss = ContentCache.get("lazy-delete")

      # Verify stats reflect the deletion
      stats = ContentCache.stats()
      # Entry should be removed from stats count
      refute stats.total_entries > 0 and
               :ets.lookup(:prismatic_academy_content_cache, "lazy-delete") != []
    end
  end

  # =========================================================================
  # put/3 with custom TTL
  # =========================================================================

  describe "put/3 with custom TTL" do
    test "accepts custom TTL in milliseconds" do
      assert :ok = ContentCache.put("custom-ttl", %{data: "test"}, 10_000)
      assert {:ok, _} = ContentCache.get("custom-ttl")
    end

    test "zero TTL entry expires immediately" do
      ContentCache.put("zero-ttl", %{data: "instant"}, 0)

      # Even with zero TTL, entry might still be readable if system time
      # hasn't advanced. Give a tiny pause.
      Process.sleep(1)

      assert :miss = ContentCache.get("zero-ttl")
    end
  end

  # =========================================================================
  # delete/1
  # =========================================================================

  describe "delete/1" do
    test "returns :ok for existing key" do
      ContentCache.put("to-delete", %{data: "test"})
      assert :ok = ContentCache.delete("to-delete")
    end

    test "returns :ok for nonexistent key" do
      assert :ok = ContentCache.delete("never-existed")
    end

    test "deleted key returns :miss on get" do
      ContentCache.put("delete-test", %{data: "before"})
      assert {:ok, _} = ContentCache.get("delete-test")

      ContentCache.delete("delete-test")
      assert :miss = ContentCache.get("delete-test")
    end
  end

  # =========================================================================
  # clear/0
  # =========================================================================

  describe "clear/0" do
    test "returns :ok" do
      assert :ok = ContentCache.clear()
    end

    test "removes all entries" do
      ContentCache.put("clear-a", %{data: "a"})
      ContentCache.put("clear-b", %{data: "b"})
      ContentCache.put("clear-c", %{data: "c"})

      ContentCache.clear()

      assert :miss = ContentCache.get("clear-a")
      assert :miss = ContentCache.get("clear-b")
      assert :miss = ContentCache.get("clear-c")
    end

    test "stats show zero entries after clear" do
      ContentCache.put("pre-clear", %{data: "test"})
      ContentCache.clear()

      stats = ContentCache.stats()
      assert stats.total_entries == 0
    end
  end

  # =========================================================================
  # stats/0
  # =========================================================================

  describe "stats/0" do
    test "returns map with total_entries and memory_bytes" do
      stats = ContentCache.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_entries)
      assert Map.has_key?(stats, :memory_bytes)
    end

    test "empty cache reports zero entries" do
      stats = ContentCache.stats()
      assert stats.total_entries == 0
    end

    test "reports correct entry count after inserts" do
      ContentCache.put("stats-a", %{data: "a"})
      ContentCache.put("stats-b", %{data: "b"})

      stats = ContentCache.stats()
      assert stats.total_entries == 2
    end

    test "memory_bytes is positive for non-empty cache" do
      ContentCache.put("memory-test", %{data: String.duplicate("x", 1000)})

      stats = ContentCache.stats()
      assert stats.memory_bytes > 0
    end

    test "entry count decreases after delete" do
      ContentCache.put("count-a", %{data: "a"})
      ContentCache.put("count-b", %{data: "b"})

      assert ContentCache.stats().total_entries == 2

      ContentCache.delete("count-a")

      assert ContentCache.stats().total_entries == 1
    end
  end

  # =========================================================================
  # GenServer init/1
  # =========================================================================

  describe "init/1 and start_link/1" do
    test "ETS table is created on start", %{cache_pid: pid} do
      assert is_pid(pid)
      assert Process.alive?(pid)
      assert :ets.whereis(:prismatic_academy_content_cache) != :undefined
    end

    test "accepts custom ttl_ms option" do
      # Stop existing to test custom opts
      stop_cache_safely()
      Process.sleep(10)

      {:ok, pid} = ContentCache.start_link(ttl_ms: 1_000)
      assert Process.alive?(pid)
    end
  end

  # =========================================================================
  # Cleanup via handle_info
  # =========================================================================

  describe "periodic cleanup" do
    test "cleanup message removes expired entries" do
      # Insert an entry with very short TTL
      ContentCache.put("cleanup-target", %{data: "will-expire"}, 30)

      # Verify entry exists
      assert {:ok, _} = ContentCache.get("cleanup-target")

      # Wait for expiration
      Process.sleep(40)

      # Trigger cleanup manually by sending the message
      send(GenServer.whereis(ContentCache), :cleanup_expired)

      # Give GenServer time to process
      Process.sleep(20)

      # Verify cleanup occurred (lazy deletion would also catch this,
      # but cleanup should have proactively removed it)
      stats = ContentCache.stats()
      assert stats.total_entries == 0
    end

    test "cleanup does not remove non-expired entries" do
      ContentCache.put("keep-alive", %{data: "persist"}, 60_000)

      # Trigger cleanup
      send(GenServer.whereis(ContentCache), :cleanup_expired)
      Process.sleep(20)

      assert {:ok, %{data: "persist"}} = ContentCache.get("keep-alive")
    end
  end

  # =========================================================================
  # Concurrent access patterns
  # =========================================================================

  describe "concurrent access" do
    test "multiple processes can write and read without errors" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            key = "concurrent-#{i}"
            ContentCache.put(key, %{index: i})
            Process.sleep(:rand.uniform(5))
            ContentCache.get(key)
          end)
        end

      results = Task.await_many(tasks, 5_000)

      for {result, i} <- Enum.with_index(results, 1) do
        assert {:ok, %{index: ^i}} = result
      end
    end

    test "concurrent reads of same key return consistent data" do
      ContentCache.put("shared", %{value: "stable"})

      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            ContentCache.get("shared")
          end)
        end

      results = Task.await_many(tasks, 5_000)

      for result <- results do
        assert {:ok, %{value: "stable"}} = result
      end
    end
  end

  # =========================================================================
  # Edge cases / safety
  # =========================================================================

  describe "safety when table does not exist" do
    test "stats returns zero counts when table is missing" do
      # Stop cache to remove table
      stop_cache_safely()
      Process.sleep(10)

      stats = ContentCache.stats()
      assert stats.total_entries == 0
      assert stats.memory_bytes == 0

      # Restart for cleanup handler
      {:ok, _} = ContentCache.start_link([])
    end

    test "get returns :miss when table is missing" do
      stop_cache_safely()
      Process.sleep(10)

      assert :miss = ContentCache.get("orphan-key")

      {:ok, _} = ContentCache.start_link([])
    end

    test "put is safe when table is missing" do
      stop_cache_safely()
      Process.sleep(10)

      # Should not crash
      assert :ok = ContentCache.put("orphan-put", %{data: "test"})

      {:ok, _} = ContentCache.start_link([])
    end

    test "delete is safe when table is missing" do
      stop_cache_safely()
      Process.sleep(10)

      assert :ok = ContentCache.delete("orphan-delete")

      {:ok, _} = ContentCache.start_link([])
    end

    test "clear is safe when table is missing" do
      stop_cache_safely()
      Process.sleep(10)

      assert :ok = ContentCache.clear()

      {:ok, _} = ContentCache.start_link([])
    end
  end
end
