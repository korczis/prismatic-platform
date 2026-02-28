# Benchmark for full HTTP request cycle performance
#
# Run with: mix run apps/prismatic_api/bench/full_request_bench.exs
#
# This benchmark measures end-to-end request performance including:
# - HTTP request parsing
# - Routing
# - Parameter extraction
# - Dispatch
# - Response serialization
# - HTTP response encoding

Application.ensure_all_started(:prismatic_api)

alias PrismaticApi.Discovery.Registry

IO.puts("\n=== PrismaticApi Full Request Benchmarks ===\n")

# Ensure registry is populated
Registry.rescan()
endpoints = Registry.all_endpoints()

IO.puts("Total endpoints available: #{length(endpoints)}")

# Create test connection
defmodule BenchHelper do
  use Phoenix.ConnTest

  @endpoint PrismaticApi.Endpoint

  def build_test_conn do
    build_conn()
  end

  def do_get(conn, path) do
    get(conn, path)
  end

  def do_post(conn, path, body) do
    conn
    |> put_req_header("content-type", "application/json")
    |> post(path, body)
  end
end

# Pre-build some connections to avoid setup overhead in benchmarks
base_conn = BenchHelper.build_test_conn()

# Find test endpoints
simple_get_endpoint = Enum.find(endpoints, fn ep ->
  ep.http_method == :get and ep.arity == 0
end)

post_endpoint = Enum.find(endpoints, fn ep ->
  ep.http_method == :post
end)

IO.puts("Simple GET endpoint: #{if simple_get_endpoint, do: "/api/v1/#{simple_get_endpoint.app_name}/#{simple_get_endpoint.action_name}", else: "none"}")
IO.puts("POST endpoint: #{if post_endpoint, do: "/api/v1/#{post_endpoint.app_name}/#{post_endpoint.action_name}", else: "none"}")
IO.puts("")

# Build benchmark suite
benchmarks = %{
  "GET /api/v1/health" => fn ->
    BenchHelper.do_get(BenchHelper.build_test_conn(), "/api/v1/health")
  end,
  "GET /api/v1/endpoints" => fn ->
    BenchHelper.do_get(BenchHelper.build_test_conn(), "/api/v1/endpoints")
  end,
  "GET /api/v1/openapi.json" => fn ->
    BenchHelper.do_get(BenchHelper.build_test_conn(), "/api/v1/openapi.json")
  end,
  "GET /api/v1/nonexistent (404)" => fn ->
    BenchHelper.do_get(BenchHelper.build_test_conn(), "/api/v1/nonexistent/endpoint")
  end
}

# Add endpoint-specific benchmarks
if simple_get_endpoint do
  path = "/api/v1/#{simple_get_endpoint.app_name}/#{simple_get_endpoint.action_name}"
  benchmarks = Map.put(benchmarks, "GET discovered endpoint", fn ->
    BenchHelper.do_get(BenchHelper.build_test_conn(), path)
  end)
end

if post_endpoint do
  path = "/api/v1/#{post_endpoint.app_name}/#{post_endpoint.action_name}"
  body = Jason.encode!(%{test: "data"})
  benchmarks = Map.put(benchmarks, "POST discovered endpoint", fn ->
    BenchHelper.do_post(BenchHelper.build_test_conn(), path, body)
  end)
end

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
IO.puts("- Health check: < 10ms")
IO.puts("- Endpoints list: < 50ms")
IO.puts("- OpenAPI spec: < 100ms (may be cached)")
IO.puts("- Discovered endpoint: < 20ms")
IO.puts("- 404 response: < 5ms")
IO.puts("")
