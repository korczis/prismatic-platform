# Benchmark for module discovery performance
#
# Run with: mix run apps/prismatic_api/bench/discovery_bench.exs
#
# This benchmark measures:
# - Full module scan time
# - Single module scan time
# - Function filtering performance
# - Type mapping performance

Application.ensure_all_started(:prismatic_api)

alias PrismaticApi.Discovery.{FunctionFilter, ModuleFilter, Registry, Scanner}
alias PrismaticApi.Types.Mapper

# Warm up - ensure everything is loaded
IO.puts("\nWarming up...")
Scanner.discover_facade_modules()
Registry.rescan()
IO.puts("Warm-up complete.\n")

# Get some test data
modules = Scanner.discover_facade_modules()
test_module = hd(modules)

# Sample spec AST for type mapping benchmarks
sample_spec_ast = {:type, 0, :fun, [
  {:type, 0, :product, [
    {:type, 0, :binary, []},
    {:type, 0, :map, []},
    {:type, 0, :list, [{:type, 0, :integer, []}]}
  ]},
  {:type, 0, :union, [
    {:type, 0, :tuple, [{:atom, 0, :ok}, {:type, 0, :map, []}]},
    {:type, 0, :tuple, [{:atom, 0, :error}, {:type, 0, :atom, []}]}
  ]}
]}

complex_type_ast = {:type, 0, :map, [
  {:type, 0, :map_field_exact, [{:atom, 0, :id}, {:type, 0, :binary, []}]},
  {:type, 0, :map_field_exact, [{:atom, 0, :count}, {:type, 0, :integer, []}]},
  {:type, 0, :map_field_exact, [{:atom, 0, :items}, {:type, 0, :list, [{:type, 0, :map, []}]}]},
  {:type, 0, :map_field_assoc, [{:type, 0, :atom, []}, {:type, 0, :any, []}]}
]}

IO.puts("=== PrismaticApi Discovery Benchmarks ===\n")
IO.puts("Modules discovered: #{length(modules)}")
IO.puts("Test module: #{inspect(test_module)}\n")

Benchee.run(
  %{
    "discover_facade_modules" => fn ->
      Scanner.discover_facade_modules()
    end,
    "scan_all_modules" => fn ->
      Scanner.scan_all()
    end,
    "scan_single_module" => fn ->
      Scanner.scan_module(test_module)
    end,
    "module_filter_check" => fn ->
      ModuleFilter.allowed?(test_module)
    end,
    "type_mapping_simple" => fn ->
      Mapper.resolve_type({:type, 0, :binary, []})
    end,
    "type_mapping_complex" => fn ->
      Mapper.resolve_type(complex_type_ast)
    end,
    "type_mapping_function_spec" => fn ->
      Mapper.parse_params(sample_spec_ast)
    end,
    "type_mapping_return_type" => fn ->
      Mapper.parse_return_type(sample_spec_ast)
    end,
    "registry_lookup" => fn ->
      Registry.lookup("test_facade", "get_item")
    end,
    "registry_all_endpoints" => fn ->
      Registry.all_endpoints()
    end,
    "registry_count" => fn ->
      Registry.count()
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 2,
  formatters: [
    Benchee.Formatters.Console
  ]
)

IO.puts("\n=== Performance Targets ===")
IO.puts("- discover_facade_modules: < 10ms")
IO.puts("- scan_all_modules: < 100ms")
IO.puts("- scan_single_module: < 5ms")
IO.puts("- type_mapping_simple: < 100us")
IO.puts("- type_mapping_complex: < 500us")
IO.puts("- registry_lookup: < 100us")
IO.puts("")
