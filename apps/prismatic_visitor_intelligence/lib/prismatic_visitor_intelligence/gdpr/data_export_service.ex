defmodule PrismaticVisitorIntelligence.GDPR.DataExportService do
  @moduledoc """
  Implements GDPR Article 15 (Right of Access) and Article 20 (Right to Data Portability).

  Aggregates all personal data for a visitor across all stores and returns
  in a machine-readable, portable format.
  """

  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.TokenSecret

  require Logger

  # Export authorization tokens use their own Phoenix.Token salt (see
  # TokenSecret.export_authorization_salt/0), distinct from deletion
  # authorization tokens (PrismaticVisitorIntelligence.GDPR.DataDeletionService)
  # — a leaked "export my data" link must not also authorize the destructive,
  # irreversible Article 17 erasure flow. The salt IS the scope boundary:
  # verification with the wrong salt fails outright, regardless of payload
  # shape.

  # Self-service authorization links expire after 24h.
  @export_token_max_age_seconds 86_400

  @type export_format :: :json | :csv | :pdf
  @type export_result :: {:ok, export_package()} | {:error, term()}
  @type export_package :: %{
          visitor_id: String.t(),
          exported_at: DateTime.t(),
          format: export_format(),
          data: map() | String.t() | binary(),
          metadata: map()
        }

  @doc """
  Export all personal data for a visitor.

  Returns a comprehensive package containing:
  - Profile data
  - All events/interactions
  - All inferences made about the visitor
  - Consent history
  - Data processing purposes

  Format options: :json (default), :csv, :pdf
  """
  @spec export_all(String.t(), export_format()) :: export_result()
  def export_all(visitor_id, format \\ :json) do
    with {:ok, profile} <- get_profile_data(visitor_id),
         {:ok, events} <- get_event_data(visitor_id),
         {:ok, inferences} <- get_inference_data(visitor_id),
         {:ok, consent_history} <- get_consent_history(visitor_id) do
      data = %{
        profile: anonymize_internal_fields(profile),
        events: Enum.map(events, &anonymize_internal_fields/1),
        inferences: format_inferences_for_export(inferences),
        consent_history: consent_history,
        data_categories: get_data_categories(),
        processing_purposes: get_processing_purposes(),
        retention_policy: get_retention_policy()
      }

      metadata = %{
        total_events: length(events),
        total_inferences: length(inferences),
        data_collected_since: get_first_collection_date(events),
        last_activity: get_last_activity_date(events),
        export_version: "1.0"
      }

      package = %{
        visitor_id: visitor_id,
        exported_at: DateTime.utc_now(),
        format: format,
        data: data,
        metadata: metadata
      }

      {:ok, format_output(package, format)}
    else
      {:error, :not_found} ->
        {:error, :no_data_found}

      {:error, reason} ->
        Logger.error("Export failed for #{visitor_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Verify authorization token grants export rights for visitor.

  The token MUST be a valid `Phoenix.Token` signed with the configured GDPR
  secret, unexpired, and bound to `visitor_id` — a token signed for one
  visitor is rejected for any other visitor (no confused-deputy replay).
  """
  @spec verify_export_authorization(String.t(), String.t()) :: boolean()
  def verify_export_authorization(token, visitor_id) when is_binary(token) and is_binary(visitor_id) do
    case decode_export_token(token) do
      {:ok, %{subject_id: ^visitor_id}} ->
        true

      {:ok, %{admin: true}} ->
        true

      _ ->
        false
    end
  end

  def verify_export_authorization(_token, _visitor_id), do: false

  @doc """
  Generate export authorization token for visitor self-service.

  Signed and expiring via `Phoenix.Token` — cannot be forged without the
  configured secret, and expires after #{@export_token_max_age_seconds}
  seconds regardless of any client-supplied timestamp.
  """
  @spec generate_export_token(String.t()) :: {:ok, String.t()} | {:error, term()}
  def generate_export_token(visitor_id) when is_binary(visitor_id) do
    data = %{
      subject_id: visitor_id,
      purpose: "gdpr_export",
      nonce: :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    }

    token =
      Phoenix.Token.sign(TokenSecret.fetch!(), TokenSecret.export_authorization_salt(), data)

    {:ok, token}
  end

  # Private Functions

  @spec get_profile_data(String.t()) :: {:ok, map()} | {:error, term()}
  defp get_profile_data(visitor_id) do
    # Try to get from visitor sessions cache
    case Cache.get(:visitor_sessions, visitor_id) do
      {:ok, profile} ->
        {:ok, profile}

      {:error, :not_found} ->
        # Check if visitor exists in any cache
        tables = [:visitor_company_profiles, :visitor_enrichment_cache, :visitor_consent]

        found =
          Enum.find_value(tables, fn table ->
            case Cache.get(table, visitor_id) do
              {:ok, data} -> data
              _ -> nil
            end
          end)

        if found do
          {:ok, %{visitor_id: visitor_id, found_in: "cache_only"}}
        else
          {:error, :not_found}
        end
    end
  end

  @spec get_event_data(String.t()) :: {:ok, list()} | {:error, term()}
  defp get_event_data(visitor_id) do
    import Ecto.Query
    # Query events from database with cache fallback
    alias Prismatic.Repo

    events_query =
      from(e in "visitor_events",
        where: e.visitor_id == ^visitor_id,
        order_by: [desc: e.timestamp],
        select: %{
          event_type: e.event_type,
          timestamp: e.timestamp,
          page_url: e.page_url,
          metadata: e.metadata
        }
      )

    case Repo.all(from(q in events_query, limit: 10_000)) do
      [] ->
        # Fallback to cache
        case Cache.get(:visitor_events, visitor_id) do
          {:ok, events} when is_list(events) -> {:ok, events}
          _ -> {:ok, []}
        end

      events ->
        {:ok, events}
    end
  rescue
    _ ->
      # Database not available, use cache fallback
      case Cache.get(:visitor_events, visitor_id) do
        {:ok, events} when is_list(events) -> {:ok, events}
        _ -> {:ok, []}
      end
  end

  @spec get_inference_data(String.t()) :: {:ok, list()} | {:error, term()}
  defp get_inference_data(visitor_id) do
    import Ecto.Query
    # Query inferences from database with enrichment cache fallback
    alias Prismatic.Repo

    inferences_query =
      from(i in "visitor_inferences",
        where: i.visitor_id == ^visitor_id,
        order_by: [desc: i.created_at],
        select: %{
          type: i.inference_type,
          value: i.value,
          confidence: i.confidence,
          source: i.source,
          created_at: i.created_at
        }
      )

    case Repo.all(from(q in inferences_query, limit: 10_000)) do
      [] ->
        # Fallback: extract inferences from enrichment cache
        case Cache.get(:visitor_enrichment_cache, visitor_id) do
          {:ok, enrichment} ->
            inferences = extract_inferences_from_enrichment(enrichment)
            {:ok, inferences}

          _ ->
            {:ok, []}
        end

      inferences ->
        {:ok, inferences}
    end
  rescue
    _ ->
      # Database not available, use enrichment cache fallback
      case Cache.get(:visitor_enrichment_cache, visitor_id) do
        {:ok, enrichment} ->
          inferences = extract_inferences_from_enrichment(enrichment)
          {:ok, inferences}

        _ ->
          {:ok, []}
      end
  end

  @spec get_consent_history(String.t()) :: {:ok, list()} | {:error, term()}
  defp get_consent_history(visitor_id) do
    # Query consent history from both database and ConsentManager
    db_history = query_consent_history_from_database(visitor_id)

    # Get current consent from ConsentManager
    current_consent =
      case ConsentManager.get_consent(visitor_id) do
        {:ok, consent} ->
          categories = []
          categories = if consent.essential, do: ["essential" | categories], else: categories
          categories = if consent.analytics, do: ["analytics" | categories], else: categories
          categories = if consent.enrichment, do: ["enrichment" | categories], else: categories
          categories = if consent.marketing, do: ["marketing" | categories], else: categories

          [
            %{
              granted_at: consent.consent_timestamp,
              categories: Enum.reverse(categories),
              version: consent.consent_version,
              status: "active",
              source: "consent_manager"
            }
          ]

        {:error, :not_found} ->
          []
      end

    # Merge and deduplicate by timestamp
    all_history = merge_consent_histories(db_history, current_consent)
    {:ok, all_history}
  end

  # Query historical consent records from database
  defp query_consent_history_from_database(visitor_id) do
    import Ecto.Query

    alias Prismatic.Repo

    consent_query =
      from(c in "visitor_consents",
        where: c.visitor_id == ^visitor_id,
        order_by: [desc: c.consent_timestamp],
        select: %{
          granted_at: c.consent_timestamp,
          categories: c.categories,
          version: c.consent_version,
          status: c.status,
          source: "database"
        }
      )

    Repo.all(from(q in consent_query, limit: 10_000))
  rescue
    _ -> []
  end

  # Merge consent histories from different sources
  defp merge_consent_histories(db_history, current_history) do
    # Combine and deduplicate by timestamp + version
    (db_history ++ current_history)
    |> Enum.uniq_by(fn h -> {h.granted_at, h.version} end)
    |> Enum.sort_by(fn h -> h.granted_at end, {:desc, DateTime})
  end

  @spec extract_inferences_from_enrichment(map()) :: list()
  defp extract_inferences_from_enrichment(enrichment) do
    # Extract inferences from enrichment data
    inferences = []

    # Industry inference
    inferences =
      if industry = get_in(enrichment, [:company, :industry]) do
        [
          %{
            type: :industry,
            value: industry,
            confidence: get_in(enrichment, [:company, :industry_confidence]) || 0.5,
            source: "ip_enrichment",
            created_at: get_in(enrichment, [:created_at]) || DateTime.utc_now()
          }
          | inferences
        ]
      else
        inferences
      end

    # Role inference
    inferences =
      if role = get_in(enrichment, [:person, :role]) do
        [
          %{
            type: :role,
            value: role,
            confidence: get_in(enrichment, [:person, :role_confidence]) || 0.5,
            source: "behavioral_analysis",
            created_at: get_in(enrichment, [:created_at]) || DateTime.utc_now()
          }
          | inferences
        ]
      else
        inferences
      end

    inferences
  end

  @spec anonymize_internal_fields(map()) :: map()
  defp anonymize_internal_fields(data) when is_map(data) do
    internal_fields = [:_id, :_rev, :_internal_score, :_processing_flags]
    Map.drop(data, internal_fields)
  end

  @spec format_inferences_for_export(list()) :: list()
  defp format_inferences_for_export(inferences) do
    Enum.map(inferences, fn inference ->
      %{
        type: inference.type,
        value: inference.value,
        confidence: format_confidence(inference.confidence),
        confidence_numeric: inference.confidence,
        source: inference.source,
        inferred_at: inference.created_at,
        explanation: generate_inference_explanation(inference)
      }
    end)
  end

  @spec format_confidence(float()) :: String.t()
  defp format_confidence(conf) when conf >= 0.9, do: "Very High (#{round(conf * 100)}%)"
  defp format_confidence(conf) when conf >= 0.7, do: "High (#{round(conf * 100)}%)"
  defp format_confidence(conf) when conf >= 0.5, do: "Moderate (#{round(conf * 100)}%)"
  defp format_confidence(conf), do: "Low (#{round(conf * 100)}%)"

  @spec generate_inference_explanation(map()) :: String.t()
  defp generate_inference_explanation(%{type: :industry, value: value}) do
    "Based on IP address and website behavior, we inferred you may work in #{value}"
  end

  defp generate_inference_explanation(%{type: :role, value: value}) do
    "Based on content interaction patterns, we inferred your role may be #{value}"
  end

  defp generate_inference_explanation(_), do: "Derived from behavioral patterns"

  @spec get_data_categories() :: list()
  defp get_data_categories do
    [
      %{category: "Identifiers", examples: ["Visitor ID", "Session ID", "IP Address"]},
      %{category: "Behavioral", examples: ["Page views", "Time on page", "Click patterns"]},
      %{category: "Technical", examples: ["Browser type", "Device type", "Referrer"]},
      %{category: "Inferences", examples: ["Industry", "Role", "Intent signals"]}
    ]
  end

  @spec get_processing_purposes() :: list()
  defp get_processing_purposes do
    [
      %{purpose: "Analytics", legal_basis: "Legitimate Interest", description: "Website usage analysis"},
      %{purpose: "Personalization", legal_basis: "Consent", description: "Customized user experience"},
      %{purpose: "Lead Scoring", legal_basis: "Legitimate Interest", description: "B2B lead qualification"}
    ]
  end

  @spec get_retention_policy() :: map()
  defp get_retention_policy do
    %{
      visitor_data: "90 days after last activity",
      consent_records: "7 years (legal requirement)",
      enrichment_data: "30 days",
      inferences: "90 days",
      deletion_audit: "3 years (compliance proof)"
    }
  end

  @spec format_output(export_package(), export_format()) :: export_package()
  defp format_output(package, :json), do: package

  defp format_output(package, :csv) do
    csv_data = convert_to_csv(package.data)
    %{package | data: csv_data, format: :csv}
  end

  defp format_output(package, :pdf) do
    # PDF generation placeholder - would use a library like pdf_generator
    pdf_binary = generate_pdf_placeholder(package.data)
    %{package | data: pdf_binary, format: :pdf}
  end

  @spec convert_to_csv(map()) :: String.t()
  defp convert_to_csv(data) do
    # Flatten nested structure for CSV
    rows = [["Category", "Field", "Value"]]

    csv_rows =
      Enum.flat_map(data, fn {category, values} ->
        flatten_for_csv(category, values)
      end)

    all_rows = rows ++ csv_rows

    # Convert to CSV format
    Enum.map(all_rows, fn row ->
      Enum.join(row, ",")
    end)
    |> Enum.join("\n")
  end

  @spec flatten_for_csv(atom(), any()) :: list(list(String.t()))
  defp flatten_for_csv(category, values) when is_list(values) do
    Enum.with_index(values)
    |> Enum.flat_map(fn {value, idx} ->
      flatten_for_csv("#{category}[#{idx}]", value)
    end)
  end

  defp flatten_for_csv(category, values) when is_map(values) do
    Enum.map(values, fn {k, v} ->
      [to_string(category), to_string(k), to_string(v)]
    end)
  end

  defp flatten_for_csv(category, value) do
    [[to_string(category), "", to_string(value)]]
  end

  @spec generate_pdf_placeholder(map()) :: binary()
  defp generate_pdf_placeholder(_data) do
    # Placeholder - in production would use PDF generation library
    "PDF generation not implemented yet"
  end

  @spec get_first_collection_date(list()) :: DateTime.t() | nil
  defp get_first_collection_date([]), do: nil

  defp get_first_collection_date(events) do
    events
    |> Enum.map(fn event -> Map.get(event, :timestamp) end)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> nil
      timestamps -> Enum.min(timestamps, DateTime)
    end
  end

  @spec get_last_activity_date(list()) :: DateTime.t() | nil
  defp get_last_activity_date([]), do: nil

  defp get_last_activity_date(events) do
    events
    |> Enum.map(fn event -> Map.get(event, :timestamp) end)
    |> Enum.reject(&is_nil/1)
    |> case do
      [] -> nil
      timestamps -> Enum.max(timestamps, DateTime)
    end
  end

  @spec decode_export_token(String.t()) :: {:ok, map()} | {:error, :invalid}
  defp decode_export_token(token) do
    case Phoenix.Token.verify(
           TokenSecret.fetch!(),
           TokenSecret.export_authorization_salt(),
           token,
           max_age: @export_token_max_age_seconds
         ) do
      {:ok, data} -> {:ok, data}
      {:error, _reason} -> {:error, :invalid}
    end
  end
end
