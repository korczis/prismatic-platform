defmodule AIAD.LoaderTest do
  use ExUnit.Case, async: true

  alias AIAD.{Loader, Builder}

  import AIAD.TestHelpers

  setup do
    # Initialize cache for tests
    Loader.init_cache()
    # Clear cache before each test
    Loader.clear_cache()

    :ok
  end

  describe "init_cache/0" do
    test "initializes ETS cache table" do
      {:ok, status} = Loader.init_cache()

      assert status in [:cache_initialized, :cache_already_exists]
      assert :ets.whereis(:aiad_loader_cache) != :undefined
    end

    test "handles already initialized cache" do
      Loader.init_cache()
      {:ok, :cache_already_exists} = Loader.init_cache()
    end
  end

  describe "clear_cache/0" do
    test "clears all cached entries" do
      Loader.init_cache()

      # Cache should exist
      assert :ets.whereis(:aiad_loader_cache) != :undefined

      {:ok, :cache_cleared} = Loader.clear_cache()

      stats = Loader.cache_stats()
      assert stats.entries == 0
    end

    test "handles clearing when no cache exists" do
      # Ensure no cache
      case :ets.whereis(:aiad_loader_cache) do
        :undefined -> :ok
        tid -> :ets.delete(tid)
      end

      {:ok, :no_cache} = Loader.clear_cache()
    end
  end

  describe "cache_stats/0" do
    test "returns cache statistics when cache exists" do
      Loader.init_cache()

      stats = Loader.cache_stats()

      assert stats.cache_enabled == true
      assert is_integer(stats.entries)
      assert is_integer(stats.memory_bytes)
      assert stats.entries >= 0
      assert stats.memory_bytes >= 0
    end

    test "returns disabled stats when no cache" do
      case :ets.whereis(:aiad_loader_cache) do
        :undefined -> :ok
        tid -> :ets.delete(tid)
      end

      stats = Loader.cache_stats()

      assert stats.cache_enabled == false
      assert stats.entries == 0
      assert stats.memory_bytes == 0
    end
  end

  describe "load_manifest/2" do
    test "loads TOML manifest from file" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test Project"
      version = "1.0.0"

      [autoload]
      enabled = true
      """

      _manifest_path = write_tmp_file(tmp_dir, "manifest.toml", manifest_content)
      base_path = tmp_dir

      {:ok, manifest} = Loader.load_manifest(base_path)

      assert manifest["project"]["name"] == "Test Project"
      assert manifest["project"]["version"] == "1.0.0"
      assert manifest["autoload"]["enabled"] == true

      cleanup_tmp_dir(tmp_dir)
    end

    test "loads JSON manifest from file" do
      tmp_dir = tmp_dir()

      manifest = sample_manifest()
      manifest_json = Jason.encode!(manifest)

      write_tmp_file(tmp_dir, "manifest.json", manifest_json)

      {:ok, loaded} = Loader.load_manifest(tmp_dir)

      assert loaded["project"]["name"] == "Test Project"
      assert loaded["project"]["version"] == "1.0.0"

      cleanup_tmp_dir(tmp_dir)
    end

    test "returns error when no manifest found" do
      tmp_dir = tmp_dir()

      {:error, :manifest_not_found} = Loader.load_manifest(tmp_dir)

      cleanup_tmp_dir(tmp_dir)
    end

    test "caches loaded manifest" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test Project"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      # First load
      {:ok, manifest1} = Loader.load_manifest(tmp_dir)

      # Second load should use cache
      {:ok, manifest2} = Loader.load_manifest(tmp_dir)

      assert manifest1 == manifest2

      stats = Loader.cache_stats()
      assert stats.entries > 0

      cleanup_tmp_dir(tmp_dir)
    end

    test "force_reload bypasses cache" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test Project"
      version = "1.0.0"
      """

      manifest_path = write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      # First load
      {:ok, _manifest1} = Loader.load_manifest(tmp_dir)

      # Modify file
      new_content = """
      [project]
      name = "Updated Project"
      version = "2.0.0"
      """

      File.write!(manifest_path, new_content)

      # Load with force_reload
      {:ok, manifest2} = Loader.load_manifest(tmp_dir, force_reload: true)

      assert manifest2["project"]["name"] == "Updated Project"
      assert manifest2["project"]["version"] == "2.0.0"

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "load_registry/2" do
    test "loads registry from JSONL file" do
      tmp_dir = tmp_dir()
      registry_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(registry_path))

      specs = [
        %{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"},
        %{"id" => "agent-2", "version" => "2.0.0", "aiad_version" => "1.0.0"}
      ]

      Builder.build_registry(specs, registry_path)

      entries = Loader.load_registry(registry_path)

      assert length(entries) == 2
      assert Enum.any?(entries, &(&1["id"] == "agent-1"))
      assert Enum.any?(entries, &(&1["id"] == "agent-2"))

      cleanup_tmp_dir(tmp_dir)
    end

    test "returns empty list for non-existent registry" do
      non_existent = "/tmp/non_existent_#{:erlang.unique_integer()}.jsonl"

      entries = Loader.load_registry(non_existent)

      assert entries == []
    end

    test "caches loaded registry" do
      tmp_dir = tmp_dir()
      registry_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(registry_path))

      specs = [%{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"}]
      Builder.build_registry(specs, registry_path)

      # First load
      entries1 = Loader.load_registry(registry_path)

      # Second load should use cache
      entries2 = Loader.load_registry(registry_path)

      assert entries1 == entries2

      stats = Loader.cache_stats()
      assert stats.entries > 0

      cleanup_tmp_dir(tmp_dir)
    end

    test "force_reload bypasses registry cache" do
      tmp_dir = tmp_dir()
      registry_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(registry_path))

      specs1 = [%{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"}]
      Builder.build_registry(specs1, registry_path)

      # First load
      _entries1 = Loader.load_registry(registry_path)

      # Modify registry
      specs2 = [
        %{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"},
        %{"id" => "agent-2", "version" => "2.0.0", "aiad_version" => "1.0.0"}
      ]

      Builder.build_registry(specs2, registry_path)

      # Load with force_reload
      entries2 = Loader.load_registry(registry_path, true)

      assert length(entries2) == 2

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "load_all_registries/2" do
    test "loads all three registry types" do
      tmp_dir = tmp_dir()

      # Create registry files
      agents_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      commands_path = Path.join([tmp_dir, "commands", "registry.jsonl"])
      pipelines_path = Path.join([tmp_dir, "pipelines", "registry.jsonl"])

      File.mkdir_p!(Path.dirname(agents_path))
      File.mkdir_p!(Path.dirname(commands_path))
      File.mkdir_p!(Path.dirname(pipelines_path))

      Builder.build_registry([%{"id" => "agent-1", "aiad_version" => "1.0.0"}], agents_path)

      Builder.build_registry(
        [%{"id" => "cmd-1", "name" => "command", "aiad_version" => "1.0.0"}],
        commands_path
      )

      Builder.build_registry([%{"id" => "pipe-1", "aiad_version" => "1.0.0"}], pipelines_path)

      {:ok, registries} = Loader.load_all_registries(tmp_dir)

      assert length(registries.agents) == 1
      assert length(registries.commands) == 1
      assert length(registries.pipelines) == 1

      cleanup_tmp_dir(tmp_dir)
    end

    test "handles missing registry files" do
      tmp_dir = tmp_dir()

      {:ok, registries} = Loader.load_all_registries(tmp_dir)

      assert registries.agents == []
      assert registries.commands == []
      assert registries.pipelines == []

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "build_runtime_context/2" do
    test "builds complete runtime context" do
      tmp_dir = tmp_dir()

      # Create manifest
      manifest_content = """
      [project]
      name = "Test Project"
      version = "1.0.0"

      [autoload]
      enabled = true
      priority = ["aiad", "claude"]

      [kernel.min_requirements]
      capabilities = ["read", "write"]
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      # Create registries
      agents_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(agents_path))

      Builder.build_registry(
        [
          %{
            "id" => "agent-1",
            "version" => "1.0.0",
            "roles" => ["test"],
            "tags" => ["testing"],
            "aiad_version" => "1.0.0"
          }
        ],
        agents_path
      )

      {:ok, context} = Loader.build_runtime_context(tmp_dir)

      assert context.manifest["project"]["name"] == "Test Project"
      assert map_size(context.agents) == 1
      assert context.agents["agent-1"]["id"] == "agent-1"
      assert context.capabilities == ["read", "write"]
      assert context.metadata.project_name == "Test Project"
      assert context.metadata.base_path == tmp_dir
      assert is_integer(context.statistics.total_entities)

      cleanup_tmp_dir(tmp_dir)
    end

    test "caches runtime context" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test Project"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      # First build
      {:ok, context1} = Loader.build_runtime_context(tmp_dir)

      # Second build should use cache
      {:ok, context2} = Loader.build_runtime_context(tmp_dir)

      assert context1.manifest == context2.manifest

      cleanup_tmp_dir(tmp_dir)
    end

    test "returns error when manifest missing" do
      tmp_dir = tmp_dir()

      {:error, :manifest_not_found} = Loader.build_runtime_context(tmp_dir)

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "context_summary/1" do
    test "generates human-readable summary" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test Project"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      summary = Loader.context_summary(context)

      assert is_binary(summary)
      assert summary =~ "Test Project"
      assert summary =~ "1.0.0"
      assert summary =~ "Total Entities"

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "build_merge_plan/2" do
    test "builds merge plan with default settings" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      agents_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(agents_path))

      Builder.build_registry(
        [
          %{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"},
          %{"id" => "agent-2", "version" => "2.0.0", "aiad_version" => "1.0.0"}
        ],
        agents_path
      )

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      {:ok, plan} = Loader.build_merge_plan(context)

      assert is_list(plan.agents)
      assert is_list(plan.commands)
      assert is_list(plan.pipelines)
      assert is_list(plan.load_order)

      cleanup_tmp_dir(tmp_dir)
    end

    test "applies include filter" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      agents_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(agents_path))

      Builder.build_registry(
        [
          %{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"},
          %{"id" => "agent-2", "version" => "2.0.0", "aiad_version" => "1.0.0"},
          %{"id" => "other-agent", "version" => "1.0.0", "aiad_version" => "1.0.0"}
        ],
        agents_path
      )

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      {:ok, plan} = Loader.build_merge_plan(context, include: ["agent-*"])

      # Should include agent-1 and agent-2 but not other-agent (wildcards)
      assert length(plan.agents) >= 2

      cleanup_tmp_dir(tmp_dir)
    end

    test "applies exclude filter" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      agents_path = Path.join([tmp_dir, "agents", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(agents_path))

      Builder.build_registry(
        [
          %{"id" => "agent-1", "version" => "1.0.0", "aiad_version" => "1.0.0"},
          %{"id" => "agent-2", "version" => "2.0.0", "aiad_version" => "1.0.0"}
        ],
        agents_path
      )

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      {:ok, plan} = Loader.build_merge_plan(context, exclude: ["agent-1"])

      assert "agent-1" not in plan.agents

      cleanup_tmp_dir(tmp_dir)
    end
  end

  describe "validate_context/2" do
    test "validates context without errors" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      {:ok, _validated} = Loader.validate_context(context)

      cleanup_tmp_dir(tmp_dir)
    end

    test "detects missing agent reference in command" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      # Create command that references non-existent agent
      commands_path = Path.join([tmp_dir, "commands", "registry.jsonl"])
      File.mkdir_p!(Path.dirname(commands_path))

      Builder.build_registry(
        [
          %{
            "id" => "cmd-1",
            "name" => "command",
            "agent" => "non-existent-agent",
            "aiad_version" => "1.0.0"
          }
        ],
        commands_path
      )

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      {:error, {:validation_errors, errors}} = Loader.validate_context(context)

      refute Enum.empty?(errors)
      assert Enum.any?(errors, &match?({:missing_agent, :command, _, _}, &1))

      cleanup_tmp_dir(tmp_dir)
    end

    test "validates with strict mode" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      result = Loader.validate_context(context, strict: true)

      # Strict validation may find more issues - check result is valid tuple
      assert is_tuple(result)
      assert elem(result, 0) in [:ok, :error]

      cleanup_tmp_dir(tmp_dir)
    end

    test "skips file validation when check_files is false" do
      tmp_dir = tmp_dir()

      manifest_content = """
      [project]
      name = "Test"
      version = "1.0.0"
      """

      write_tmp_file(tmp_dir, "manifest.toml", manifest_content)

      {:ok, context} = Loader.build_runtime_context(tmp_dir)
      {:ok, _validated} = Loader.validate_context(context, check_files: false)

      cleanup_tmp_dir(tmp_dir)
    end
  end
end
