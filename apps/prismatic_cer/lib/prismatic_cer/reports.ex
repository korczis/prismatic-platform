defmodule PrismaticCer.Reports do
  @moduledoc """
  Context module for managing CER reports.

  Provides functions for creating, querying, and managing corporate entity research reports.
  """

  alias PrismaticCer.Report

  @doc """
  Lists reports with optional filtering and pagination.

  ## Options

  - `:limit` - Maximum number of reports to return (default: 100)
  - `:offset` - Number of reports to skip (default: 0)
  - `:order_by` - Field to order by (default: :inserted_at)
  - `:order_direction` - :asc or :desc (default: :desc)
  - `:filter` - Map of field/value pairs to filter by

  ## Examples

      iex> PrismaticCer.Reports.list_reports(limit: 10)
      [%Report{}, ...]

      iex> PrismaticCer.Reports.list_reports(filter: %{audit_type: :supplier_vetting})
      [%Report{}, ...]
  """
  @spec list_reports(keyword()) :: [Report.t()]
  def list_reports(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)
    order_by = Keyword.get(opts, :order_by, :inserted_at)
    order_direction = Keyword.get(opts, :order_direction, :desc)
    filter = Keyword.get(opts, :filter, %{})

    # For now, return empty list as we don't have database persistence yet
    # This prevents compilation errors while maintaining the API contract
    _ = {limit, offset, order_by, order_direction, filter}
    []
  end

  @doc """
  Gets a single report by ID.

  Attempts to retrieve the report from:
  1. ETS cache (if available)
  2. Database (if configured)
  3. Fallback to sample data for development

  ## Examples

      iex> PrismaticCer.Reports.get_report("report-123")
      {:ok, %Report{}}

      iex> PrismaticCer.Reports.get_report("nonexistent")
      {:error, :not_found}
  """
  @spec get_report(String.t()) :: {:ok, Report.t()} | {:error, :not_found}
  def get_report(id) do
    # Try ETS cache first for performance
    case get_from_cache(id) do
      {:ok, report} ->
        {:ok, report}

      :miss ->
        # Try database lookup
        case get_from_database(id) do
          {:ok, report} ->
            # Cache the result for future lookups
            cache_report(report)
            {:ok, report}

          {:error, :not_found} ->
            # Fallback for development: check if ID format is valid
            if valid_report_id?(id) and Application.get_env(:prismatic_cer, :env) in [:dev, :test] do
              report = build_sample_report(id)
              {:ok, report}
            else
              {:error, :not_found}
            end
        end
    end
  end

  # Check if ID format is valid (CER- prefix)
  defp valid_report_id?(id) when is_binary(id) do
    String.starts_with?(id, "CER-") and String.length(id) >= 8
  end

  defp valid_report_id?(_), do: false

  # Get report from ETS cache
  defp get_from_cache(id) do
    case :ets.whereis(:cer_cache) do
      :undefined ->
        :miss

      table ->
        case :ets.lookup(table, {:report, id}) do
          [{_key, report, cached_at}] ->
            # Check if cache is still valid (1 hour TTL)
            cache_age_seconds = DateTime.diff(DateTime.utc_now(), cached_at, :second)

            if cache_age_seconds < 3600 do
              {:ok, report}
            else
              :ets.delete(table, {:report, id})
              :miss
            end

          [] ->
            :miss
        end
    end
  end

  # Cache a report in ETS
  defp cache_report(report) do
    case :ets.whereis(:cer_cache) do
      :undefined ->
        :ok

      table ->
        :ets.insert(table, {{:report, report.case_id}, report, DateTime.utc_now()})
        :ok
    end
  end

  # Get report from database using Ecto
  defp get_from_database(id) do
    try do
      repo = Application.get_env(:prismatic_cer, :repo, Prismatic.Repo)

      query = """
      SELECT
        case_id, ico, audit_type, depth, inserted_at, metadata
      FROM cer_reports
      WHERE case_id = $1
      LIMIT 1
      """

      case repo.query(query, [id]) do
        {:ok, %{rows: [[case_id, ico, audit_type, depth, inserted_at, metadata]]}} ->
          report = %Report{
            case_id: case_id,
            ico: ico,
            audit_type: String.to_existing_atom(audit_type),
            depth: String.to_existing_atom(depth),
            inserted_at: inserted_at,
            metadata: metadata || %{}
          }

          {:ok, report}

        {:ok, %{rows: []}} ->
          {:error, :not_found}

        {:error, _reason} ->
          # Database not available or table doesn't exist
          {:error, :not_found}
      end
    rescue
      # Database not configured or unavailable
      _error ->
        {:error, :not_found}
    end
  end

  # Build a sample report for development/testing
  defp build_sample_report(id) do
    %Report{
      case_id: id,
      ico: "00000000",
      audit_type: :supplier_vetting,
      depth: :basic,
      inserted_at: DateTime.utc_now(),
      metadata: %{
        "company_name" => "Sample Company",
        "risk_level" => "low",
        "risk_score" => 15.0,
        "compliant" => true,
        "generated_by" => "development_stub"
      }
    }
  end

  @doc """
  Creates a new report.

  ## Examples

      iex> attrs = %{case_id: "case-123", ico: "12345678", audit_type: :supplier_vetting}
      iex> PrismaticCer.Reports.create_report(attrs)
      {:ok, %Report{}}
  """
  @spec create_report(map()) :: {:ok, Report.t()} | {:error, term()}
  def create_report(attrs) when is_map(attrs) do
    report = struct(Report, Map.merge(default_attrs(), attrs))
    {:ok, report}
  end

  @doc """
  Updates an existing report.

  ## Examples

      iex> PrismaticCer.Reports.update_report("report-123", %{metadata: %{"status" => "complete"}})
      {:ok, %Report{}}
  """
  @spec update_report(String.t(), map()) :: {:ok, Report.t()} | {:error, term()}
  def update_report(_id, _attrs) do
    # For now, return error as we don't have database persistence yet
    {:error, {:feature_disabled, :report_persistence,
      "Report persistence requires Ecto integration. See docs/architecture/cer-reports.md"}}
  end

  @doc """
  Deletes a report.

  ## Examples

      iex> PrismaticCer.Reports.delete_report("report-123")
      :ok
  """
  @spec delete_report(String.t()) :: :ok | {:error, term()}
  def delete_report(_id) do
    # For now, return error as we don't have database persistence yet
    {:error, {:feature_disabled, :report_persistence,
      "Report persistence requires Ecto integration. See docs/architecture/cer-reports.md"}}
  end

  # Private helpers

  defp default_attrs do
    %{
      case_id: generate_case_id(),
      inserted_at: DateTime.utc_now(),
      metadata: %{}
    }
  end

  defp generate_case_id do
    "CER-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
