defmodule Mix.Tasks.Prismatic.Claude.Launch do
  @moduledoc """
  Launch A/B testing from Mendel plan (stdin YAML/JSON).

  ## Usage

      echo '{"PLAN": {"mode": "a_b_test", "cohorts": {...}}}' | mix prismatic.claude.launch

  Or with YAML:

      cat mendel_plan.yaml | mix prismatic.claude.launch
  """
  use Mix.Task
  @shortdoc "Launch A/B testing from Mendel plan (stdin YAML/JSON)"
  alias PrismaticClaude.Mendel.Launcher

  @impl true
  def run(_args) do
    Mix.Task.run("app.start")
    {:ok, bin} = IO.read(:stdio, :all) |> then(&{:ok, &1})

    plan =
      case Jason.decode(bin) do
        {:ok, j} ->
          j

        _ ->
          case YamlElixir.read_from_string(bin) do
            {:ok, y} -> y
            _ -> Mix.raise("Invalid plan on stdin (must be YAML or JSON)")
          end
      end

    case Launcher.launch(plan) do
      :ok -> Mix.shell().info("Mendel A/B launch complete (MVP dry-run).")
      {:error, reason} -> Mix.raise("Launch failed: #{inspect(reason)}")
    end
  end
end
