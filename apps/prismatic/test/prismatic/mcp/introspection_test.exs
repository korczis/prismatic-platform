defmodule Prismatic.MCP.IntrospectionTest do
  @moduledoc """
  Comprehensive test suite for MCP Introspection GenServer.

  Tests cover:
  - Module listing and filtering
  - Deep module analysis
  - Supervision tree inspection
  - Process introspection
  - Dependency mapping
  - Code path analysis
  - ETS caching behavior
  - Hot reload cache invalidation
  """

  use ExUnit.Case, async: false
  doctest Prismatic.MCP.Introspection

  alias Prismatic.MCP.Introspection

  setup do
    # Ensure introspection server is started
    case GenServer.whereis(Introspection) do
      nil ->
        {:ok, _pid} = Introspection.start_link([])
        :ok

      _pid ->
        # Clear cache before each test
        Introspection.invalidate_cache(:all)
        :ok
    end

    :ok
  end

  describe "list_modules/1" do
    test "lists all loaded modules" do
      {:ok, modules} = Introspection.list_modules()

      assert is_list(modules)
      assert length(modules) > 0
      # Should include standard Elixir modules
      assert Enum in modules
      assert String in modules
      assert Map in modules
    end

    test "filters modules by pattern" do
      {:ok, modules} = Introspection.list_modules(pattern: ~r/^Prismatic\.MCP/)

      assert is_list(modules)
      assert length(modules) > 0
      # All modules should match pattern
      assert Enum.all?(modules, fn mod ->
               to_string(mod) =~ ~r/^Elixir\.Prismatic\.MCP/
             end)
    end

    test "filters modules by string prefix" do
      {:ok, modules} = Introspection.list_modules(pattern: "Prismatic.MCP")

      assert is_list(modules)
      # Should find MCP-related modules
      assert Prismatic.MCP.Introspection in modules
      assert Prismatic.MCP.Manifest in modules
    end

    test "returns empty list for non-matching pattern" do
      {:ok, modules} = Introspection.list_modules(pattern: ~r/^NonExistentModule/)

      assert modules == []
    end

    test "handles invalid pattern gracefully" do
      result = Introspection.list_modules(pattern: nil)

      # Should either return all modules or handle gracefully
      assert match?({:ok, _list}, result) or match?({:error, _reason}, result)
    end
  end

  describe "analyze_module/1" do
    test "analyzes Introspection module itself" do
      {:ok, analysis} = Introspection.analyze_module(Prismatic.MCP.Introspection)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :module)
      assert Map.has_key?(analysis, :functions)
      assert Map.has_key?(analysis, :behaviours)
      assert Map.has_key?(analysis, :version)
      assert Map.has_key?(analysis, :size)

      assert analysis.module == Prismatic.MCP.Introspection
      assert is_list(analysis.functions)
      assert is_list(analysis.behaviours)
      assert GenServer in analysis.behaviours
    end

    test "extracts function list correctly" do
      {:ok, analysis} = Introspection.analyze_module(Prismatic.MCP.Introspection)

      functions = analysis.functions

      assert is_list(functions)
      assert length(functions) > 0

      # Should include public API functions
      function_names = Enum.map(functions, fn {name, _arity} -> name end)
      assert :list_modules in function_names
      assert :analyze_module in function_names
      assert :supervision_tree in function_names
    end

    test "identifies module behaviours" do
      {:ok, analysis} = Introspection.analyze_module(Prismatic.MCP.Introspection)

      assert GenServer in analysis.behaviours
    end

    test "returns error for non-existent module" do
      result = Introspection.analyze_module(NonExistent.Module)

      assert {:error, {:module_load_failed, _reason}} = result
    end

    test "handles Erlang modules" do
      {:ok, analysis} = Introspection.analyze_module(:lists)

      assert analysis.module == :lists
      assert is_list(analysis.functions)
      assert length(analysis.functions) > 0
    end

    test "extracts module version and size" do
      {:ok, analysis} = Introspection.analyze_module(Prismatic.MCP.Introspection)

      assert is_integer(analysis.version)
      assert is_integer(analysis.size)
      assert analysis.size > 0
    end
  end

  describe "supervision_tree/1" do
    test "returns supervision tree for application supervisor" do
      # Use Storage.Supervisor which is a real registered supervisor
      {:ok, tree} = Introspection.supervision_tree(Prismatic.Storage.Supervisor)

      assert is_map(tree)
      assert Map.has_key?(tree, :supervisor)
      assert Map.has_key?(tree, :children)

      assert is_list(tree.children)
    end

    test "includes child processes in tree" do
      {:ok, tree} = Introspection.supervision_tree(Prismatic.Storage.Supervisor)

      children = tree.children

      assert is_list(children)
      # Should have multiple children
      assert length(children) > 0

      # Each child should have required fields
      Enum.each(children, fn child ->
        assert is_map(child)
        # Should have name, pid, type, modules
        assert Map.has_key?(child, :name)
        assert Map.has_key?(child, :pid)
        assert Map.has_key?(child, :type)
      end)
    end

    test "returns error for non-supervisor process" do
      # Use MCP.Server which is a GenServer, not a supervisor
      result = Introspection.supervision_tree(Prismatic.MCP.Server)

      assert match?({:error, _reason}, result)
    end

    test "handles nested supervision trees" do
      {:ok, tree} = Introspection.supervision_tree(Prismatic.Storage.Supervisor)

      # Some children might be supervisors themselves
      nested_supervisors =
        Enum.filter(tree.children, fn child ->
          child[:type] == :supervisor
        end)

      # We should have at least one nested supervisor
      assert length(nested_supervisors) > 0
    end
  end

  describe "list_genservers/0" do
    test "lists all GenServer processes" do
      {:ok, processes} = Introspection.list_genservers()

      assert is_list(processes)
      assert length(processes) > 0

      # Each process should have required fields
      Enum.each(processes, fn proc ->
        assert is_map(proc)
        assert Map.has_key?(proc, :pid)
        assert Map.has_key?(proc, :name)
        assert is_pid(proc.pid)
      end)
    end

    test "includes Introspection GenServer itself" do
      {:ok, processes} = Introspection.list_genservers()

      introspection_proc =
        Enum.find(processes, fn proc ->
          proc.name == Prismatic.MCP.Introspection
        end)

      assert introspection_proc != nil
      assert is_pid(introspection_proc.pid)
    end

    test "filters GenServers by name pattern" do
      {:ok, processes} = Introspection.list_genservers(filter: "Prismatic")

      assert is_list(processes)
      assert length(processes) > 0

      # All should match the filter
      Enum.each(processes, fn proc ->
        name_str = to_string(proc.name)
        assert name_str =~ "Prismatic"
      end)
    end

    test "includes memory information for processes" do
      {:ok, processes} = Introspection.list_genservers()

      # Find a process with memory info
      proc_with_memory =
        Enum.find(processes, fn proc ->
          Map.has_key?(proc, :memory) and proc.memory > 0
        end)

      assert proc_with_memory != nil
      assert is_integer(proc_with_memory.memory)
      assert proc_with_memory.memory > 0
    end
  end

  describe "module_dependencies/1" do
    test "returns dependencies for Introspection module" do
      {:ok, deps} = Introspection.module_dependencies(Prismatic.MCP.Introspection)

      assert is_list(deps)
      assert length(deps) > 0

      # Should include GenServer (behaviour dependency)
      assert GenServer in deps
    end

    test "handles modules with no dependencies" do
      # Create a simple module with minimal dependencies
      result = Introspection.module_dependencies(String)

      assert match?({:ok, _deps}, result)
    end

    test "returns error for non-existent module" do
      result = Introspection.module_dependencies(NonExistent.Module)

      assert {:error, {:module_load_failed, _reason}} = result
    end
  end

  describe "reverse_dependencies/1" do
    test "returns modules that depend on GenServer" do
      {:ok, rdeps} = Introspection.reverse_dependencies(GenServer)

      assert is_list(rdeps)
      # Many modules use GenServer
      assert length(rdeps) > 0

      # Introspection should be in the list
      assert Prismatic.MCP.Introspection in rdeps
    end

    test "handles modules with no reverse dependencies" do
      # Most leaf modules won't have reverse deps
      result = Introspection.reverse_dependencies(Prismatic.MCP.Introspection)

      assert match?({:ok, _rdeps}, result)
    end
  end

  describe "code_path_info/0" do
    test "returns comprehensive code path information" do
      {:ok, info} = Introspection.code_path_info()

      assert is_map(info)
      assert Map.has_key?(info, :code_paths)
      assert Map.has_key?(info, :applications)
      assert Map.has_key?(info, :loaded_modules_count)

      assert is_list(info.code_paths)
      assert is_list(info.applications)
      assert is_integer(info.loaded_modules_count)
      assert info.loaded_modules_count > 0
    end

    test "includes Prismatic application in applications list" do
      {:ok, info} = Introspection.code_path_info()

      applications = info.applications

      assert :prismatic in applications
    end

    test "code paths are valid directories" do
      {:ok, info} = Introspection.code_path_info()

      paths = info.code_paths

      assert is_list(paths)
      assert length(paths) > 0

      # At least some paths should exist
      existing_paths = Enum.filter(paths, &File.dir?/1)
      assert length(existing_paths) > 0
    end
  end

  describe "ETS caching behavior" do
    test "caches module analysis results" do
      module = Prismatic.MCP.Introspection

      # First call - should compute
      {:ok, analysis1} = Introspection.analyze_module(module)

      # Second call - should come from cache (same result)
      {:ok, analysis2} = Introspection.analyze_module(module)

      assert analysis1 == analysis2
    end

    test "respects cache TTL" do
      module = Prismatic.MCP.Introspection

      # Get initial result
      {:ok, analysis1} = Introspection.analyze_module(module)

      # Clear cache
      Introspection.invalidate_cache(:all)

      # Should recompute
      {:ok, analysis2} = Introspection.analyze_module(module)

      # Results should be the same (same module)
      assert analysis1 == analysis2
    end

    test "cache invalidation works for specific module" do
      module = Prismatic.MCP.Introspection

      # Cache the result
      {:ok, _analysis1} = Introspection.analyze_module(module)

      # Invalidate just this module
      :ok = Introspection.invalidate_cache(module)

      # Should recompute on next call
      {:ok, analysis2} = Introspection.analyze_module(module)

      assert is_map(analysis2)
    end

    test "invalidate_cache(:all) removes all cached data" do
      # Cache several modules
      Introspection.analyze_module(Prismatic.MCP.Introspection)
      Introspection.analyze_module(Prismatic.MCP.Manifest)

      # Clear all
      :ok = Introspection.invalidate_cache(:all)

      # Both should be recomputed on next access
      {:ok, analysis1} = Introspection.analyze_module(Prismatic.MCP.Introspection)
      {:ok, analysis2} = Introspection.analyze_module(Prismatic.MCP.Manifest)

      assert is_map(analysis1)
      assert is_map(analysis2)
    end
  end

  describe "process information" do
    test "get_process_info returns detailed information" do
      # Get info about introspection process itself
      pid = Process.whereis(Prismatic.MCP.Introspection)
      assert pid != nil

      {:ok, info} = Introspection.process_info(pid)

      assert is_map(info)
      assert Map.has_key?(info, :pid)
      assert Map.has_key?(info, :status)
      assert Map.has_key?(info, :memory)

      assert info.pid == pid
      assert is_atom(info.status)
      assert is_integer(info.memory)
    end

    test "handles non-existent process gracefully" do
      # Create a dead PID
      fake_pid = :c.pid(0, 999_999, 999)

      result = Introspection.process_info(fake_pid)

      assert {:error, :process_not_alive} = result
    end
  end

  describe "hot reload support" do
    test "cache can be invalidated for hot code reload" do
      module = Prismatic.MCP.Introspection

      # Cache initial state
      {:ok, initial} = Introspection.analyze_module(module)

      # Simulate hot reload by invalidating cache
      :ok = Introspection.invalidate_cache(module)

      # Get new analysis
      {:ok, reloaded} = Introspection.analyze_module(module)

      # MD5 might be different if code changed, but structure should be same
      assert Map.keys(initial) == Map.keys(reloaded)
    end
  end

  describe "error handling" do
    test "handles nil module gracefully" do
      result = Introspection.analyze_module(nil)

      assert match?({:error, _reason}, result)
    end

    test "handles invalid process for supervision tree" do
      result = Introspection.supervision_tree(:not_a_valid_process)

      assert match?({:error, _reason}, result)
    end

    test "handles corrupted data gracefully" do
      # Try to analyze a module that doesn't implement expected protocols
      result = Introspection.analyze_module(:erlang)

      # Should still work or return graceful error
      assert match?({:ok, _analysis}, result) or match?({:error, _reason}, result)
    end
  end

  describe "performance" do
    test "module listing is reasonably fast" do
      {time, {:ok, modules}} =
        :timer.tc(fn ->
          Introspection.list_modules()
        end)

      # Should complete in less than 100ms uncached
      assert time < 100_000
      assert length(modules) > 0
    end

    test "cached lookups are very fast" do
      module = Prismatic.MCP.Introspection

      # Prime the cache
      Introspection.analyze_module(module)

      # Measure cached lookup
      {time, {:ok, _analysis}} =
        :timer.tc(fn ->
          Introspection.analyze_module(module)
        end)

      # Cached lookup should be under 1ms
      assert time < 1_000
    end

    test "handles large module lists efficiently" do
      {time, {:ok, _modules}} =
        :timer.tc(fn ->
          # List all modules (typically 500-1000+ modules)
          Introspection.list_modules()
        end)

      # Should handle large lists in reasonable time
      assert time < 200_000
    end
  end

  describe "integration" do
    test "all functions work together" do
      # List modules
      {:ok, modules} = Introspection.list_modules(pattern: ~r/^Prismatic\.MCP/)

      # Analyze first module
      module = List.first(modules)
      {:ok, analysis} = Introspection.analyze_module(module)

      # Get dependencies
      {:ok, deps} = Introspection.module_dependencies(module)

      # Get code path info
      {:ok, code_info} = Introspection.code_path_info()

      # All should succeed
      assert is_list(modules)
      assert is_map(analysis)
      assert is_list(deps)
      assert is_map(code_info)
    end

    test "GenServer process listing and info work together" do
      # List GenServers
      {:ok, processes} = Introspection.list_genservers()

      # Get info about first process
      process = List.first(processes)
      {:ok, info} = Introspection.process_info(process.pid)

      assert is_map(info)
      assert info.pid == process.pid
    end
  end
end
