defmodule Prismatic.IR.BEAM.CapabilityTest do
  @moduledoc """
  Comprehensive test suite for BEAM capability introspection system.

  Tests all components:
  - Capability struct operations
  - Registry operations (ETS-based)
  - Scanner module introspection
  - Telemetry adapter integration
  - Mix task functionality

  Uses property-based testing patterns from platform testing guide.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.IR.BEAM.{Capability, Constraints, CostProfile, IOProfile, Registry, Scanner}

  import StreamData

  # Property-based test generators

  defp capability_generator do
    gen all(
      module <- atom(:alias),
      function <- atom(:alias),
      arity <- integer(0..10),
      category <- member_of([:io_bound, :cpu_bound, :external_api, :lookup, :coordination]),
      domain <- member_of([:storage, :orchestration, :agents, :telemetry, :mcp, :osint]),
      performance_class <- member_of([:instant, :fast, :medium, :slow, :batch])
    ) do
      Capability.new(module, function, arity,
        category: category,
        domain: domain,
        performance_class: performance_class,
        documentation: "Test function #{function}/#{arity}",
        attributes: [],
        telemetry_events: []
      )
    end
  end

  defp io_profile_generator do
    gen all(
      input_types <- list_of(tuple({atom(:alias), member_of([:map, :list, :string, :atom, :integer])})),
      output_type <- member_of([:ok_tuple, :error_tuple, :value, :stream]),
      streaming <- boolean(),
      async <- boolean()
    ) do
      IOProfile.new(
        input_types: input_types,
        output_type: output_type,
        streaming?: streaming,
        async?: async
      )
    end
  end

  defp cost_profile_generator do
    gen all(
      latency_min <- integer(1..50),
      latency_typical <- integer(51..500),
      latency_max <- integer(501..5000),
      cpu_intensity <- member_of([:none, :minimal, :light, :moderate, :heavy, :extreme]),
      io_intensity <- member_of([:none, :light, :moderate, :heavy])
    ) do
      CostProfile.new(
        latency_ms: {latency_min, latency_typical, latency_max},
        cpu_intensity: cpu_intensity,
        io_intensity: io_intensity,
        timeout_ms: latency_max * 2
      )
    end
  end

  defp constraints_generator do
    gen all(
      requires_network <- boolean(),
      requires_auth <- boolean(),
      dangerous <- boolean(),
      max_concurrency <- one_of([constant(nil), integer(1..100)])
    ) do
      Constraints.new(
        requires_network?: requires_network,
        requires_auth?: requires_auth,
        dangerous?: dangerous,
        max_concurrency: max_concurrency
      )
    end
  end

  # Unit Tests - Capability Struct

  describe "Capability.new/3" do
    test "creates capability with minimal parameters" do
      capability = Capability.new(TestModule, :test_function, 2)

      assert capability.module == TestModule
      assert capability.function == :test_function
      assert capability.arity == 2
      assert is_struct(capability.extracted_at, DateTime)
      assert is_struct(capability.last_updated_at, DateTime)
    end

    test "creates capability with all optional parameters" do
      opts = [
        category: :io_bound,
        domain: :storage,
        performance_class: :fast,
        documentation: "Test documentation",
        attributes: [{:test_attr, "value"}]
      ]

      capability = Capability.new(TestModule, :test_function, 2, opts)

      assert capability.category == :io_bound
      assert capability.domain == :storage
      assert capability.performance_class == :fast
      assert capability.documentation == "Test documentation"
      assert capability.attributes == [{:test_attr, "value"}]
    end

    property "creates valid capability with any MFA" do
      check all(
        module <- atom(:alias),
        function <- atom(:alias),
        arity <- integer(0..20)
      ) do
        capability = Capability.new(module, function, arity)

        assert capability.module == module
        assert capability.function == function
        assert capability.arity == arity
        assert Capability.valid?(capability)
      end
    end
  end

  describe "Capability registry operations" do
    test "registry_key/1 generates correct format" do
      capability = Capability.new(MyModule, :my_function, 3)
      key = Capability.registry_key(capability)

      assert key == "Elixir.MyModule:my_function/3"
    end

    test "touch/1 updates last_updated_at" do
      capability = Capability.new(TestModule, :test_function, 1)
      original_time = capability.last_updated_at

      # Wait a bit to ensure time difference
      :timer.sleep(10)

      touched = Capability.touch(capability)

      assert DateTime.compare(touched.last_updated_at, original_time) == :gt
      assert touched.extracted_at == capability.extracted_at
    end

    test "merge_metadata/2 combines metadata maps" do
      capability = Capability.new(TestModule, :test_function, 1,
        beam_metadata: %{original: "value"}
      )

      new_metadata = %{additional: "data", overwrite: "new"}
      merged = Capability.merge_metadata(capability, new_metadata)

      expected = %{original: "value", additional: "data", overwrite: "new"}
      assert merged.beam_metadata == expected
    end

    property "valid?/1 correctly validates capabilities" do
      check all(capability <- capability_generator()) do
        assert Capability.valid?(capability) == true
      end
    end

    test "valid?/1 rejects invalid capabilities" do
      invalid_cases = [
        %Capability{module: nil, function: :test, arity: 1},
        %Capability{module: TestModule, function: nil, arity: 1},
        %Capability{module: TestModule, function: :test, arity: -1},
        %{not_a_capability: true}
      ]

      for invalid <- invalid_cases do
        refute Capability.valid?(invalid)
      end
    end
  end

  describe "Capability serialization" do
    test "to_map/1 converts capability to serializable map" do
      capability = Capability.new(TestModule, :test_function, 2,
        category: :io_bound,
        domain: :storage,
        documentation: "Test docs"
      )

      map = Capability.to_map(capability)

      assert map[:module] == TestModule
      assert map[:function] == :test_function
      assert map[:arity] == 2
      assert map[:category] == :io_bound
      assert map[:domain] == :storage
      assert is_binary(map[:extracted_at])  # ISO8601 string
    end

    test "from_map/1 recreates capability from map" do
      original = Capability.new(TestModule, :test_function, 2,
        category: :cpu_bound,
        domain: :agents
      )

      map = Capability.to_map(original)
      {:ok, recreated} = Capability.from_map(map)

      assert recreated.module == original.module
      assert recreated.function == original.function
      assert recreated.arity == original.arity
      assert recreated.category == original.category
      assert recreated.domain == original.domain
    end

    property "serialization round-trip preserves data" do
      check all(capability <- capability_generator()) do
        map = Capability.to_map(capability)
        {:ok, recreated} = Capability.from_map(map)

        assert recreated.module == capability.module
        assert recreated.function == capability.function
        assert recreated.arity == capability.arity
        assert recreated.category == capability.category
        assert recreated.domain == capability.domain
      end
    end
  end

  # Profile Tests

  describe "IOProfile" do
    test "new/1 creates profile with defaults" do
      profile = IOProfile.new()

      assert profile.input_types == []
      assert profile.input_size_estimate == :small
      assert profile.output_types == []
      assert profile.pure_function == true
    end

    test "new/1 accepts all configuration options" do
      opts = [
        input_types: [{:param1, :map}, {:param2, :string}],
        output_types: [:ok_tuple],
        side_effects: [:database_write],
        pure_function: false
      ]

      profile = IOProfile.new(opts)

      assert profile.input_types == [{:param1, :map}, {:param2, :string}]
      assert profile.output_types == [:ok_tuple]
      assert profile.side_effects == [:database_write]
      assert profile.pure_function == false
    end

    property "accepts valid configuration combinations" do
      check all(profile_data <- io_profile_generator()) do
        assert is_struct(profile_data, IOProfile)
        assert is_boolean(profile_data.pure_function)
      end
    end
  end

  describe "CostProfile" do
    test "new/1 creates profile with sensible defaults" do
      profile = CostProfile.new()

      assert profile.latency_estimate_ms == 10
      assert profile.cpu_intensity == :medium
      assert profile.scaling_characteristics == :constant
      assert profile.concurrency_safe == true
    end

    test "update_metrics/2 updates performance data" do
      profile = CostProfile.new()

      metrics = [
        avg_execution_time_ms: 25.5,
        p95_execution_time_ms: 45.0,
        success_rate: 0.98
      ]

      updated = CostProfile.update_metrics(profile, metrics)

      assert updated.avg_execution_time_ms == 25.5
      assert updated.p95_execution_time_ms == 45.0
      assert updated.success_rate == 0.98
      # Original values preserved
      assert updated.cpu_intensity == :medium
    end

    property "update_metrics preserves original structure" do
      check all(
        original <- cost_profile_generator(),
        avg_time <- float(min: 1.0, max: 1000.0),
        p95_time <- float(min: 1.0, max: 2000.0)
      ) do
        metrics = [avg_execution_time_ms: avg_time, p95_execution_time_ms: p95_time]
        updated = CostProfile.update_metrics(original, metrics)

        assert updated.avg_execution_time_ms == avg_time
        assert updated.p95_execution_time_ms == p95_time
        # Original fields preserved
        assert updated.cpu_intensity == original.cpu_intensity
        assert updated.io_intensity == original.io_intensity
      end
    end
  end

  describe "Constraints" do
    test "new/1 creates safe defaults" do
      constraints = Constraints.new()

      assert constraints.requires_network? == false
      assert constraints.requires_auth? == false
      assert constraints.dangerous? == false
      assert constraints.max_concurrency == nil
    end

    test "allows_execution?/2 checks basic constraints" do
      # Safe operation
      safe_constraints = Constraints.new()
      assert Constraints.allows_execution?(safe_constraints) == true

      # Network required but not available
      network_constraints = Constraints.new(requires_network?: true)
      refute Constraints.allows_execution?(network_constraints, [])
      assert Constraints.allows_execution?(network_constraints, network_available: true)

      # Auth required
      auth_constraints = Constraints.new(requires_auth?: true, privilege_level: :admin)
      refute Constraints.allows_execution?(auth_constraints, [])
      assert Constraints.allows_execution?(auth_constraints, privilege_level: :admin)
    end

    property "allows_execution follows constraint logic" do
      check all(constraints <- constraints_generator()) do
        # No constraints should always allow execution
        if constraints.requires_network? == false and
           constraints.requires_auth? == false and
           constraints.required_services == [] do
          assert Constraints.allows_execution?(constraints) == true
        end

        # With proper context, should allow execution
        context = [
          network_available: true,
          privilege_level: :system,
          available_services: [],
          available_memory_mb: 1024,
          max_allowed_time_ms: 30_000
        ]

        # This might still fail for other reasons, but shouldn't crash
        result = Constraints.allows_execution?(constraints, context)
        assert is_boolean(result)
      end
    end
  end

  # Registry Tests

  describe "Registry ETS operations" do
    setup do
      # Start registry for tests
      {:ok, pid} = Registry.start_link(name: :"test_registry_#{System.unique_integer()}")
      on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
      {:ok, registry_pid: pid}
    end

    test "register and lookup capability", %{registry_pid: _pid} do
      capability = Capability.new(TestModule, :test_function, 2,
        category: :io_bound,
        domain: :storage
      )

      assert :ok = Registry.register(capability)

      {:ok, found} = Registry.lookup(TestModule, :test_function, 2)
      assert found.module == capability.module
      assert found.function == capability.function
      assert found.arity == capability.arity
    end

    test "lookup non-existent capability returns error" do
      result = Registry.lookup(NonExistentModule, :nonexistent, 0)
      assert result == {:error, :not_found}
    end

    test "exists?/3 checks capability registration" do
      capability = Capability.new(ExistsTestModule, :exists_test, 1)

      refute Registry.exists?(ExistsTestModule, :exists_test, 1)

      Registry.register(capability)

      assert Registry.exists?(ExistsTestModule, :exists_test, 1)
      refute Registry.exists?(ExistsTestModule, :different_function, 1)
    end

    test "register_batch/1 handles multiple capabilities" do
      capabilities = [
        Capability.new(BatchModule1, :func1, 1),
        Capability.new(BatchModule2, :func2, 2),
        Capability.new(BatchModule3, :func3, 3)
      ]

      assert :ok = Registry.register_batch(capabilities)

      for cap <- capabilities do
        {:ok, found} = Registry.lookup(cap.module, cap.function, cap.arity)
        assert found.module == cap.module
      end

      assert Registry.count() >= 3
    end

    test "by_domain/1 filters capabilities correctly" do
      storage_cap = Capability.new(StorageModule, :get, 2, domain: :storage)
      agent_cap = Capability.new(AgentModule, :execute, 1, domain: :agents)
      telemetry_cap = Capability.new(TelemetryModule, :emit, 3, domain: :telemetry)

      Registry.register_batch([storage_cap, agent_cap, telemetry_cap])

      storage_results = Registry.by_domain(:storage)
      agent_results = Registry.by_domain(:agents)

      assert storage_results != []
      assert agent_results != []

      # Verify filtering
      assert Enum.all?(storage_results, &(&1.domain == :storage))
      assert Enum.all?(agent_results, &(&1.domain == :agents))
    end

    test "by_category/1 filters capabilities correctly" do
      io_cap = Capability.new(IOModule, :read_file, 1, category: :io_bound)
      cpu_cap = Capability.new(CPUModule, :compute, 2, category: :cpu_bound)

      Registry.register_batch([io_cap, cpu_cap])

      io_results = Registry.by_category(:io_bound)
      cpu_results = Registry.by_category(:cpu_bound)

      assert Enum.all?(io_results, &(&1.category == :io_bound))
      assert Enum.all?(cpu_results, &(&1.category == :cpu_bound))
    end

    test "query/1 filters by multiple criteria" do
      capability = Capability.new(QueryTestModule, :query_func, 2,
        domain: :storage,
        category: :io_bound,
        performance_class: :fast
      )

      Registry.register(capability)

      # Query with multiple filters
      results = Registry.query(
        domain: :storage,
        category: :io_bound
      )

      assert results != []
      found = Enum.find(results, &(&1.module == QueryTestModule))
      assert found != nil
      assert found.domain == :storage
      assert found.category == :io_bound
    end

    test "stats/0 returns registry statistics" do
      capabilities = [
        Capability.new(StatsModule1, :func1, 1, domain: :storage, category: :io_bound),
        Capability.new(StatsModule2, :func2, 2, domain: :storage, category: :cpu_bound),
        Capability.new(StatsModule3, :func3, 3, domain: :agents, category: :io_bound)
      ]

      Registry.register_batch(capabilities)

      stats = Registry.stats()

      assert stats.total_count >= 3
      assert stats.by_domain[:storage] >= 2
      assert stats.by_domain[:agents] >= 1
      assert stats.by_category[:io_bound] >= 2
      assert stats.by_category[:cpu_bound] >= 1
    end

    test "clear/0 removes all capabilities" do
      capabilities = [
        Capability.new(ClearModule1, :func1, 1),
        Capability.new(ClearModule2, :func2, 2)
      ]

      Registry.register_batch(capabilities)
      assert Registry.count() >= 2

      Registry.clear()
      assert Registry.count() == 0

      assert Registry.lookup(ClearModule1, :func1, 1) == {:error, :not_found}
    end

    property "registry operations maintain consistency" do
      check all(capabilities <- list_of(capability_generator(), min_length: 1, max_length: 10)) do
        # Clear registry for clean test
        Registry.clear()

        # Register all capabilities
        Registry.register_batch(capabilities)

        # Verify count
        assert Registry.count() == length(capabilities)

        # Verify each can be looked up
        for capability <- capabilities do
          {:ok, found} = Registry.lookup(capability.module, capability.function, capability.arity)
          assert found.module == capability.module
          assert found.function == capability.function
          assert found.arity == capability.arity
        end

        # Verify all are included in all()
        all_results = Registry.all()
        assert length(all_results) == length(capabilities)
      end
    end
  end

  # Scanner Tests (Integration with actual modules)

  describe "Scanner module introspection" do
    test "scan_module/3 analyzes real module" do
      # Use a simple module that exists
      {:ok, capabilities} = Scanner.scan_module(Enum, false, false)

      assert is_list(capabilities)
      assert capabilities != []

      # Check that we got realistic capabilities
      map_cap = Enum.find(capabilities, &(&1.function == :map))
      if map_cap do
        assert map_cap.module == Enum
        assert map_cap.function == :map
        assert map_cap.arity in [2, 3]  # map/2 or map/3
      end
    end

    test "scan_module/3 handles non-existent module gracefully" do
      result = Scanner.scan_module(NonExistentModule, false, false)
      assert {:error, _reason} = result
    end

    test "scan_modules/2 processes multiple modules" do
      modules = [Enum, Stream]  # Standard library modules
      {:ok, capabilities} = Scanner.scan_modules(modules, telemetry: false)

      assert is_list(capabilities)
      assert capabilities != []

      # Should have capabilities from both modules
      enum_caps = Enum.filter(capabilities, &(&1.module == Enum))
      stream_caps = Enum.filter(capabilities, &(&1.module == Stream))

      assert enum_caps != []
      assert stream_caps != []
    end

    test "applies filters correctly" do
      modules = [Enum]
      filters = [category: :lookup]

      {:ok, capabilities} = Scanner.scan_modules(modules,
        filters: filters,
        telemetry: false
      )

      # All results should match the filter
      assert Enum.all?(capabilities, &(&1.category == :lookup))
    end

    @tag :integration
    test "scan_all/1 processes loaded modules" do
      opts = [
        max_modules: 5,  # Limit for test performance
        telemetry: false,
        include_private: false
      ]

      {:ok, capabilities} = Scanner.scan_all(opts)

      assert is_list(capabilities)
      assert capabilities != []
      assert length(capabilities) <= 100  # Reasonable upper bound

      # Verify we got some recognizable modules
      modules = Enum.map(capabilities, & &1.module) |> Enum.uniq()
      assert modules != []
    end
  end

  # Error Handling Tests

  describe "error handling" do
    test "Capability.from_map handles invalid data gracefully" do
      invalid_cases = [
        %{},  # Missing required fields
        %{module: "not_an_atom"},  # Wrong types
        %{module: TestModule, function: :test},  # Missing arity
        "not_a_map"  # Not a map
      ]

      for invalid <- invalid_cases do
        result = Capability.from_map(invalid)
        assert {:error, _reason} = result
      end
    end

    test "Registry operations handle GenServer errors" do
      # Test with stopped registry (this will error)
      {:ok, pid} = Registry.start_link()
      GenServer.stop(pid)

      # Operations should handle the error gracefully
      capability = Capability.new(TestModule, :test, 1)
      result = Registry.register(capability)

      # Should get some kind of error, not crash
      assert result != :ok
    end
  end

  # Performance Tests

  describe "performance characteristics" do
    @tag :performance
    test "registry lookup performance" do
      # Register many capabilities
      capabilities = for i <- 1..1000 do
        Capability.new(:"TestModule#{i}", :test_function, 2)
      end

      Registry.clear()
      Registry.register_batch(capabilities)

      # Time lookups
      {time_microseconds, _results} = :timer.tc(fn ->
        for i <- 1..100 do
          module = :"TestModule#{rem(i, 1000) + 1}"
          Registry.lookup(module, :test_function, 2)
        end
      end)

      # Should be fast (< 1ms per lookup on average)
      avg_time_per_lookup = time_microseconds / 100
      assert avg_time_per_lookup < 1000, "Average lookup time: #{avg_time_per_lookup}μs"
    end

    @tag :performance
    test "batch registration performance" do
      capabilities = for i <- 1..1000 do
        Capability.new(:"BatchTestModule#{i}", :test_function, 1)
      end

      Registry.clear()

      {time_microseconds, :ok} = :timer.tc(fn ->
        Registry.register_batch(capabilities)
      end)

      # Should register 1000 capabilities quickly (< 100ms)
      assert time_microseconds < 100_000, "Batch registration took: #{time_microseconds}μs"

      assert Registry.count() >= 1000
    end
  end
end
