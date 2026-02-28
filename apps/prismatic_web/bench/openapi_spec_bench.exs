defmodule PrismaticWeb.Bench.OpenApiSpecBench do
  @moduledoc """
  Benchee benchmarks for OpenAPI specification generation performance.

  ## Running Benchmarks

      mix run apps/prismatic_web/bench/openapi_spec_bench.exs

  ## Performance Targets

  - OpenAPI spec generation: < 100ms (p99)
  - Schema validation: < 10ms per schema
  - Swagger UI rendering: < 200ms (p99)
  - Large response serialization: < 50ms for 1MB payload

  ## Metrics Tracked

  - **Throughput**: Operations per second
  - **Latency**: p50, p95, p99, max
  - **Memory**: Allocation and garbage collection
  - **Reduction Count**: BEAM reduction usage
  """

  alias OpenApiSpex.OpenApi
  alias PrismaticWeb.ApiSpec
  alias PrismaticWeb.Router

  # Setup test connection and data
  defmodule TestHelper do
    @moduledoc false

    def build_conn do
      Plug.Test.conn(:get, "/api/openapi")
    end

    def build_large_payload(size_kb) do
      # Generate realistic JSON payload for serialization benchmarks
      items = for i <- 1..div(size_kb, 2) do
        %{
          id: "item_#{i}",
          name: "Test Item #{i}",
          description: String.duplicate("Lorem ipsum dolor sit amet. ", 10),
          metadata: %{
            created_at: DateTime.utc_now() |> DateTime.to_iso8601(),
            tags: ["tag1", "tag2", "tag3"],
            nested: %{value: i, computed: i * 2}
          }
        }
      end

      %{data: items, total: length(items), page: 1}
    end

    def random_schema_ref do
      schemas = [
        "MCPResponse",
        "MCPError",
        "MCPExecRequest",
        "MCPManifest",
        "MCPState",
        "MCPTool",
        "HealthCheck",
        "Error"
      ]

      Enum.random(schemas)
    end
  end

  # Benchmark configuration
  config = [
    time: 10,
    memory_time: 2,
    reduction_time: 2,
    warmup: 2,
    parallel: 1,
    formatters: [
      {Benchee.Formatters.HTML, file: "apps/prismatic_web/bench/results/openapi_spec.html"},
      {Benchee.Formatters.Console, extended_statistics: true},
      {Benchee.Formatters.Markdown, file: "apps/prismatic_web/bench/results/openapi_spec.md"}
    ],
    save: [path: "apps/prismatic_web/bench/results/openapi_spec.benchee"],
    print: [
      fast_warning: false,
      configuration: true
    ]
  end

  # Define benchmarks
  Benchee.run(
    %{
      # Core OpenAPI spec generation
      "openapi_spec_generation" => fn ->
        ApiSpec.spec()
      end,

      # Spec with path extraction from router
      "spec_with_router_paths" => fn ->
        spec = ApiSpec.spec()
        OpenApiSpex.Paths.from_router(Router)
        spec
      end,

      # JSON encoding of complete spec
      "spec_json_encoding" => fn ->
        spec = ApiSpec.spec()
        Jason.encode!(spec)
      end,

      # Schema reference resolution
      "schema_reference_resolution" => fn ->
        spec = ApiSpec.spec()
        schema_name = TestHelper.random_schema_ref()
        get_in(spec.components.schemas, [schema_name])
      end,

      # Small payload serialization (typical API response)
      "serialize_small_response" => fn ->
        payload = TestHelper.build_large_payload(1) # 1KB
        Jason.encode!(payload)
      end,

      # Medium payload serialization
      "serialize_medium_response" => fn ->
        payload = TestHelper.build_large_payload(100) # 100KB
        Jason.encode!(payload)
      end,

      # Large payload serialization (stress test)
      "serialize_large_response" => fn ->
        payload = TestHelper.build_large_payload(1000) # 1MB
        Jason.encode!(payload)
      end,

      # OpenAPI spec caching simulation
      "spec_with_caching" => fn ->
        # Simulate cached spec retrieval
        case :ets.lookup(:openapi_cache, :spec) do
          [{:spec, cached}] ->
            cached

          [] ->
            spec = ApiSpec.spec()
            :ets.insert(:openapi_cache, {:spec, spec})
            spec
        end
      end,

      # Schema validation (simulated)
      "schema_validation" => fn ->
        # Simulate request validation against OpenAPI schema
        request_data = %{
          tool: "system.health",
          args: %{},
          dry_run: false,
          timeout_ms: 30_000
        }

        # Basic validation logic
        required_fields = [:tool, :args]
        Enum.all?(required_fields, &Map.has_key?(request_data, &1))
      end,

      # Tags and operations extraction
      "extract_tags_and_operations" => fn ->
        spec = ApiSpec.spec()

        operations =
          spec.paths
          |> Enum.flat_map(fn {_path, operations} ->
            operations
            |> Map.values()
            |> Enum.filter(&is_map/1)
          end)

        tags = spec.tags || []
        {tags, operations}
      end,

      # Security schemes resolution
      "resolve_security_schemes" => fn ->
        spec = ApiSpec.spec()
        get_in(spec.components, [:securitySchemes]) || %{}
      end,

      # Complete OpenAPI endpoint simulation
      "complete_openapi_endpoint" => fn ->
        spec = ApiSpec.spec()
        json = Jason.encode!(spec)
        byte_size(json)
      end
    },
    config
  )

  # Validation assertions
  IO.puts("\n\n=== Performance Validation ===\n")

  # Load results and validate targets
  results_path = "apps/prismatic_web/bench/results/openapi_spec.benchee"

  if File.exists?(results_path) do
    {:ok, results} = File.read(results_path)
    {:ok, data} = :erlang.binary_to_term(results) |> elem(1) |> Jason.decode()

    # Check if spec generation is under 100ms (p99)
    spec_gen_stats = get_in(data, ["scenarios", "openapi_spec_generation", "run_time_statistics"])

    if spec_gen_stats do
      p99 = get_in(spec_gen_stats, ["percentiles", "99"]) || 0

      if p99 < 100_000 do
        IO.puts("✅ OpenAPI spec generation p99: #{Float.round(p99 / 1000, 2)}ms (target: < 100ms)")
      else
        IO.puts("⚠️  OpenAPI spec generation p99: #{Float.round(p99 / 1000, 2)}ms (target: < 100ms)")
      end
    end

    IO.puts("\nBenchmark results saved to apps/prismatic_web/bench/results/")
    IO.puts("- HTML report: openapi_spec.html")
    IO.puts("- Markdown report: openapi_spec.md")
    IO.puts("- Raw data: openapi_spec.benchee")
  else
    IO.puts("⚠️  Benchmark results not saved yet. Run the benchmark again.")
  end
end

# Setup ETS table for caching benchmark
:ets.new(:openapi_cache, [:named_table, :public, :set])
