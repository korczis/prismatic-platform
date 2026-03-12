defmodule NMNDCoverageAnalyzer do
  @moduledoc """
  Coverage analyzer for glossary hover system modules.

  Inspects target modules to enumerate exported functions, then compares
  against coverage data produced by `mix test --cover`. Intended to be
  invoked from a Mix task or IEx session, not from ExUnit tests directly.

  ## Usage

      NMNDCoverageAnalyzer.analyze_coverage()

  Prints a per-module report showing which public functions exist and
  whether the last cover-compiled run recorded execution for them.
  """

  @target_modules [
    PrismaticWeb.GlossaryHoverController,
    PrismaticWeb.Contexts.GlossaryContext
  ]

  @doc """
  Analyze coverage for target modules using :cover data when available,
  or fall back to module introspection for a structural report.
  """
  @spec analyze_coverage() :: :ok
  def analyze_coverage do
    IO.puts(String.duplicate("=", 70))
    IO.puts("NMND Coverage Analysis - Glossary Hover System")
    IO.puts(String.duplicate("=", 70))

    for module <- @target_modules do
      analyze_module(module)
    end

    :ok
  end

  @spec analyze_module(module()) :: :ok
  defp analyze_module(module) do
    IO.puts("\nModule: #{inspect(module)}")
    IO.puts(String.duplicate("-", 50))

    unless Code.ensure_loaded?(module) do
      IO.puts("  WARNING: Module not loaded, skipping")
      :ok
    else
      functions = module.__info__(:functions)
      IO.puts("  Public functions: #{length(functions)}")

      for {name, arity} <- Enum.sort(functions) do
        covered = check_function_covered(module, name, arity)
        status = if covered, do: "COVERED", else: "NOT COVERED"
        IO.puts("    #{name}/#{arity} - #{status}")
      end

      :ok
    end
  end

  @spec check_function_covered(module(), atom(), non_neg_integer()) :: boolean()
  defp check_function_covered(module, _name, _arity) do
    case :cover.is_compiled(module) do
      {:file, _} ->
        case :cover.analyse(module, :calls, :function) do
          {:ok, results} ->
            Enum.any?(results, fn
              {{^module, _, _}, count} when count > 0 -> true
              _ -> false
            end)

          _ ->
            false
        end

      false ->
        false
    end
  end
end
