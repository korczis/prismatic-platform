defmodule PrismaticDd.DDLevel.Runner do
  @moduledoc """
  Spouští DD investigaci na dané úrovni: vybere source modules podle
  `source_tiers` úrovně, deleguje na `PrismaticDd.Investigation.run_for_case/3`,
  a filtruje výsledky přes `PrismaticDd.DDLevel.Gate.filter_investigation/2`.

  Zjednodušuje iterativní prohlubování — stejný case lze znovu spustit na
  vyšší úrovni (L5 → L6 → L7) a dostat jen delta claims, které nově prošly.

  ## Tier → modul mapping

  - `:czech_registry` — ARES, OrRegistry, Rzp, Cnb, Dph
  - `:czech_legal` — Isir, Justice CourtCases, Executors
  - `:czech_state` — HlidacStatu, RegistrSmluv, VerejneZakazky, InfoDeska, Cedr
  - `:global_osint` — (zatím prázdné — platform adaptéry nemají registered `:global` tag)
  - `:sanctions` — (zatím prázdné — adaptéry čekají na platform-wide fix)
  - `:eu_crossborder` — (zatím prázdné)

  Pokud tier nemá známý source module, Runner ho vynechá s varováním.
  """

  alias PrismaticDd.DDLevel.Gate
  alias PrismaticDd.{DDLevel, Investigation}

  @type run_result :: %{
          level: DDLevel.level(),
          case_id: String.t(),
          sources_used: [module()],
          investigation: map(),
          gate: map(),
          started_at: DateTime.t(),
          finished_at: DateTime.t(),
          duration_ms: non_neg_integer()
        }

  # Source modules organized by tier. These are modules that exist in
  # Investigation.@company_sources / @person_sources. Missing adapters
  # (where the module exists but doesn't implement Source behaviour)
  # will cause the underlying Investigation.run_for_case to fail — caller
  # can work around by using `sources:` override.
  @tier_sources %{
    czech_registry: [
      PrismaticOsintSources.Adapters.Czech.Ares,
      PrismaticOsintSources.Adapters.Czech.OrRegistry,
      PrismaticOsintSources.Adapters.Czech.Rzp,
      PrismaticOsintSources.Adapters.Czech.Cnb,
      PrismaticOsintSources.Adapters.Czech.Dph
    ],
    czech_legal: [
      PrismaticOsintSources.Adapters.Czech.Isir,
      PrismaticOsintSources.Adapters.Czech.CourtCases,
      PrismaticOsintSources.Adapters.Czech.Executors
    ],
    czech_state: [
      PrismaticOsintSources.Adapters.Czech.HlidacStatu,
      PrismaticOsintSources.Adapters.Czech.RegistrSmluv,
      PrismaticOsintSources.Adapters.Czech.VerejneZakazky,
      PrismaticOsintSources.Adapters.Czech.InfoDeska,
      PrismaticOsintSources.Adapters.Czech.Cedr
    ],
    global_osint: [],
    sanctions: [],
    eu_crossborder: []
  }

  @doc """
  Spustí investigaci pro case_id na dané DD úrovni.

  ## Options

    - `:sources` — override seznam source modulů. Pokud je dán, ignoruje
      se tier-based selection. Užitečné pro debugging nebo když víme,
      že některé adaptéry jsou rozbité.
    - `:strategy` — předáno do Investigation.run_for_case/3, default `:standard`

  ## Examples

      iex> PrismaticDd.DDLevel.Runner.sources_for_level(5) |> length() > 0
      true

      iex> PrismaticDd.DDLevel.Runner.sources_for_level(99)
      []
  """
  @spec run(String.t(), DDLevel.level(), keyword()) ::
          {:ok, run_result()} | {:error, term()}
  def run(case_id, level, opts \\ []) do
    if not DDLevel.valid?(level) do
      raise ArgumentError, "invalid DD level: #{inspect(level)}"
    end

    sources =
      case Keyword.get(opts, :sources) do
        nil -> sources_for_level(level)
        provided when is_list(provided) -> provided
      end

    strategy = Keyword.get(opts, :strategy, :standard)
    started_at = DateTime.utc_now()

    try do
      with {:ok, results} <- Investigation.run_for_case(case_id, sources, strategy: strategy) do
        gate = Gate.filter_investigation(level, results)
        finished_at = DateTime.utc_now()

        {:ok,
         %{
           level: level,
           case_id: case_id,
           sources_used: sources,
           investigation: results,
           gate: gate,
           started_at: started_at,
           finished_at: finished_at,
           duration_ms: DateTime.diff(finished_at, started_at, :millisecond)
         }}
      end
    rescue
      e in [ArgumentError] -> {:error, {:case_lookup_failed, Exception.message(e)}}
    end
  end

  @doc """
  Vrátí source moduly odpovídající tiers dané DD úrovně, zbavené
  duplikátů. Nevalidní úroveň vrátí prázdný seznam.

  ## Examples

      iex> modules = PrismaticDd.DDLevel.Runner.sources_for_level(0)
      iex> Enum.all?(modules, &is_atom/1)
      true

      iex> PrismaticDd.DDLevel.Runner.sources_for_level(-1)
      []
  """
  @spec sources_for_level(DDLevel.level()) :: [module()]
  def sources_for_level(level) do
    case DDLevel.criteria(level) do
      nil ->
        []

      %{source_tiers: tiers} ->
        tiers
        |> Enum.flat_map(fn tier -> Map.get(@tier_sources, tier, []) end)
        |> Enum.uniq()
    end
  end

  @doc """
  Iterativní prohlubování: spustí `levels` sekvenčně, vrátí seznam run
  results. Užitečné pro analýzu typu "kolik claims přibylo na L6 oproti L5".

  ## Examples

      iex> PrismaticDd.DDLevel.Runner.iterate_levels("nonexistent-case", [], [])
      {:ok, []}
  """
  @spec iterate_levels(String.t(), [DDLevel.level()], keyword()) ::
          {:ok, [run_result()]} | {:error, term()}
  def iterate_levels(case_id, levels, opts \\ []) when is_list(levels) do
    Enum.reduce_while(levels, {:ok, []}, fn level, {:ok, acc} ->
      case run(case_id, level, opts) do
        {:ok, result} -> {:cont, {:ok, [result | acc]}}
        {:error, _} = err -> {:halt, err}
      end
    end)
    |> case do
      {:ok, results} -> {:ok, Enum.reverse(results)}
      err -> err
    end
  end

  @doc """
  Spočítá delta mezi dvěma run results — claims které projdou na vyšší
  úrovni ale neprojdou na nižší. Užitečné pro hlášení "co přibylo".

  ## Examples

      iex> PrismaticDd.DDLevel.Runner.delta_between(%{gate: %{per_entity: %{}}}, %{gate: %{per_entity: %{}}})
      %{new_passing: [], lost_passing: [], new_contradictions: [], lost_contradictions: []}
  """
  @spec delta_between(run_result() | map(), run_result() | map()) :: map()
  def delta_between(lower, higher) do
    low_passing = extract_claim_keys(lower, :passing)
    high_passing = extract_claim_keys(higher, :passing)
    low_contra = extract_claim_keys(lower, :contradictions)
    high_contra = extract_claim_keys(higher, :contradictions)

    %{
      new_passing: MapSet.difference(high_passing, low_passing) |> MapSet.to_list(),
      lost_passing: MapSet.difference(low_passing, high_passing) |> MapSet.to_list(),
      new_contradictions: MapSet.difference(high_contra, low_contra) |> MapSet.to_list(),
      lost_contradictions: MapSet.difference(low_contra, high_contra) |> MapSet.to_list()
    }
  end

  @spec extract_claim_keys(map(), :passing | :failing | :contradictions) :: MapSet.t()
  defp extract_claim_keys(%{gate: %{per_entity: per_entity}}, bucket) when is_map(per_entity) do
    per_entity
    |> Map.values()
    |> Enum.flat_map(fn gate_result -> Map.get(gate_result, bucket, []) end)
    |> MapSet.new(& &1.key)
  end

  defp extract_claim_keys(_, _), do: MapSet.new()
end
