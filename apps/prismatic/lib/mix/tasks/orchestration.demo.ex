defmodule Mix.Tasks.Orchestration.Demo do
  @moduledoc """
  Run P0 Orchestration Skeleton demonstrations.

  ## Usage

      # Run OSINT investigation demo
      mix orchestration.demo

      # Run failure scenario demo
      mix orchestration.demo --failure

      # Run concurrent operations demo
      mix orchestration.demo --concurrent

      # Run all demos
      mix orchestration.demo --all

  ## Options

      --failure    Run failure scenario demonstration
      --concurrent Run concurrent operations demonstration (default: 5 sessions)
      --sessions N Number of concurrent sessions (requires --concurrent)
      --all        Run all demonstrations sequentially

  """

  @shortdoc "Run P0 Orchestration Skeleton demonstrations"

  use Mix.Task

  alias Prismatic.OrchestrationDemo

  @impl Mix.Task
  def run(args) do
    # Start required applications
    Mix.Task.run("app.start")

    {opts, _, _} =
      OptionParser.parse(args,
        switches: [
          failure: :boolean,
          concurrent: :boolean,
          sessions: :integer,
          all: :boolean
        ]
      )

    cond do
      Map.get(opts, :all) ->
        run_all_demos(opts)

      Map.get(opts, :failure) ->
        OrchestrationDemo.run_failure_scenario()

      Map.get(opts, :concurrent) ->
        num_sessions = Map.get(opts, :sessions, 5)
        OrchestrationDemo.run_concurrent_demo(num_sessions)

      true ->
        OrchestrationDemo.run_osint_investigation()
    end

    Mix.shell().info("\n✅ Demo completed successfully")
  end

  defp run_all_demos(opts) do
    Mix.shell().info("Running all P0 Orchestration demonstrations...\n")

    # Demo 1: OSINT Investigation
    Mix.shell().info("=== Demo 1: OSINT Investigation ===\n")
    OrchestrationDemo.run_osint_investigation()

    receive do
    after
      1000 -> :ok
    end

    # Demo 2: Failure Scenario
    Mix.shell().info("\n=== Demo 2: Failure Scenario ===\n")
    OrchestrationDemo.run_failure_scenario()

    receive do
    after
      1000 -> :ok
    end

    # Demo 3: Concurrent Operations
    Mix.shell().info("\n=== Demo 3: Concurrent Operations ===\n")
    num_sessions = Map.get(opts, :sessions, 5)
    OrchestrationDemo.run_concurrent_demo(num_sessions)

    Mix.shell().info("\n" <> String.duplicate("=", 70))
    Mix.shell().info("ALL DEMONSTRATIONS COMPLETED")
    Mix.shell().info(String.duplicate("=", 70) <> "\n")
  end
end
