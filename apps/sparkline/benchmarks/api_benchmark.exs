defmodule Sparkline.Benchmarks.ApiBenchmark do
  @moduledoc """
  API endpoint performance benchmarks.
  Tests HTTP request/response cycles for all major endpoints.
  """

  use Plug.Test
  import Phoenix.ConnTest
  import Sparkline.Factory

  alias SparklineWeb.Router

  def run do
    # Setup test data
    test_data = setup_test_data()

    Benchee.run(
      %{
        "POST /api/v1/analyze (lite)" => fn ->
          conn(:post, "/api/v1/analyze", %{
            "text" => "Test content for analysis",
            "mode" => "lite"
          })
          |> put_req_header("x-api-key", test_data.api_key)
          |> put_req_header("content-type", "application/json")
          |> Router.call([])
        end,

        "POST /api/v1/analyze (pro)" => fn ->
          conn(:post, "/api/v1/analyze", %{
            "text" => "Test content for detailed analysis with more context",
            "mode" => "pro"
          })
          |> put_req_header("x-api-key", test_data.api_key)
          |> put_req_header("content-type", "application/json")
          |> Router.call([])
        end,

        "POST /api/v1/auth/login" => fn ->
          conn(:post, "/api/v1/auth/login", %{
            "email" => test_data.user.email,
            "password" => "password123"
          })
          |> put_req_header("content-type", "application/json")
          |> Router.call([])
        end,

        "GET /api/v1/users/me" => fn ->
          conn(:get, "/api/v1/users/me")
          |> put_req_header("authorization", "Bearer #{test_data.jwt_token}")
          |> Router.call([])
        end,

        "GET /api/v1/workspaces/:id/stats" => fn ->
          conn(:get, "/api/v1/workspaces/#{test_data.workspace.id}/stats")
          |> put_req_header("authorization", "Bearer #{test_data.jwt_token}")
          |> Router.call([])
        end,

        "POST /api/v1/workspaces/:id/api_keys" => fn ->
          conn(:post, "/api/v1/workspaces/#{test_data.workspace.id}/api_keys", %{
            "name" => "Benchmark Key #{:rand.uniform(1000)}",
            "permissions" => ["read", "write"]
          })
          |> put_req_header("authorization", "Bearer #{test_data.jwt_token}")
          |> put_req_header("content-type", "application/json")
          |> Router.call([])
        end,

        "Concurrent API requests (10)" => fn ->
          1..10
          |> Task.async_stream(fn _ ->
            conn(:post, "/api/v1/analyze", %{
              "text" => "Concurrent test #{:rand.uniform(1000)}",
              "mode" => "lite"
            })
            |> put_req_header("x-api-key", test_data.api_key)
            |> put_req_header("content-type", "application/json")
            |> Router.call([])
          end, max_concurrency: 10)
          |> Enum.to_list()
        end,

        "Rate limited requests" => fn ->
          # Simulate rate limiting check
          conn(:post, "/api/v1/analyze", %{
            "text" => "Rate limit test",
            "mode" => "lite"
          })
          |> put_req_header("x-api-key", test_data.rate_limited_key)
          |> put_req_header("content-type", "application/json")
          |> Router.call([])
        end
      },
      time: 10,
      warmup: 3,
      parallel: 4,
      memory_time: 2,
      formatters: [
        {Benchee.Formatters.Console,
          extended_statistics: true,
          comparison: true
        },
        {Benchee.Formatters.HTML,
          file: "benchmarks/output/api_benchmark.html",
          auto_open: false
        },
        {Benchee.Formatters.JSON,
          file: "benchmarks/output/api_benchmark.json"
        }
      ],
      save: [path: "benchmarks/saves/api_benchmark.benchee"],
      before_scenario: fn _input ->
        # Ensure database connections are warm
        Ecto.Adapters.SQL.query!(Sparkline.Repo, "SELECT 1")
        # Clear any caches
        Cachex.clear!(:api_cache)
        :ok
      end
    )

    analyze_results()
  end

  defp setup_test_data do
    # Create test user and workspace
    user = insert(:user, confirmed_at: DateTime.utc_now())
    workspace = insert(:pro_workspace, owner: user)

    # Create API keys
    api_key = insert(:api_key, workspace: workspace, rate_limit: 10_000)
    rate_limited_key = insert(:api_key, workspace: workspace, rate_limit: 5)

    # Generate JWT token
    {:ok, jwt_token, _claims} = Sparkline.Auth.Guardian.encode_and_sign(user)

    %{
      user: user,
      workspace: workspace,
      api_key: api_key.key,
      rate_limited_key: rate_limited_key.key,
      jwt_token: jwt_token
    }
  end

  defp analyze_results do
    IO.puts("\n" <> IO.ANSI.cyan() <> "=== API Performance Analysis ===" <> IO.ANSI.reset())

    case File.read("benchmarks/output/api_benchmark.json") do
      {:ok, content} ->
        results = Jason.decode!(content)

        Enum.each(results["scenarios"], fn scenario ->
          name = scenario["name"]
          stats = scenario["run_time_data"]["statistics"]

          mean_ms = stats["mean"] / 1_000_000
          median_ms = stats["median"] / 1_000_000
          p95_ms = Map.get(stats["percentiles"], "95", stats["median"]) / 1_000_000
          p99_ms = Map.get(stats["percentiles"], "99", stats["median"]) / 1_000_000

          IO.puts("\n#{IO.ANSI.bright()}#{name}#{IO.ANSI.reset()}")
          IO.puts("  Mean:   #{format_time(mean_ms)}")
          IO.puts("  Median: #{format_time(median_ms)}")
          IO.puts("  P95:    #{format_time(p95_ms)}")
          IO.puts("  P99:    #{format_time(p99_ms)}")

          # Check against targets
          cond do
            String.contains?(name, "lite") and p95_ms < 100 ->
              IO.puts(IO.ANSI.green() <> "  ✓ Meets lite mode target (< 100ms)" <> IO.ANSI.reset())
            String.contains?(name, "pro") and p95_ms < 1500 ->
              IO.puts(IO.ANSI.green() <> "  ✓ Meets pro mode target (< 1500ms)" <> IO.ANSI.reset())
            String.contains?(name, "auth") and p95_ms < 50 ->
              IO.puts(IO.ANSI.green() <> "  ✓ Meets auth target (< 50ms)" <> IO.ANSI.reset())
            true ->
              IO.puts(IO.ANSI.yellow() <> "  ⚠ No specific target defined" <> IO.ANSI.reset())
          end
        end)

      {:error, _} ->
        IO.puts(IO.ANSI.red() <> "Failed to read benchmark results" <> IO.ANSI.reset())
    end

    IO.puts("\n" <> IO.ANSI.cyan() <> "=================================" <> IO.ANSI.reset())
  end

  defp format_time(ms) when ms < 1, do: "#{Float.round(ms * 1000, 2)} μs"
  defp format_time(ms) when ms < 1000, do: "#{Float.round(ms, 2)} ms"
  defp format_time(ms), do: "#{Float.round(ms / 1000, 2)} s"
end

# Run if executed directly
if System.get_env("RUN_BENCHMARK") == "true" do
  Sparkline.Benchmarks.ApiBenchmark.run()
end
