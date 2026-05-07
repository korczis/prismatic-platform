# Benchmark for request dispatch performance
#
# Run with: mix run apps/prismatic_api/bench/dispatch_bench.exs
#
# This benchmark measures:
# - Full dispatch cycle time
# - Parameter coercion time
# - Response serialization time
# - Cache performance impact

Application.ensure_all_started(:prismatic_api)

alias PrismaticApi.Cache.{CacheManager, ResponseCache}
alias PrismaticApi.Discovery.Registry
alias PrismaticApi.Plugs.{ParamCoercion, Serializer}

IO.puts("\n=== PrismaticApi Dispatch Benchmarks ===\n")

# Ensure registry is populated
Registry.rescan()
endpoints = Registry.all_endpoints()

IO.puts("Total endpoints: #{length(endpoints)}")

# Find endpoints of different complexities
simple_endpoint = Enum.find(endpoints, fn ep -> ep.arity == 0 and ep.http_method == :get end)
params_endpoint = Enum.find(endpoints, fn ep -> ep.arity > 0 and ep.http_method == :get end)
complex_endpoint = Enum.find(endpoints, fn ep -> ep.http_method == :post end)

IO.puts("Simple endpoint: #{if simple_endpoint, do: "#{simple_endpoint.app_name}/#{simple_endpoint.action_name}", else: "none"}")
IO.puts("Params endpoint: #{if params_endpoint, do: "#{params_endpoint.app_name}/#{params_endpoint.action_name}", else: "none"}")
IO.puts("Complex endpoint: #{if complex_endpoint, do: "#{complex_endpoint.app_name}/#{complex_endpoint.action_name}", else: "none"}")
IO.puts("")

# Sample parameters
sample_params = %{"id" => "test-123", "name" => "Test Item", "count" => "42"}

# Build sample endpoint def for coercion testing
sample_endpoint_def = if params_endpoint do
  params_endpoint
else
  %{
    param_specs: [
      %{name: :id, type: :string, type_schema: %{type: :string}, required: true},
      %{name: :name, type: :string, type_schema: %{type: :string}, required: true},
      %{name: :count, type: :integer, type_schema: %{type: :integer}, required: false}
    ]
  }
end

# Sample response data
simple_response = {:ok, %{id: "123", name: "Test"}}
complex_response = {:ok, %{
  data: Enum.map(1..100, fn i -> %{id: i, name: "Item #{i}"} end),
  meta: %{total: 100, page: 1}
}}

benchmarks = %{
  "registry_lookup" => fn ->
    Registry.lookup("test_facade", "get_item")
  end,
  "param_coercion_simple" => fn ->
    ParamCoercion.coerce_params(sample_params, sample_endpoint_def)
  end,
  "serialize_simple_response" => fn ->
    Serializer.serialize_result(simple_response)
  end,
  "serialize_complex_response" => fn ->
    Serializer.serialize_result(complex_response)
  end,
  "full_serialize_and_encode" => fn ->
    simple_response
    |> Serializer.serialize_result()
    |> Jason.encode!()
  end
}

# Add endpoint-specific benchmarks if endpoints exist
if simple_endpoint do
  benchmarks = Map.put(benchmarks, "dispatch_simple_endpoint", fn ->
    try do
      apply(simple_endpoint.module, simple_endpoint.function, [])
    rescue
      _ -> {:error, :benchmark_error}
    end
  end)
end

# Add cache benchmarks
benchmarks = Map.merge(benchmarks, %{
  "cache_miss" => fn ->
    key = {:benchmark, :rand.uniform(1_000_000)}
    CacheManager.get(key)
  end,
  "cache_put_get" => fn ->
    key = {:benchmark, :erlang.unique_integer()}
    CacheManager.put(key, %{data: "test"})
    CacheManager.get(key)
  end
})

Benchee.run(
  benchmarks,
  time: 5,
  memory_time: 2,
  warmup: 2,
  formatters: [
    Benchee.Formatters.Console
  ]
)

IO.puts("\n=== Performance Targets ===")
IO.puts("- registry_lookup: < 100us")
IO.puts("- param_coercion: < 500us")
IO.puts("- serialize_simple_response: < 100us")
IO.puts("- full dispatch cycle: < 5ms")
IO.puts("- cache operations: < 10us")
IO.puts("")
