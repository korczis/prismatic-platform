defmodule PrismaticCore.ArcherSupreme.CliBridge do
  @moduledoc """
  CLI bridge for Archer Supreme shell integration.
  Provides functions to log actions and generate reports via CLI.
  """

  import PrismaticCore.SafeAtoms
  alias PrismaticCore.ArcherSupreme.ReportLogger

  # Whitelist of valid report types (prevents atom table exhaustion)
  @valid_report_types ~w(strategic operational health_compliance)a

  @doc """
  Handles CLI arguments for logging/reporting.
  Usage:
    elixir -e 'PrismaticCore.ArcherSupreme.CliBridge.main(["log", "strategic", ...])'
  """
  @spec main(term()) :: term()
  @doc """
  Executes main.

    iex> PrismaticCore.ArcherSupreme.CliBridge.main(arg_1)
    result

    iex> PrismaticCore.ArcherSupreme.CliBridge.main(arg_2)
    result

    iex> PrismaticCore.ArcherSupreme.CliBridge.main(arg_3)
    result
  """
  def main(args) do
    case args do
      ["log", type | rest] ->
        type_atom = parse_type(type)
        params = parse_params(rest)
        case ReportLogger.log_action(type_atom, params) do
          :ok -> IO.puts("Report logged and updated successfully.")
          {:error, reason} -> IO.puts("Error: #{inspect(reason)}")
        end

      ["report-path", type] ->
        type_atom = parse_type(type)
        IO.puts(ReportLogger.report_path(type_atom))

      _ ->
        IO.puts("Usage:")
        IO.puts("  log <strategic|operational|health_compliance> key1=val1 key2=val2 ...")
        IO.puts("  report-path <strategic|operational|health_compliance>")
    end
  end

  defp parse_type(type_str) when is_binary(type_str) do
    # Safe CLI parameter atom conversion with whitelist validation
    safe_cli_command_atom(type_str, @valid_report_types, :strategic)
  end

  defp parse_params(params) do
    Enum.reduce(params, %{}, fn pair, acc ->
      case String.split(pair, "=", parts: 2) do
        [k, v] ->
          Map.put(acc, k, parse_value(v))
        _ ->
          acc
      end
    end)
  end

  defp parse_value(val) do
    cond do
      String.starts_with?(val, "[") and String.ends_with?(val, "]") ->
        val
        |> String.trim_leading("[")
        |> String.trim_trailing("]")
        |> String.split(",")
        |> Enum.map(&String.trim/1)
      true ->
        val
    end
  end
end
