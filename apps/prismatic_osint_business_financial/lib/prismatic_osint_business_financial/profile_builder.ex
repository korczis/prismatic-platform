defmodule PrismaticOsintBusinessFinancial.ProfileBuilder do
  @moduledoc """
  Build comprehensive company profiles from multiple business intelligence sources.

  Aggregates data from registries, sanctions lists, and financial sources.
  """

  require Logger

  @doc """
  Build comprehensive company profile.
  """
  @spec build_company_profile(map()) :: {:ok, map()} | {:error, term()}
  def build_company_profile(data) do
    company = extract_company_data(data)
    officers = extract_list(data, :officers)
    psc = extract_list(data, :psc)
    filings = extract_list(data, :filings)

    profile = %{
      company_number: extract_company_number(company),
      company_name: extract_company_name(company),
      jurisdiction: extract_jurisdiction(company),
      status: extract_status(company),
      basic_info: company,
      officers: officers,
      persons_with_significant_control: psc,
      filings: filings,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, profile}
  end

  # ===== PRIVATE FUNCTIONS =====

  defp extract_company_data(data) do
    case Map.get(data, :company) do
      company when is_map(company) -> company
      _ -> %{}
    end
  end

  defp extract_list(data, key) do
    case Map.get(data, key) do
      list when is_list(list) -> list
      single when not is_nil(single) -> [single]
      nil -> []
    end
  end

  defp extract_company_number(company) when is_map(company) do
    Map.get(company, :company_number)
  end

  defp extract_company_number(_), do: nil

  defp extract_company_name(company) when is_map(company) do
    Map.get(company, :company_name)
  end

  defp extract_company_name(_), do: nil

  defp extract_jurisdiction(company) when is_map(company) do
    Map.get(company, :jurisdiction, "england-wales")
  end

  defp extract_jurisdiction(_), do: nil

  defp extract_status(company) when is_map(company) do
    Map.get(company, :company_status, "unknown")
  end

  defp extract_status(_), do: "unknown"
end
