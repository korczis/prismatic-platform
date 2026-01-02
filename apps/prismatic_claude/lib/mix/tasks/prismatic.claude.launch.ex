defmodule Mix.Tasks.Prismatic.Claude.Launch do
  @moduledoc """
  Launch A/B testing from Mendel plan (stdin YAML/JSON).

  ## Usage

      # Dry-run mode (safe, no network calls)
      echo '{"PLAN": {"mode": "a_b_test", "cohorts": {...}}}' | mix prismatic.claude.launch

      # Real mode (actual LLM provider calls)
      cat mendel_plan.yaml | mix prismatic.claude.launch --real

  ## Flags

      --real    Use real LLM providers instead of dry-run simulation
  """
  use Mix.Task
  @shortdoc "Launch A/B testing from Mendel plan (stdin YAML/JSON)"
  alias PrismaticClaude.Mendel.Launcher

  @impl true
  @spec run(term()) :: term()
  @doc """
  Executes run.

    iex> Mix.Tasks.Prismatic.Claude.Launch.run(arg_1)
    result

    iex> Mix.Tasks.Prismatic.Claude.Launch.run(arg_2)
    result

    iex> Mix.Tasks.Prismatic.Claude.Launch.run(arg_3)
    result
  """
  def run(args) do
    Mix.Task.run("app.start")

    {parsed_args, _remaining, _invalid} =
      OptionParser.parse(args,
        switches: [real: :boolean],
        aliases: [r: :real]
      )

    mode = if Keyword.get(parsed_args, :real), do: :real, else: :dry

    bin = IO.read(:stdio, :eof)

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

    case Launcher.launch(plan, mode: mode) do
      :ok ->
        mode_desc = if mode == :real, do: "real LLM calls", else: "dry-run simulation"
        Mix.shell().info("Mendel A/B launch complete (#{mode_desc}).")

      {:error, reason} ->
        Mix.raise("Launch failed: #{inspect(reason)}")
    end
  end
end
