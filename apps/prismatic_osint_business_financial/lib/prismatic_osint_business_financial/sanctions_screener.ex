defmodule PrismaticOsintBusinessFinancial.SanctionsScreener do
  @moduledoc """
  Unified sanctions screening against OFAC, UN, and EU lists.

  Provides comprehensive sanctions checks for AML/KYC compliance.
  """

  alias PrismaticOsintSources.Adapters.Sanctions.{EUSanctions, OfacSdn}
  alias PrismaticOsintSources.Adapters.Sanctions.UNSanctions

  require Logger

  @doc """
  Screen entity against all sanctions lists.

  Returns aggregated results with highest confidence match.
  """
  @spec screen_entity(map()) :: {:ok, map()} | {:error, term()}
  def screen_entity(entity) do
    name = Map.get(entity, :name)
    country = Map.get(entity, :country)
    entity_type = determine_entity_type(entity)

    Logger.info("Screening: #{name}, country: #{inspect(country)}, type: #{entity_type}")

    results = %{
      ofac: screen_ofac(name, entity_type, entity),
      eu: screen_eu(name, entity),
      un: screen_un(name, entity)
    }

    aggregate_screening_results(results, entity)
  end

  @doc """
  Screen individual against sanctions lists.
  """
  @spec screen_individual(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def screen_individual(name, opts \\ []) do
    entity = %{
      name: name,
      nationality: Keyword.get(opts, :nationality),
      dob: Keyword.get(opts, :dob),
      passport: Keyword.get(opts, :passport)
    }

    screen_entity(entity)
  end

  @doc """
  Screen company against sanctions lists.
  """
  @spec screen_company(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def screen_company(name, opts \\ []) do
    entity = %{
      name: name,
      country: Keyword.get(opts, :country),
      address: Keyword.get(opts, :address),
      registration_id: Keyword.get(opts, :registration_id)
    }

    screen_entity(entity)
  end

  # ===== PRIVATE FUNCTIONS =====

  defp determine_entity_type(entity) do
    cond do
      Map.has_key?(entity, :dob) || Map.has_key?(entity, :passport) -> :individual
      Map.has_key?(entity, :registration_id) || Map.has_key?(entity, :lei) -> :entity
      true -> :entity
    end
  end

  defp screen_ofac(name, :individual, entity) do
    case OfacSdn.screen_individual(name,
           nationality: Map.get(entity, :nationality),
           dob: Map.get(entity, :dob),
           passport: Map.get(entity, :passport)
         ) do
      {:ok, result} -> result
      {:error, _} -> %{match: false, confidence: :none, matches: []}
    end
  end

  defp screen_ofac(name, :entity, entity) do
    case OfacSdn.screen_entity(name,
           country: Map.get(entity, :country),
           address: Map.get(entity, :address),
           registration_id: Map.get(entity, :registration_id)
         ) do
      {:ok, result} -> result
      {:error, _} -> %{match: false, confidence: :none, matches: []}
    end
  end

  defp screen_eu(name, _entity) do
    case EUSanctions.search(name, limit: 10) do
      {:ok, results} when results != [] ->
        %{
          match: true,
          confidence: :high,
          matches: results,
          source: "EU Consolidated Sanctions"
        }

      {:ok, []} ->
        %{match: false, confidence: :none, matches: []}

      {:error, _} ->
        %{match: false, confidence: :none, matches: []}
    end
  end

  defp screen_un(name, _entity) do
    case UNSanctions.search(name, limit: 10) do
      {:ok, results} when results != [] ->
        %{
          match: true,
          confidence: :high,
          matches: results,
          source: "UN Consolidated Sanctions"
        }

      {:ok, []} ->
        %{match: false, confidence: :none, matches: []}

      {:error, _} ->
        %{match: false, confidence: :none, matches: []}
    end
  end

  defp aggregate_screening_results(results, entity) do
    all_matches =
      results
      |> Enum.flat_map(fn {source, result} ->
        if Map.get(result, :match) do
          Enum.map(Map.get(result, :matches, []), fn match ->
            Map.put(match, :sanctions_source, source)
          end)
        else
          []
        end
      end)

    has_match = all_matches != []

    confidence =
      if has_match do
        results
        |> Enum.map(fn {_source, result} -> confidence_to_value(Map.get(result, :confidence)) end)
        |> Enum.max()
        |> value_to_confidence()
      else
        :none
      end

    {:ok,
     %{
       entity: entity,
       match: has_match,
       confidence: confidence,
       matches: all_matches,
       screened_lists: [:ofac, :eu, :un],
       screened_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp confidence_to_value(:high), do: 0.9
  defp confidence_to_value(:medium), do: 0.7
  defp confidence_to_value(:low), do: 0.5
  defp confidence_to_value(:none), do: 0.0
  defp confidence_to_value(_), do: 0.0

  defp value_to_confidence(value) when value >= 0.85, do: :high
  defp value_to_confidence(value) when value >= 0.65, do: :medium
  defp value_to_confidence(value) when value >= 0.45, do: :low
  defp value_to_confidence(_), do: :none
end
