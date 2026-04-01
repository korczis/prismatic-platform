defmodule Mix.Tasks.Llm.Models do
  @moduledoc """
  List available models from all healthy LLM providers.

  Queries each healthy provider for its available models and displays
  a consolidated table. Providers that are down or unreachable are
  skipped with a warning.

  ## Usage

      mix llm.models

  ## Output

  Displays a table with columns: provider, model_id, name.
  Skips unhealthy providers with a warning message.
  """

  @shortdoc "List available LLM models from all providers"

  use Mix.Task

  alias Prismatic.LLM.Health

  @impl Mix.Task
  @spec run(term()) :: :ok
  def run(_args) do
    Mix.Task.run("app.start")

    shell = Mix.shell()
    shell.info("\nDiscovering models from LLM providers...\n")

    health_results = Health.check_all()
    providers = Health.registered_providers()

    {models, skipped} = collect_models(providers, health_results)

    Enum.each(skipped, fn {provider_id, reason} ->
      shell.info(
        IO.ANSI.yellow() <>
          "  Skipping #{provider_id}: #{reason}" <>
          IO.ANSI.reset()
      )
    end)

    if skipped != [] and models != [], do: shell.info("")

    case models do
      [] ->
        shell.error("No models found from any provider.")

      _ ->
        print_table(shell, models)
        shell.info("\n  #{length(models)} model(s) from #{count_providers(models)} provider(s)")
    end

    :ok
  end

  @spec collect_models([atom()], map()) :: {[map()], [{atom(), String.t()}]}
  defp collect_models(providers, health_results) do
    Enum.reduce(providers, {[], []}, fn provider_id, {models_acc, skipped_acc} ->
      status_map = Map.get(health_results, provider_id, %{status: :unknown})
      status = Map.get(status_map, :status, :unknown)

      if status == :healthy do
        case fetch_models(provider_id) do
          {:ok, provider_models} ->
            tagged =
              Enum.map(provider_models, fn model ->
                %{
                  provider: provider_id,
                  model_id: Map.get(model, :id, "unknown"),
                  name: Map.get(model, :name, Map.get(model, :id, "unknown"))
                }
              end)

            {models_acc ++ tagged, skipped_acc}

          {:error, reason} ->
            {models_acc, skipped_acc ++ [{provider_id, inspect(reason)}]}
        end
      else
        reason =
          case Map.get(status_map, :error) do
            nil -> to_string(status)
            err -> inspect(err)
          end

        {models_acc, skipped_acc ++ [{provider_id, reason}]}
      end
    end)
  end

  @spec fetch_models(atom()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_models(provider_id) do
    case Health.provider_module(provider_id) do
      {:ok, module} ->
        cond do
          function_exported?(module, :list_models, 0) ->
            try do
              module.list_models()
            rescue
              e -> {:error, Exception.message(e)}
            end

          function_exported?(module, :list_models, 1) ->
            try do
              module.list_models([])
            rescue
              e -> {:error, Exception.message(e)}
            end

          true ->
            {:error, :list_models_not_implemented}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec print_table(module(), [map()]) :: :ok
  defp print_table(shell, models) do
    separator = String.duplicate("-", 80)
    header = format_row("PROVIDER", "MODEL ID", "NAME")

    shell.info(separator)
    shell.info(header)
    shell.info(separator)

    models
    |> Enum.sort_by(fn m -> {Atom.to_string(m.provider), m.model_id} end)
    |> Enum.each(fn model ->
      provider = model.provider |> Atom.to_string() |> String.upcase()
      row = format_row(provider, model.model_id, model.name)
      shell.info(row)
    end)

    shell.info(separator)
    :ok
  end

  @spec format_row(String.t(), String.t(), String.t()) :: String.t()
  defp format_row(provider, model_id, name) do
    provider_col = String.pad_trailing(to_string(provider), 15)
    model_col = String.pad_trailing(to_string(model_id), 35)
    name_col = to_string(name)
    "  #{provider_col} #{model_col} #{name_col}"
  end

  @spec count_providers([map()]) :: non_neg_integer()
  defp count_providers(models) do
    models
    |> Enum.map(& &1.provider)
    |> Enum.uniq()
    |> length()
  end
end
