defmodule Prismatic.MCP.ObserveToolsTest do
  @moduledoc """
  Tests for the observe category MCP tools.
  """

  use ExUnit.Case, async: true
  alias Prismatic.MCP.ObserveTools

  describe "tool_specs/0" do
    test "returns all 5 observe tools" do
      specs = ObserveTools.tool_specs()

      assert map_size(specs) == 5

      expected_tools = [
        "observe.logs",
        "observe.metrics",
        "observe.processes",
        "observe.network",
        "observe.dependencies"
      ]

      for tool_name <- expected_tools do
        assert Map.has_key?(specs, tool_name)
        spec = specs[tool_name]
        assert spec.name == tool_name
        assert spec.taxonomy_category == :observe
        assert spec.read_only? == true
        assert spec.auth_scope == "mcp:observe"
        assert "observe" in spec.tags
      end
    end

    test "each tool spec has required metadata" do
      specs = ObserveTools.tool_specs()

      for {_name, spec} <- specs do
        assert is_binary(spec.name)
        assert is_binary(spec.summary)
        assert spec.category == :observe
        assert spec.taxonomy_category == :observe
        assert spec.read_only? == true
        assert spec.auth_scope == "mcp:observe"
        assert is_map(spec.input_schema)
        assert spec.audit_class in [:log, :persist]
        assert is_list(spec.tags)
        assert is_function(spec.handler) or is_tuple(spec.handler)
      end
    end
  end

  describe "observe.logs" do
    test "executes with default parameters" do
      result = ObserveTools.observe_logs(%{})

      assert {:ok, data} = result
      assert is_binary(data.timestamp)
      assert data.level_filter == "info"
      assert is_list(data.entries)
      assert is_integer(data.entries_returned)
      assert data.follow_mode == false
    end

    test "respects level filtering" do
      result = ObserveTools.observe_logs(%{"level" => "error"})

      assert {:ok, data} = result
      assert data.level_filter == "error"
    end

    test "respects limit parameter" do
      result = ObserveTools.observe_logs(%{"limit" => 5})

      assert {:ok, data} = result
      assert data.entries_returned <= 5
      assert length(data.entries) <= 5
    end

    test "supports grep filtering" do
      result = ObserveTools.observe_logs(%{"grep" => "MCP"})

      assert {:ok, data} = result
      # Verify that filtering occurred (mock implementation includes MCP logs)
      assert data.entries_returned >= 1
    end

    test "supports since timestamp filtering" do
      past_time = DateTime.utc_now() |> DateTime.add(-3600, :second) |> DateTime.to_iso8601()
      result = ObserveTools.observe_logs(%{"since" => past_time})

      assert {:ok, data} = result
      assert is_list(data.entries)
    end

    test "supports follow mode" do
      result = ObserveTools.observe_logs(%{"follow" => true})

      assert {:ok, data} = result
      assert data.follow_mode == true
    end
  end

  describe "observe.metrics" do
    test "executes with default parameters" do
      result = ObserveTools.observe_metrics(%{})

      assert {:ok, data} = result
      assert is_binary(data.timestamp)
      assert is_binary(data.node)
      assert is_integer(data.uptime_seconds)
      assert is_map(data.memory)
      assert is_map(data.processes)
      assert is_map(data.schedulers)
    end

    test "respects include flags" do
      result =
        ObserveTools.observe_metrics(%{
          "include_memory" => false,
          "include_processes" => false,
          "include_schedulers" => false,
          "include_telemetry" => true
        })

      assert {:ok, data} = result
      refute Map.has_key?(data, :memory)
      refute Map.has_key?(data, :processes)
      refute Map.has_key?(data, :schedulers)
      assert Map.has_key?(data, :telemetry)
    end

    test "includes memory metrics when enabled" do
      result = ObserveTools.observe_metrics(%{"include_memory" => true})

      assert {:ok, data} = result
      assert is_map(data.memory)
      assert is_integer(data.memory.total_mb)
      assert is_integer(data.memory.processes_mb)
      assert is_integer(data.memory.system_mb)
    end

    test "includes process metrics when enabled" do
      result =
        ObserveTools.observe_metrics(%{
          "include_processes" => true,
          "top_processes" => 5
        })

      assert {:ok, data} = result
      assert is_map(data.processes)
      assert is_integer(data.processes.total_count)
      assert is_list(data.processes.top_memory)
      assert is_list(data.processes.top_reductions)
      assert length(data.processes.top_memory) <= 5
    end

    test "includes scheduler metrics when enabled" do
      result = ObserveTools.observe_metrics(%{"include_schedulers" => true})

      assert {:ok, data} = result
      assert is_map(data.schedulers)
      assert is_integer(data.schedulers.online)
      assert is_integer(data.schedulers.available)
    end
  end

  describe "observe.processes" do
    test "executes with default parameters" do
      result = ObserveTools.observe_processes(%{})

      assert {:ok, data} = result
      assert data.filter == "all"
      assert is_integer(data.total_processes)
      assert is_integer(data.returned_count)
      assert is_list(data.processes)
      assert is_binary(data.timestamp)
    end

    test "supports different filter types" do
      filters = ["all", "supervisors", "workers", "applications", "top_memory", "top_reductions"]

      for filter <- filters do
        result = ObserveTools.observe_processes(%{"filter" => filter})
        assert {:ok, data} = result
        assert data.filter == filter
      end
    end

    test "respects limit parameter" do
      result = ObserveTools.observe_processes(%{"limit" => 10})

      assert {:ok, data} = result
      assert data.returned_count <= 10
      assert length(data.processes) <= 10
    end

    test "includes supervision tree when requested" do
      result = ObserveTools.observe_processes(%{"include_tree" => true})

      assert {:ok, data} = result
      assert Map.has_key?(data, :supervision_trees)
      assert is_map(data.supervision_trees)
    end

    # #1414: the tree was a hard-coded prismatic_mcp entry with children: 6. It now reads
    # each started application's top supervisor from the VM.
    test "the supervision tree is read from the running VM" do
      {:ok, data} = ObserveTools.observe_processes(%{"include_tree" => true})
      trees = data.supervision_trees

      kernel = Enum.find(trees.applications, &(&1.name == :kernel))
      assert kernel, "kernel is missing from #{inspect(Enum.map(trees.applications, & &1.name))}"

      {:ok, kernel_sup} = :application.get_supervisor(:kernel)
      assert kernel.pid == inspect(kernel_sup)
      assert kernel.supervisor == ":kernel_sup"
      assert kernel.counts.specs == Supervisor.count_children(kernel_sup).specs
      assert length(kernel.children) == min(kernel.counts.specs, 50)
      assert Enum.all?(kernel.children, &(&1.type in [:worker, :supervisor]))

      # :stdlib is started but has no supervisor: listed as a library, not as an empty tree.
      assert :stdlib in trees.library_applications
      refute Enum.any?(trees.applications, &(&1.name == :stdlib))
      assert trees.unreadable == []
    end

    test "the application parameter narrows the supervision trees" do
      {:ok, data} =
        ObserveTools.observe_processes(%{"include_tree" => true, "application" => "kernel"})

      assert Enum.map(data.supervision_trees.applications, & &1.name) == [:kernel]
      assert data.supervision_trees.library_applications == []
    end

    test "the supervisors filter finds real supervisors" do
      {:ok, data} = ObserveTools.observe_processes(%{"filter" => "supervisors", "limit" => 500})
      {:ok, kernel_sup} = :application.get_supervisor(:kernel)

      refute data.processes == []
      assert Enum.any?(data.processes, &(&1.pid == inspect(kernel_sup)))
      assert Enum.all?(data.processes, &is_map/1)
    end

    test "the workers filter returns supervised processes that are not supervisors" do
      {:ok, workers} = ObserveTools.observe_processes(%{"filter" => "workers", "limit" => 500})
      {:ok, sups} = ObserveTools.observe_processes(%{"filter" => "supervisors", "limit" => 500})

      refute workers.processes == []
      worker_pids = MapSet.new(workers.processes, & &1.pid)
      assert MapSet.disjoint?(worker_pids, MapSet.new(sups.processes, & &1.pid))
      # :file_server_2 is a gen_server under kernel_sup.
      assert Enum.any?(workers.processes, &(&1.name == :file_server_2))
    end

    test "excludes supervision tree by default" do
      result = ObserveTools.observe_processes(%{})

      assert {:ok, data} = result
      refute Map.has_key?(data, :supervision_trees)
    end

    test "supports application filtering" do
      result = ObserveTools.observe_processes(%{"application" => "kernel"})

      assert {:ok, data} = result
      assert is_list(data.processes)
    end

    test "the applications filter returns only the named application's processes" do
      {:ok, data} =
        ObserveTools.observe_processes(%{
          "filter" => "applications",
          "application" => "kernel",
          "limit" => 500
        })

      refute data.processes == []
      {:ok, kernel_sup} = :application.get_supervisor(:kernel)
      assert Enum.any?(data.processes, &(&1.pid == inspect(kernel_sup)))
    end

    # An unknown name is an error, not an empty result that reads as "runs nothing".
    test "an unknown application name is an error and creates no atom" do
      name = "no_such_application_#{System.unique_integer([:positive])}"

      for params <- [
            %{"filter" => "applications", "application" => name},
            %{"include_tree" => true, "application" => name}
          ] do
        assert {:error, message} = ObserveTools.observe_processes(params)
        assert message == "Unknown or not started application: #{name}"
      end

      assert_raise ArgumentError, fn -> String.to_existing_atom(name) end
    end

    test "a DynamicSupervisor is classified as a supervisor, not a worker" do
      pid = start_supervised!({DynamicSupervisor, strategy: :one_for_one})
      limit = :erlang.system_info(:process_count) + 100

      {:ok, sups} = ObserveTools.observe_processes(%{"filter" => "supervisors", "limit" => limit})
      {:ok, workers} = ObserveTools.observe_processes(%{"filter" => "workers", "limit" => limit})

      assert Enum.any?(sups.processes, &(&1.pid == inspect(pid)))
      refute Enum.any?(workers.processes, &(&1.pid == inspect(pid)))
    end
  end

  describe "observe.network" do
    test "executes with default parameters" do
      result = ObserveTools.observe_network(%{})

      assert {:ok, data} = result
      assert is_binary(data.timestamp)
      assert Map.has_key?(data, :ports)
      assert Map.has_key?(data, :connections)
      assert Map.has_key?(data, :health)
    end

    test "respects include flags" do
      result =
        ObserveTools.observe_network(%{
          "include_ports" => false,
          "include_connections" => false,
          "include_health" => false
        })

      assert {:ok, data} = result
      refute Map.has_key?(data, :ports)
      refute Map.has_key?(data, :connections)
      refute Map.has_key?(data, :health)
    end

    test "includes port information when enabled" do
      result = ObserveTools.observe_network(%{"include_ports" => true})

      assert {:ok, data} = result
      assert is_map(data.ports)
      assert is_integer(data.ports.total_ports)
      assert is_list(data.ports.tcp_listeners)
      assert is_list(data.ports.udp_sockets)
    end

    test "includes connection information when enabled" do
      result = ObserveTools.observe_network(%{"include_connections" => true})

      assert {:ok, data} = result
      assert is_map(data.connections)
      assert is_integer(data.connections.active_connections)
      assert is_map(data.connections.connection_types)
    end

    test "includes health checks when enabled" do
      result = ObserveTools.observe_network(%{"include_health" => true})

      assert {:ok, data} = result
      assert is_map(data.health)
      assert is_integer(data.health.endpoints_checked)
      assert is_list(data.health.checks)
    end

    test "supports custom health endpoints" do
      custom_endpoints = ["http://example.com/health"]

      result =
        ObserveTools.observe_network(%{
          "include_health" => true,
          "health_endpoints" => custom_endpoints
        })

      assert {:ok, data} = result
      assert data.health.endpoints_checked >= 1

      # Check that custom endpoint was included
      endpoint_urls = Enum.map(data.health.checks, & &1.endpoint)
      assert "http://example.com/health" in endpoint_urls
    end
  end

  describe "observe.dependencies" do
    test "executes with default parameters" do
      result = ObserveTools.observe_dependencies(%{})

      assert {:ok, data} = result
      assert is_integer(data.total_dependencies)
      assert is_list(data.dependencies)
      assert is_binary(data.timestamp)
      assert is_boolean(data.security_scan_included)
    end

    test "respects include_versions flag" do
      result = ObserveTools.observe_dependencies(%{"include_versions" => false})

      assert {:ok, data} = result
      # When versions are excluded, check that version fields are not present
      if length(data.dependencies) > 0 do
        first_dep = hd(data.dependencies)
        refute Map.has_key?(first_dep, :current_version)
        refute Map.has_key?(first_dep, :latest_version)
      end
    end

    test "includes security scan when enabled" do
      result = ObserveTools.observe_dependencies(%{"include_security" => true})

      assert {:ok, data} = result
      assert data.security_scan_included == true
      assert Map.has_key?(data, :security)
      assert is_map(data.security)
      assert is_binary(data.security.scan_date)
      assert is_integer(data.security.vulnerabilities_found)
    end

    test "supports app filtering" do
      result = ObserveTools.observe_dependencies(%{"app_filter" => "prismatic_mcp"})

      assert {:ok, data} = result
      # All dependencies should be from specified app (in mock implementation)
      if length(data.dependencies) > 0 do
        assert Enum.all?(data.dependencies, fn dep ->
                 Map.get(dep, :app) == "prismatic_mcp"
               end)
      end
    end

    test "supports outdated_only filtering" do
      result =
        ObserveTools.observe_dependencies(%{
          "outdated_only" => true,
          "include_versions" => true
        })

      assert {:ok, data} = result
      # All returned dependencies should be outdated (in mock implementation)
      if length(data.dependencies) > 0 do
        assert Enum.all?(data.dependencies, fn dep ->
                 Map.get(dep, :outdated) == true
               end)
      end
    end
  end

  describe "error handling" do
    test "tools handle invalid parameters gracefully" do
      # Test with invalid log level
      result = ObserveTools.observe_logs(%{"level" => "invalid_level"})
      # Should still work due to fallback handling in implementation
      assert {:ok, _data} = result

      # Test with invalid limit
      result = ObserveTools.observe_metrics(%{"top_processes" => -1})
      # Should still work with sanitized parameters
      assert {:ok, _data} = result
    end
  end

  describe "schema validation compatibility" do
    test "all tools have valid input schemas" do
      specs = ObserveTools.tool_specs()

      for {_name, spec} <- specs do
        schema = spec.input_schema

        # Basic schema structure validation
        assert schema["type"] == "object"
        assert is_map(schema["properties"])

        # All properties should have type definitions
        for {_prop_name, prop_schema} <- schema["properties"] do
          assert Map.has_key?(prop_schema, "type") or Map.has_key?(prop_schema, "$ref")
        end
      end
    end
  end
end
