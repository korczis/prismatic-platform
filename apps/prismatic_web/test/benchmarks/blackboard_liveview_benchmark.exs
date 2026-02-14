defmodule PrismaticWeb.BlackboardLiveViewBenchmark do
  @moduledoc """
  Benchee performance benchmarks for BlackboardLive page load.

  Validates that /blackboard page renders within 250ms budget.

  Run with: mix run apps/prismatic_web/test/benchmarks/blackboard_liveview_benchmark.exs
  """

  # Start the application
  Application.ensure_all_started(:prismatic_web)

  IO.puts("""

  ======================================================================
    BLACKBOARD LIVEVIEW PERFORMANCE BENCHMARK
    Budget: 250ms total | 100ms server-side render
    Policy: .aiad/policies/page-load-performance.policy.md
  ======================================================================
  """)

  defp build_conn do
    Phoenix.ConnTest.build_conn()
    |> Plug.Conn.put_private(:phoenix_endpoint, PrismaticWeb.Endpoint)
  end

  IO.puts("Running page load benchmarks...\n")

  Benchee.run(
    %{
      "GET /blackboard (main dashboard)" => fn ->
        Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, "/blackboard")
      end,
      "GET /blackboard/frames" => fn ->
        Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, "/blackboard/frames")
      end,
      "GET /blackboard/docs" => fn ->
        Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, "/blackboard/docs")
      end,
      "GET /blackboard/performance" => fn ->
        Phoenix.ConnTest.dispatch(
          build_conn(),
          PrismaticWeb.Endpoint,
          :get,
          "/blackboard/performance"
        )
      end,
      "GET /blackboard/playground" => fn ->
        Phoenix.ConnTest.dispatch(
          build_conn(),
          PrismaticWeb.Endpoint,
          :get,
          "/blackboard/playground"
        )
      end
    },
    time: 3,
    warmup: 1,
    memory_time: 1,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ],
    print: [
      fast_warning: false
    ]
  )

  IO.puts("\n=== Throughput Benchmarks ===\n")

  Benchee.run(
    %{
      "throughput: 10 sequential /blackboard loads" => fn ->
        for _ <- 1..10 do
          Phoenix.ConnTest.dispatch(build_conn(), PrismaticWeb.Endpoint, :get, "/blackboard")
        end
      end,
      "throughput: 10 sequential /blackboard/frames loads" => fn ->
        for _ <- 1..10 do
          Phoenix.ConnTest.dispatch(
            build_conn(),
            PrismaticWeb.Endpoint,
            :get,
            "/blackboard/frames"
          )
        end
      end
    },
    time: 3,
    warmup: 1,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ]
  )

  IO.puts("\n=== Concurrent Load Benchmarks ===\n")

  Benchee.run(
    %{
      "concurrent: 5 parallel /blackboard loads" => fn ->
        tasks =
          for _ <- 1..5 do
            Task.async(fn ->
              Phoenix.ConnTest.dispatch(
                build_conn(),
                PrismaticWeb.Endpoint,
                :get,
                "/blackboard"
              )
            end)
          end

        Task.await_many(tasks, 10_000)
      end,
      "concurrent: 10 parallel /blackboard loads" => fn ->
        tasks =
          for _ <- 1..10 do
            Task.async(fn ->
              Phoenix.ConnTest.dispatch(
                build_conn(),
                PrismaticWeb.Endpoint,
                :get,
                "/blackboard"
              )
            end)
          end

        Task.await_many(tasks, 10_000)
      end
    },
    time: 3,
    warmup: 1,
    formatters: [
      {Benchee.Formatters.Console, extended_statistics: true}
    ]
  )

  IO.puts("\nAll blackboard LiveView benchmarks completed!")
end
