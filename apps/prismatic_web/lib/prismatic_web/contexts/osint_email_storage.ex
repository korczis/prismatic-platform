defmodule PrismaticWeb.Contexts.OsintEmailStorage do
  @moduledoc """
  Persistent storage management for OSINT email investigations.
  Handles data persistence, export, and historical analysis tracking.
  """

  alias PrismaticWeb.Contexts.Investigations

  require Logger

  @doc """
  Saves a completed email investigation with full metadata.
  """
  @spec save_investigation(term(), term(), term()) :: term()
  def save_investigation(analysis_id, results, metadata \\ %{}) do
    # Use the new Investigations context for persistence
    Investigations.save_investigation(analysis_id, results, metadata)
  end

  @doc """
  Retrieves a saved investigation by ID.
  """
  @spec get_investigation(term()) :: {:ok, term()} | {:error, term()}
  def get_investigation(analysis_id) do
    case Investigations.get_investigation_by_analysis_id(analysis_id) do
      nil -> {:error, "Investigation not found"}
      investigation -> {:ok, format_investigation_for_email_compatibility(investigation)}
    end
  end

  @doc """
  Lists all saved investigations with optional filtering.
  """
  @spec list_investigations(term()) :: list()
  def list_investigations(filters \\ %{}) do
    # Convert filters to the new format
    opts = [
      status: Map.get(filters, :status),
      type: "email",
      limit: Map.get(filters, :limit, 50),
      offset: Map.get(filters, :offset, 0),
      sort_by: Map.get(filters, :sort_by, :inserted_at)
    ]

    case Investigations.list_investigations(opts) do
      investigations when is_list(investigations) ->
        formatted = Enum.map(investigations, &format_investigation_for_email_compatibility/1)
        filtered = apply_legacy_filters(formatted, filters)
        {:ok, filtered}

      [] ->
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Exports investigation data in various formats.
  """
  @spec export_investigation(term(), term()) :: term()
  def export_investigation(analysis_id, format \\ :json) do
    case get_investigation(analysis_id) do
      {:ok, investigation} ->
        case format do
          :json -> export_as_json(investigation)
          :csv -> export_as_csv(investigation)
          :pdf -> export_as_pdf(investigation)
          _ -> {:error, "Unsupported format"}
        end

      error ->
        error
    end
  end

  @doc """
  Searches investigations by target email or domain.
  """
  @spec search_investigations(term()) :: term()
  def search_investigations(query) do
    case Investigations.search_investigations(query, type: "email") do
      investigations when is_list(investigations) ->
        formatted = Enum.map(investigations, &format_investigation_for_email_compatibility/1)
        {:ok, formatted}

      [] ->
        {:ok, []}

      error ->
        error
    end
  end

  @doc """
  Deletes an investigation and its history.
  """
  @spec delete_investigation(term()) :: :ok | {:error, term()}
  def delete_investigation(analysis_id) do
    case Investigations.get_investigation_by_analysis_id(analysis_id) do
      nil ->
        {:error, "Investigation not found"}

      investigation ->
        case Investigations.soft_delete_investigation(investigation, "email_storage") do
          {:ok, _deleted} -> {:ok, "Investigation deleted"}
          error -> error
        end
    end
  end

  @doc """
  Gets investigation statistics and analytics.
  """
  @spec get_investigation_stats() :: {:ok, term()} | {:error, term()}
  def get_investigation_stats do
    case Investigations.list_investigations(type: "email", limit: 1000) do
      investigations when is_list(investigations) ->
        formatted = Enum.map(investigations, &format_investigation_for_email_compatibility/1)

        stats = %{
          total_investigations: length(formatted),
          completed_today: count_investigations_today(formatted),
          avg_reputation_score: calculate_avg_reputation_score(formatted),
          top_domains: get_top_domains(formatted),
          risk_distribution: get_risk_distribution(formatted)
        }

        {:ok, stats}

      [] ->
        {:ok,
         %{
           total_investigations: 0,
           completed_today: 0,
           avg_reputation_score: 0,
           top_domains: [],
           risk_distribution: %{}
         }}

      error ->
        error
    end
  end

  # Private functions

  defp format_investigation_for_email_compatibility(investigation) do
    %{
      id: investigation.analysis_id || investigation.investigation_id,
      type: investigation.type,
      target: investigation.target,
      results: investigation.results || %{},
      metadata: investigation.metadata || %{},
      created_at: investigation.inserted_at,
      status: investigation.status
    }
  end

  defp apply_legacy_filters(investigations, filters) do
    investigations
    |> filter_by_date_range(Map.get(filters, :date_from), Map.get(filters, :date_to))
    |> filter_by_risk_level(Map.get(filters, :risk_level))
    |> filter_by_domain(Map.get(filters, :domain))
    |> sort_investigations(Map.get(filters, :sort_by, :created_at))
  end

  # Reserved for future OSINT report integration
  # Reserved for future filtering implementation

  defp filter_by_date_range(investigations, nil, nil), do: investigations

  defp filter_by_date_range(investigations, date_from, date_to) do
    Enum.filter(investigations, fn inv ->
      inv_date = inv.created_at

      date_from_ok = if date_from, do: DateTime.compare(inv_date, date_from) != :lt, else: true
      date_to_ok = if date_to, do: DateTime.compare(inv_date, date_to) != :gt, else: true

      date_from_ok and date_to_ok
    end)
  end

  defp filter_by_risk_level(investigations, nil), do: investigations

  defp filter_by_risk_level(investigations, risk_level) do
    Enum.filter(investigations, fn inv ->
      risk = get_in(inv, [:results, :risk_assessment, :level])
      risk == risk_level
    end)
  end

  defp filter_by_domain(investigations, nil), do: investigations

  defp filter_by_domain(investigations, domain) do
    Enum.filter(investigations, fn inv ->
      target = inv.target || ""
      String.contains?(String.downcase(target), String.downcase(domain))
    end)
  end

  defp sort_investigations(investigations, :created_at) do
    Enum.sort_by(investigations, & &1.created_at, {:desc, DateTime})
  end

  defp sort_investigations(investigations, :reputation_score) do
    Enum.sort_by(
      investigations,
      fn inv ->
        get_in(inv, [:results, :reputation_score]) || 0
      end,
      :desc
    )
  end

  defp sort_investigations(investigations, _), do: investigations

  defp count_investigations_today(investigations) do
    today = Date.utc_today()

    Enum.count(investigations, fn inv ->
      inv_date = DateTime.to_date(inv.created_at)
      Date.compare(inv_date, today) == :eq
    end)
  end

  defp calculate_avg_reputation_score(investigations) do
    scores =
      Enum.map(investigations, fn inv ->
        get_in(inv, [:results, :reputation_score]) || 0
      end)

    case scores do
      [] -> 0
      _ -> Float.round(Enum.sum(scores) / length(scores), 1)
    end
  end

  defp get_top_domains(investigations) do
    investigations
    |> Enum.map(fn inv ->
      case inv.target do
        nil -> nil
        email -> email |> String.split("@") |> List.last()
      end
    end)
    |> Enum.filter(&(&1 != nil))
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_domain, count} -> count end, :desc)
    |> Enum.take(5)
  end

  defp get_risk_distribution(investigations) do
    investigations
    |> Enum.map(fn inv ->
      get_in(inv, [:results, :risk_assessment, :level]) || "unknown"
    end)
    |> Enum.frequencies()
  end

  # Export functions

  defp export_as_json(investigation) do
    json_data = Jason.encode!(investigation, pretty: true)
    {:ok, json_data, "application/json"}
  end

  defp export_as_csv(investigation) do
    # Create CSV with key investigation data
    headers =
      "Target,Status,Reputation Score,Risk Level,Breaches Found,Social Profiles,Created At\n"

    row_data = [
      investigation.target || "N/A",
      investigation.status || "N/A",
      get_in(investigation, [:results, :reputation_score]) || "N/A",
      get_in(investigation, [:results, :risk_assessment, :level]) || "N/A",
      get_in(investigation, [:results, :breach_results, :breaches_found]) || "0",
      get_in(investigation, [:results, :social_profiles, :profiles_found]) || "0",
      DateTime.to_string(investigation.created_at)
    ]

    csv_data = headers <> (row_data |> Enum.join(",") |> Kernel.<>("\n"))
    {:ok, csv_data, "text/csv"}
  end

  defp export_as_pdf(investigation) do
    # For PDF export, we'll create a simple text format that could be converted to PDF
    # In a real implementation, you'd use a PDF library

    pdf_content = """
    OSINT Email Investigation Report
    ================================

    Target Email: #{investigation.target}
    Analysis Date: #{DateTime.to_string(investigation.created_at)}
    Status: #{investigation.status}

    REPUTATION SCORE: #{get_in(investigation, [:results, :reputation_score]) || "N/A"}
    RISK LEVEL: #{get_in(investigation, [:results, :risk_assessment, :level]) || "N/A"}

    BREACH INVESTIGATION:
    - Breaches Found: #{get_in(investigation, [:results, :breach_results, :breaches_found]) || "0"}
    - Risk Level: #{get_in(investigation, [:results, :breach_results, :risk_level]) || "N/A"}

    SOCIAL MEDIA PRESENCE:
    - Profiles Found: #{get_in(investigation, [:results, :social_profiles, :profiles_found]) || "0"}
    - Digital Footprint Score: #{get_in(investigation, [:results, :social_profiles, :digital_footprint_score]) || "N/A"}

    DOMAIN ANALYSIS:
    - Domain: #{get_in(investigation, [:results, :domain_analysis, :domain]) || "N/A"}
    - Registrar: #{get_in(investigation, [:results, :domain_analysis, :registrar]) || "N/A"}
    - Reputation Score: #{get_in(investigation, [:results, :domain_analysis, :reputation_score]) || "N/A"}

    CORPORATE CONNECTIONS:
    - Company Email: #{get_in(investigation, [:results, :corporate_links, :company_email]) || "N/A"}
    - Organization: #{get_in(investigation, [:results, :corporate_links, :organization]) || "N/A"}

    ================================
    Report generated by Prismatic OSINT Platform
    """

    {:ok, pdf_content, "application/pdf"}
  end
end
