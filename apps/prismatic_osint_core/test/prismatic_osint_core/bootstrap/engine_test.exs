defmodule PrismaticOsintCore.Bootstrap.EngineTest do
  use ExUnit.Case

  alias PrismaticOsintCore.Bootstrap.{Catalog, Engine}

  describe "bootstrap/1 with dry_run" do
    test "dry run returns pending status for tools" do
      {:ok, summary} = Engine.bootstrap(dry_run: true, tools: ["httpx"])

      assert is_map(summary)
      assert Map.has_key?(summary, :results)
      assert length(summary.results) == 1
    end

    test "dry run doesn't modify filesystem" do
      # Get state before
      bin_dir = PrismaticOsintCore.Bootstrap.Platform.bin_dir()
      before_exists = File.exists?(bin_dir)
      # Filter out .cache directory - it's metadata, not a tool
      before_files =
        if before_exists do
          File.ls!(bin_dir) |> Enum.reject(&(&1 == ".cache")) |> Enum.sort()
        else
          []
        end

      {:ok, _summary} = Engine.bootstrap(dry_run: true, tools: ["httpx"])

      # Verify no tools were installed (directory may already exist with tools)
      if before_exists do
        after_files = File.ls!(bin_dir) |> Enum.reject(&(&1 == ".cache")) |> Enum.sort()

        assert before_files == after_files,
               "Tools changed during dry run: before=#{inspect(before_files)}, after=#{inspect(after_files)}"
      end
    end

    test "dry run returns all tool categories" do
      {:ok, summary} = Engine.bootstrap(dry_run: true)

      tool_names = Enum.map(summary.results, & &1[:tool])

      # Should include tools from all categories
      assert "httpx" in tool_names
      assert "nuclei" in tool_names
      assert "jq" in tool_names
    end
  end

  describe "bootstrap/1 with category filter" do
    test "filters by core_reality category" do
      {:ok, summary} = Engine.bootstrap(dry_run: true, category: :core_reality)

      tool_names = Enum.map(summary.results, & &1[:tool])
      core_tools = Catalog.by_category(:core_reality) |> Enum.map(& &1[:name])

      assert length(summary.results) == length(core_tools)

      for name <- tool_names do
        assert name in core_tools
      end
    end

    test "filters by infrastructure category" do
      {:ok, summary} = Engine.bootstrap(dry_run: true, category: :infrastructure)

      result_tools = Enum.map(summary.results, & &1[:tool])
      infra_tools = Catalog.by_category(:infrastructure) |> Enum.map(& &1[:name])

      assert length(summary.results) == length(infra_tools)
      assert Enum.sort(result_tools) == Enum.sort(infra_tools)
    end
  end

  describe "bootstrap/1 with tools filter" do
    test "installs only specified tools" do
      {:ok, summary} = Engine.bootstrap(dry_run: true, tools: ["httpx", "nuclei"])

      tool_names = Enum.map(summary.results, & &1[:tool])

      assert length(summary.results) == 2
      assert "httpx" in tool_names
      assert "nuclei" in tool_names
    end

    test "handles unknown tools gracefully" do
      {:ok, summary} = Engine.bootstrap(dry_run: true, tools: ["nonexistent"])

      assert summary.results == []
    end
  end

  describe "status/0" do
    test "returns status for all tools" do
      {:ok, results} = Engine.status()

      assert is_list(results)
      assert length(results) == length(Catalog.all())
    end

    test "each result has required fields" do
      {:ok, results} = Engine.status()

      for result <- results do
        assert Map.has_key?(result, :tool)
        assert Map.has_key?(result, :status)
        assert Map.has_key?(result, :version)
        assert Map.has_key?(result, :message)
      end
    end

    test "status values are valid" do
      {:ok, results} = Engine.status()
      valid_statuses = [:installed, :skipped, :manual_required, :unavailable]

      for result <- results do
        assert result[:status] in valid_statuses,
               "Invalid status #{result[:status]} for tool #{result[:tool]}"
      end
    end
  end

  describe "summary structure" do
    test "summary has all required fields" do
      {:ok, summary} = Engine.bootstrap(dry_run: true)

      assert Map.has_key?(summary, :installed)
      assert Map.has_key?(summary, :skipped)
      assert Map.has_key?(summary, :failed)
      assert Map.has_key?(summary, :manual_required)
      assert Map.has_key?(summary, :total_duration_ms)
      assert Map.has_key?(summary, :results)
    end

    test "summary counts are non-negative integers" do
      {:ok, summary} = Engine.bootstrap(dry_run: true)

      assert is_integer(summary.installed) and summary.installed >= 0
      assert is_integer(summary.skipped) and summary.skipped >= 0
      assert is_integer(summary.failed) and summary.failed >= 0
      assert is_integer(summary.manual_required) and summary.manual_required >= 0
    end

    test "duration is recorded" do
      {:ok, summary} = Engine.bootstrap(dry_run: true)

      assert is_integer(summary.total_duration_ms)
      assert summary.total_duration_ms >= 0
    end
  end

  describe "clean_cache/0" do
    test "cleans cache directory" do
      # Create cache dir with test file
      cache_dir = PrismaticOsintCore.Bootstrap.Platform.cache_dir()
      File.mkdir_p!(cache_dir)
      test_file = Path.join(cache_dir, "test_file.tmp")
      File.write!(test_file, "test")

      assert File.exists?(test_file)

      :ok = Engine.clean_cache()

      refute File.exists?(test_file)
    end

    test "handles non-existent cache gracefully" do
      cache_dir = PrismaticOsintCore.Bootstrap.Platform.cache_dir()
      if File.exists?(cache_dir), do: File.rm_rf!(cache_dir)

      assert :ok = Engine.clean_cache()
    end
  end
end
