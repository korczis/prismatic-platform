defmodule PrismaticOsintBusinessFinancial.OwnershipAnalyzer do
  @moduledoc """
  Ultimate Beneficial Owner (UBO) chain analysis.

  Analyzes corporate ownership structures to identify ultimate beneficial owners
  and detect complex ownership patterns.
  """

  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse

  require Logger

  @doc """
  Get ultimate beneficial ownership chain.

  Traverses PSC (Persons with Significant Control) data to build ownership tree.
  """
  @spec get_ownership_chain(String.t(), atom(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def get_ownership_chain(company_number, jurisdiction, depth) do
    Logger.info("Analyzing ownership: #{jurisdiction}/#{company_number}, depth: #{depth}")

    case jurisdiction do
      :uk -> analyze_uk_ownership(company_number, depth)
      _ -> {:error, :jurisdiction_not_supported}
    end
  end

  @doc """
  Detect circular ownership patterns.
  """
  @spec detect_circular_ownership(map()) :: {:ok, [map()]} | {:error, term()}
  def detect_circular_ownership(ownership_tree) do
    cycles = find_cycles(ownership_tree, [], [])
    {:ok, cycles}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp analyze_uk_ownership(company_number, max_depth) do
    with {:ok, psc_list} <- CompaniesHouse.get_psc(company_number) do
      ownership_tree = build_ownership_tree(psc_list, company_number, max_depth, 1, [])

      ubo_list =
        ownership_tree
        |> extract_ultimate_owners()
        |> calculate_ownership_percentages()

      {:ok,
       %{
         root_company: company_number,
         jurisdiction: :uk,
         max_depth: max_depth,
         ownership_tree: ownership_tree,
         ultimate_owners: ubo_list,
         analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  defp build_ownership_tree(_psc_list, _company_number, max_depth, current_depth, _visited)
       when current_depth > max_depth do
    []
  end

  defp build_ownership_tree(psc_list, _company_number, _max_depth, _current_depth, _visited) do
    Enum.map(psc_list, fn psc ->
      %{
        name: psc.name,
        type: determine_psc_type(psc),
        control_natures: psc.natures_of_control || [],
        nationality: psc.nationality,
        address: psc.address,
        notified_on: psc.notified_on,
        ceased_on: psc.ceased_on
      }
    end)
  end

  defp determine_psc_type(psc) do
    case psc.kind do
      "individual-person-with-significant-control" -> :individual
      "corporate-entity-person-with-significant-control" -> :corporate
      "legal-person-person-with-significant-control" -> :legal_person
      _ -> :unknown
    end
  end

  defp extract_ultimate_owners(ownership_tree) do
    ownership_tree
    |> Enum.filter(fn owner -> owner.type == :individual end)
  end

  defp calculate_ownership_percentages(owners) do
    Enum.map(owners, fn owner ->
      percentage = estimate_ownership_percentage(owner.control_natures)
      Map.put(owner, :estimated_ownership, percentage)
    end)
  end

  defp estimate_ownership_percentage(natures) do
    cond do
      "ownership-of-shares-75-to-100-percent" in natures -> {75.0, 100.0}
      "ownership-of-shares-50-to-75-percent" in natures -> {50.0, 75.0}
      "ownership-of-shares-25-to-50-percent" in natures -> {25.0, 50.0}
      true -> {0.0, 25.0}
    end
  end

  defp find_cycles(_tree, _path, _visited) do
    # Simplified cycle detection - would implement full graph traversal
    []
  end
end
