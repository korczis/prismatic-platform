defmodule Prismatic.Patterns do
  @moduledoc """
  Pattern management module providing access to platform pattern library.

  Patterns are reusable code structures, architectural designs, and
  implementation templates extracted from the GARDEN legacy codebase
  and developed within the platform.

  Sources:
  - AIAD pattern definitions from `.aiad/patterns/` directory
  - CASCADE quality evolution patterns
  - GARDEN extracted patterns
  """

  require Logger

  @aiad_patterns_path ".aiad/patterns"

  @doc """
  Lists all patterns from all sources.

  Returns a combined list of patterns from:
  1. AIAD pattern definitions
  2. CASCADE methodology patterns
  3. GARDEN extracted patterns

  ## Examples

      iex> patterns = Prismatic.Patterns.list_all()
      iex> is_list(patterns)
      true

  """
  @spec list_all() :: list()
  def list_all do
    aiad_patterns = list_aiad_patterns()
    cascade_patterns = list_cascade_patterns()

    # Merge and deduplicate
    (aiad_patterns ++ cascade_patterns)
    |> Enum.uniq_by(fn pattern -> Map.get(pattern, :id) || Map.get(pattern, :name) end)
  end

  @doc """
  Lists patterns from AIAD definitions.
  """
  @spec list_aiad_patterns() :: list()
  def list_aiad_patterns do
    case File.ls(@aiad_patterns_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".md"))
        |> Enum.map(fn file ->
          pattern_id = file |> String.replace(~r/\.(pattern|library)\.md$/, "")

          %{
            id: pattern_id,
            name: pattern_id |> String.replace("-", " ") |> String.capitalize(),
            source: :aiad,
            path: Path.join(@aiad_patterns_path, file),
            type: :aiad_pattern
          }
        end)

      {:error, _reason} ->
        []
    end
  end

  @doc """
  Lists CASCADE methodology patterns.

  These are the proven quality evolution patterns:
  - Type Mismatch Pattern
  - Dead Code Pattern
  - Empty Check Pattern
  - Timer Replacement Pattern
  - Nuclear Cache Pattern
  """
  @spec list_cascade_patterns() :: list()
  def list_cascade_patterns do
    [
      %{
        id: "type-mismatch",
        name: "Type Mismatch Pattern",
        source: :cascade,
        type: :quality_evolution,
        description: "Pattern for resolving type mismatch violations in Dialyzer"
      },
      %{
        id: "dead-code",
        name: "Dead Code Pattern",
        source: :cascade,
        type: :quality_evolution,
        description: "Pattern for identifying and eliminating dead code"
      },
      %{
        id: "empty-check",
        name: "Empty Check Pattern",
        source: :cascade,
        type: :quality_evolution,
        description: "Pattern for replacing length() > 0 with proper empty checks"
      },
      %{
        id: "timer-replacement",
        name: "Timer Replacement Pattern",
        source: :cascade,
        type: :quality_evolution,
        description: "Pattern for replacing Process.sleep with deterministic timing"
      },
      %{
        id: "nuclear-cache",
        name: "Nuclear Cache Pattern",
        source: :cascade,
        type: :quality_evolution,
        description: "Pattern for resolving phantom Dialyzer violations via cache invalidation"
      }
    ]
  end

  @doc """
  Returns count of all patterns.
  """
  @spec count() :: non_neg_integer()
  def count do
    length(list_all())
  end

  @doc """
  Gets a pattern by ID.
  """
  @spec get(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(pattern_id) do
    case Enum.find(list_all(), fn p -> p.id == pattern_id end) do
      nil -> {:error, :not_found}
      pattern -> {:ok, pattern}
    end
  end
end
