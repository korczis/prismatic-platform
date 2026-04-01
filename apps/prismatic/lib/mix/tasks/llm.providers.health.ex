defmodule Mix.Tasks.Llm.Providers.Health do
  @moduledoc """
  Check health of all configured LLM providers.

  Probes each provider's health endpoint and displays a summary table
  with status, latency, and version information. Color-codes results
  for quick visual scanning.

  ## Usage

      mix llm.health

  ## Output

  Displays a table with columns: provider, status, latency_ms, version.
  Green for healthy, yellow for degraded, red for unhealthy.
  Ends with a summary line showing healthy/total count.
  """

  @shortdoc "Check LLM provider health"

  use Mix.Task

  alias Prismatic.LLM.Health

  @impl Mix.Task
  @spec run(term()) :: :ok
  def run(_args) do
    Mix.Task.run("app.start")

    shell = Mix.shell()
    shell.info("\nChecking LLM provider health...\n")

    results = Health.check_all()

    if results == %{} do
      shell.error("No providers configured or reachable.")
      System.at_exit(fn _ -> :ok end)
      :ok
    else
      print_table(shell, results)
      print_summary(shell, results)
    end
  end

  @spec print_table(module(), map()) :: :ok
  defp print_table(shell, results) do
    header = format_row("PROVIDER", "STATUS", "LATENCY", "VERSION")
    separator = String.duplicate("-", 70)

    shell.info(separator)
    shell.info(header)
    shell.info(separator)

    results
    |> Enum.sort_by(fn {id, _} -> Atom.to_string(id) end)
    |> Enum.each(fn {provider_id, status_map} ->
      provider = provider_id |> Atom.to_string() |> String.upcase()
      status = Map.get(status_map, :status, :unknown)
      latency = Map.get(status_map, :latency_ms, "-")
      version = Map.get(status_map, :version, "-")
      error = Map.get(status_map, :error)

      latency_str =
        case latency do
          ms when is_number(ms) -> "#{ms}ms"
          _ -> "-"
        end

      version_str = if is_binary(version), do: version, else: to_string(version)

      row = format_row(provider, format_status(status, error), latency_str, version_str)
      shell.info(colorize(status, row))
    end)

    shell.info(separator)
    :ok
  end

  @spec print_summary(module(), map()) :: :ok
  defp print_summary(shell, results) do
    total = map_size(results)

    healthy =
      Enum.count(results, fn {_id, status_map} ->
        Map.get(status_map, :status) == :healthy
      end)

    msg = "\n#{healthy}/#{total} providers healthy"

    if healthy == total do
      shell.info(IO.ANSI.green() <> msg <> IO.ANSI.reset())
    else
      shell.info(IO.ANSI.yellow() <> msg <> IO.ANSI.reset())
    end

    :ok
  end

  @spec format_row(String.t(), String.t(), String.t(), String.t()) :: String.t()
  defp format_row(provider, status, latency, version) do
    provider_col = String.pad_trailing(to_string(provider), 15)
    status_col = String.pad_trailing(to_string(status), 15)
    latency_col = String.pad_trailing(to_string(latency), 12)
    version_col = to_string(version)
    "  #{provider_col} #{status_col} #{latency_col} #{version_col}"
  end

  @spec format_status(atom(), term()) :: String.t()
  defp format_status(:healthy, _error), do: "healthy"
  defp format_status(:degraded, _error), do: "degraded"
  defp format_status(:unhealthy, nil), do: "unhealthy"

  defp format_status(:unhealthy, error) do
    reason =
      case error do
        msg when is_binary(msg) -> msg
        atom when is_atom(atom) -> Atom.to_string(atom)
        tuple when is_tuple(tuple) -> inspect(tuple)
        other -> inspect(other)
      end

    "unhealthy (#{String.slice(reason, 0, 30)})"
  end

  defp format_status(status, _error), do: to_string(status)

  @spec colorize(atom(), String.t()) :: String.t()
  defp colorize(:healthy, text), do: IO.ANSI.green() <> text <> IO.ANSI.reset()
  defp colorize(:degraded, text), do: IO.ANSI.yellow() <> text <> IO.ANSI.reset()
  defp colorize(:unhealthy, text), do: IO.ANSI.red() <> text <> IO.ANSI.reset()
  defp colorize(_, text), do: IO.ANSI.red() <> text <> IO.ANSI.reset()
end
