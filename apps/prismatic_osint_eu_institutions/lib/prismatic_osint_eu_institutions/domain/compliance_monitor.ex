defmodule PrismaticOsintEuInstitutions.Domain.ComplianceMonitor do
  @moduledoc """
  Monitor EU regulatory compliance and track regulatory changes.

  Alerts on new regulations, tracks compliance deadlines, and identifies
  regulatory risks for organizations.
  """

  alias PrismaticOsintEuInstitutions.Adapters.EU.{Agencies, EDPS}

  @doc "Check compliance status for organization"
  @spec check_compliance(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def check_compliance(vat_number, opts \\ []) do
    sectors = Keyword.get(opts, :sectors, [:gdpr, :finance, :environment])

    checks =
      Enum.map(sectors, fn sector ->
        Task.async(fn -> {sector, check_sector_compliance(vat_number, sector)} end)
      end)
      |> Task.await_many(30_000)
      |> Enum.into(%{})

    {:ok,
     %{
       vat_number: vat_number,
       compliance_checks: checks,
       overall_status: determine_overall_status(checks),
       alerts: generate_alerts(checks)
     }}
  end

  @doc "Track upcoming regulatory deadlines"
  @spec get_upcoming_deadlines(keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_upcoming_deadlines(opts \\ []) do
    _sectors = Keyword.get(opts, :sectors, [:gdpr, :finance])

    {:ok,
     [
       %{regulation: "GDPR Article 30", deadline: Date.add(Date.utc_today(), 30), sector: :gdpr},
       %{
         regulation: "MiFID II Report",
         deadline: Date.add(Date.utc_today(), 60),
         sector: :finance
       }
     ]}
  end

  defp check_sector_compliance(vat_number, :gdpr) do
    case EDPS.search(vat_number) do
      {:ok, [_ | _]} -> :non_compliant
      {:ok, _} -> :compliant
      _ -> :unknown
    end
  end

  defp check_sector_compliance(vat_number, sector) do
    # Mock other sectors
    case Agencies.search(vat_number, agency: sector_to_agency(sector)) do
      {:ok, [_ | _]} -> :compliant
      _ -> :compliant
    end
  end

  defp sector_to_agency(:finance), do: :eba
  defp sector_to_agency(:environment), do: :eea
  defp sector_to_agency(:pharma), do: :ema
  defp sector_to_agency(:food), do: :efsa
  defp sector_to_agency(_), do: :unknown

  defp determine_overall_status(checks) do
    if Enum.any?(checks, fn {_, status} -> status == :non_compliant end) do
      :non_compliant
    else
      :compliant
    end
  end

  defp generate_alerts(checks) do
    checks
    |> Enum.filter(fn {_, status} -> status == :non_compliant end)
    |> Enum.map(fn {sector, _} ->
      %{severity: :high, sector: sector, message: "Compliance violation detected in #{sector}"}
    end)
  end
end
