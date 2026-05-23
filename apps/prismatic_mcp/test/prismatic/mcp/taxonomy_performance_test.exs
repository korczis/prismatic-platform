defmodule Prismatic.MCP.TaxonomyPerformanceTest do
  @moduledoc """
  Performance benchmarks for the merged MCP tool surface.

  Verifies that integration of Foundation 17 plus the seven category
  modules stays within performance budgets aligned with the PERF
  pillar (page load <250 ms, server render <100 ms, health check
  <10 ms). These are micro-budgets for in-process tool surface
  operations, not end-to-end Phoenix targets.

  Skip via: `mix test --exclude perf`
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.{Foundation, SecurityPolicy, ToolRegistry, ToolSpec}

  # Strict micro-budgets — well under PERF pillar limits because these
  # are pure in-memory transformations on ≤500 tool specs.
  # 50 ms for full surface assembly
  @budget_all_tool_specs_us 50_000
  # 80 ms to populate full registry
  @budget_registry_populate_us 80_000
  # 0.1 ms per MCP serialization
  @budget_per_spec_serialize_us 100
  # 0.1 ms per security authorize
  @budget_per_spec_authorize_us 100
  # 5 ms to fetch a category
  @budget_category_query_us 5_000

  @moduletag :perf

  describe "Foundation.all_tool_specs/0 performance" do
    test "assembles full tool surface within budget" do
      # Warm up
      Foundation.all_tool_specs()

      {us, specs} = :timer.tc(fn -> Foundation.all_tool_specs() end)

      assert map_size(specs) >= 17

      assert us <= @budget_all_tool_specs_us,
             "Foundation.all_tool_specs/0 took #{us}us, exceeds budget #{@budget_all_tool_specs_us}us"
    end

    test "category_module_manifest/0 stays under budget" do
      Foundation.category_module_manifest()

      {us, manifest} = :timer.tc(fn -> Foundation.category_module_manifest() end)

      assert is_map(manifest)

      assert us <= @budget_all_tool_specs_us,
             "category_module_manifest/0 took #{us}us, exceeds budget"
    end
  end

  describe "ToolRegistry batch-register performance" do
    test "populates registry within budget" do
      specs =
        Foundation.all_tool_specs()
        |> Map.values()
        |> Enum.map(&spec_to_registry_tool/1)

      # Warm up
      _ = ToolRegistry.new() |> ToolRegistry.register_tool_batch(specs)

      {us, registry} =
        :timer.tc(fn ->
          ToolRegistry.new() |> ToolRegistry.register_tool_batch(specs)
        end)

      assert ToolRegistry.count(registry) == length(specs)

      assert us <= @budget_registry_populate_us,
             "Registry populate took #{us}us, exceeds budget #{@budget_registry_populate_us}us"
    end

    test "get_tools_by_category stays under budget per query" do
      specs =
        Foundation.all_tool_specs()
        |> Map.values()
        |> Enum.map(&spec_to_registry_tool/1)

      registry = ToolRegistry.new() |> ToolRegistry.register_tool_batch(specs)

      for cat <- [:observe, :search, :memory, :act, :verify, :operate, :reason] do
        {us, tools} = :timer.tc(fn -> ToolRegistry.get_tools_by_category(registry, cat) end)

        assert is_list(tools)

        assert us <= @budget_category_query_us,
               "get_tools_by_category(#{cat}) took #{us}us, exceeds #{@budget_category_query_us}us"
      end
    end
  end

  describe "per-spec operation performance" do
    test "to_mcp_tool/1 stays under per-spec budget" do
      specs = Foundation.all_tool_specs() |> Map.values()

      # Warm up
      Enum.each(specs, &ToolSpec.to_mcp_tool/1)

      {total_us, _} =
        :timer.tc(fn ->
          Enum.each(specs, &ToolSpec.to_mcp_tool/1)
        end)

      per_spec = div(total_us, max(length(specs), 1))

      assert per_spec <= @budget_per_spec_serialize_us,
             "to_mcp_tool averaged #{per_spec}us/spec, exceeds budget #{@budget_per_spec_serialize_us}us"
    end

    test "SecurityPolicy.classify_risk_level/1 stays under per-spec budget" do
      specs = Foundation.all_tool_specs() |> Map.values()

      # Warm up
      Enum.each(specs, &SecurityPolicy.classify_risk_level/1)

      {total_us, _} =
        :timer.tc(fn ->
          Enum.each(specs, &SecurityPolicy.classify_risk_level/1)
        end)

      per_spec = div(total_us, max(length(specs), 1))

      assert per_spec <= @budget_per_spec_authorize_us,
             "classify_risk_level averaged #{per_spec}us/spec, exceeds budget #{@budget_per_spec_authorize_us}us"
    end
  end

  describe "concurrent access stress test" do
    test "100 concurrent all_tool_specs/0 calls do not race" do
      tasks =
        for _ <- 1..100 do
          Task.async(fn -> Foundation.all_tool_specs() end)
        end

      results = Task.await_many(tasks, 5_000)

      # All 100 results must be identical (deterministic merge)
      first = hd(results)
      assert map_size(first) >= 17

      assert Enum.all?(results, fn r -> Map.keys(r) == Map.keys(first) end),
             "Concurrent calls returned divergent tool sets"
    end

    test "registry survives 50 concurrent batch registrations" do
      specs =
        Foundation.all_tool_specs()
        |> Map.values()
        |> Enum.map(&spec_to_registry_tool/1)

      tasks =
        for _ <- 1..50 do
          Task.async(fn ->
            ToolRegistry.new() |> ToolRegistry.register_tool_batch(specs)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      assert length(results) == 50
      assert Enum.all?(results, fn r -> ToolRegistry.count(r) == length(specs) end)
    end
  end

  describe "memory footprint" do
    test "merged tool surface stays below 1 MB process heap" do
      # Force a fresh GC and measure
      :erlang.garbage_collect(self())
      before = :erlang.process_info(self(), :memory) |> elem(1)

      specs = Foundation.all_tool_specs()

      registry =
        ToolRegistry.new()
        |> ToolRegistry.register_tool_batch(
          specs
          |> Map.values()
          |> Enum.map(&spec_to_registry_tool/1)
        )

      # Keep refs alive
      _ = {specs, registry}

      after_mem = :erlang.process_info(self(), :memory) |> elem(1)
      delta_kb = div(after_mem - before, 1024)

      assert delta_kb < 1024,
             "Merged tool surface used #{delta_kb} KB process heap, exceeds 1024 KB budget"
    end
  end

  # ---------------------------------------------------------------------------
  # Helpers
  # ---------------------------------------------------------------------------

  defp spec_to_registry_tool(%ToolSpec{} = spec) do
    %{
      name: spec.name,
      description: spec.summary,
      inputSchema: spec.input_schema,
      handler: spec.handler,
      category: spec.category,
      taxonomy_category: spec.taxonomy_category,
      read_only?: spec.read_only?,
      auth_scope: spec.auth_scope
    }
  end
end
