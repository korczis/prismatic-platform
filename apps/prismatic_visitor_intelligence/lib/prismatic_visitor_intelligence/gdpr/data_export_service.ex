defmodule PrismaticVisitorIntelligence.GDPR.DataExportService do
  @moduledoc """
  Implements GDPR Article 15 (Right of Access) and Article 20 (Right to Data Portability).

  Aggregates the personal data held for a visitor and returns it in a
  machine-readable, portable format.

  ## Where the data comes from

    * `visitor_sessions`, `visitor_events` and `visitor_inferences` (Postgres).
      The subject is resolved to session ids by
      `PrismaticVisitorIntelligence.GDPR.SubjectSessions`. Events and inferences
      are then read by `session_id`, the only key those tables carry. All
      database reads run in one transaction through `Repo.stream/2`, with no row
      cap and bounded by the `:timeout` option.
    * The `Cache` ETS tables (session profile, enrichment cache). Inferences
      derived from the enrichment cache are added to the database inferences.
      The session entries cached under each resolved session id (the bare id
      written by `Cache.update_session/2`, and `"session:<id>"` written by
      `Context`) are exported as `cached_sessions`; they hold the IP address,
      user agent and visited pages. Entries the pipeline cached under the
      subject's fingerprint for a session that is not attributed in Postgres
      are not disclosed, because the fingerprint is shared by everyone behind
      one IP address with the same browser build. They are counted in
      `metadata.unattributed_cached_sessions`, so the export never presents
      them as absent, and erasure purges them.
    * `ConsentManager` for consent. Consent is stored only in ETS; there is no
      consent table in the database.

  ## Options

    * `:from` / `:to` - a `DateTime` (or a UTC `NaiveDateTime`) bounding the
      exported events (`visitor_events.timestamp`) and inferences
      (`visitor_inferences.inference_timestamp`, falling back to `inserted_at`).
      Both bounds are inclusive. Sessions are always exported in full, because
      they identify the subject.
    * `:timeout` - transaction timeout in milliseconds (default 30_000).

  ## Failure

  A database failure is returned as
  `{:error, {:database_error, %{operation: :export, ...}}}`. It is never turned
  into an empty list or a cache fallback, because an export that cannot read the
  store must not look like a subject with no data.
  """

  import Ecto.Query

  alias Prismatic.Repo
  alias PrismaticVisitorIntelligence.Cache
  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.GDPR.SubjectSessions
  alias PrismaticVisitorIntelligence.GDPR.TokenSecret

  require Logger

  # Export authorization tokens use their own Plug.Crypto salt (see
  # TokenSecret.export_authorization_salt/0), distinct from deletion
  # authorization tokens (PrismaticVisitorIntelligence.GDPR.DataDeletionService)
  # — a leaked "export my data" link must not also authorize the destructive,
  # irreversible Article 17 erasure flow. The salt IS the scope boundary:
  # verification with the wrong salt fails outright, regardless of payload
  # shape.

  # Self-service authorization links expire after 24h.
  @export_token_max_age_seconds 86_400

  @default_timeout 30_000
  @stream_max_rows 1_000

  @type export_format :: :json | :csv | :pdf
  @type export_option ::
          {:from, DateTime.t() | NaiveDateTime.t()}
          | {:to, DateTime.t() | NaiveDateTime.t()}
          | {:timeout, pos_integer()}
  @type export_error ::
          :no_data_found
          | {:invalid_option, :opts | :from | :to | :timeout | :date_range}
          | SubjectSessions.database_error()
  @type export_result :: {:ok, export_package()} | {:error, export_error()}
  @type export_package :: %{
          visitor_id: String.t(),
          exported_at: DateTime.t(),
          format: export_format(),
          data: map() | String.t() | binary(),
          metadata: map()
        }

  @typep database_records :: %{
           session_ids: [Ecto.UUID.t()],
           sessions: [map()],
           events: [map()],
           inferences: [map()]
         }

  @typep export_range :: %{
           from: NaiveDateTime.t() | nil,
           to: NaiveDateTime.t() | nil,
           timeout: pos_integer()
         }

  @doc """
  Export all personal data for a visitor.

  Returns a package containing:
  - Profile data
  - The visitor's sessions
  - All events/interactions
  - All inferences made about the visitor
  - Consent history
  - Data processing purposes

  Format options: :json (default), :csv, :pdf. See the module documentation for
  `opts` (`:from`, `:to`, `:timeout`).
  """
  @spec export_all(String.t(), export_format(), [export_option()]) :: export_result()
  def export_all(visitor_id, format \\ :json, opts \\ []) do
    with {:ok, range} <- validate_options(opts),
         {:ok, records} <- read_database_records(visitor_id, range),
         cached_sessions = get_cached_sessions(records.session_ids),
         unattributed = count_unattributed_cached_sessions(visitor_id, cached_sessions),
         {:ok, profile} <- get_profile_data(visitor_id, records.sessions, unattributed),
         {:ok, consent_history} <- get_consent_history(visitor_id) do
      events = records.events
      inferences = records.inferences ++ get_cached_inferences(visitor_id)

      data = %{
        profile: anonymize_internal_fields(profile),
        sessions: records.sessions,
        cached_sessions: cached_sessions,
        events: Enum.map(events, &anonymize_internal_fields/1),
        inferences: format_inferences_for_export(inferences),
        consent_history: consent_history,
        data_categories: get_data_categories(),
        processing_purposes: get_processing_purposes(),
        retention_policy: get_retention_policy()
      }

      metadata = %{
        total_sessions: length(records.sessions),
        total_events: length(events),
        total_inferences: length(inferences),
        unattributed_cached_sessions: unattributed,
        date_range: %{from: range.from, to: range.to},
        data_collected_since: get_first_collection_date(events),
        last_activity: get_last_activity_date(events),
        export_version: "1.1"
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

  The token MUST be a valid `Plug.Crypto` signed with the configured GDPR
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

  Signed and expiring via `Plug.Crypto` — cannot be forged without the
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
      Plug.Crypto.sign(TokenSecret.fetch!(), TokenSecret.export_authorization_salt(), data)

    {:ok, token}
  end

  # Private Functions

  # -- Options ----------------------------------------------------------------

  @spec validate_options(term()) :: {:ok, export_range()} | {:error, export_error()}
  defp validate_options(opts) when is_list(opts) do
    with {:ok, from} <- normalize_bound(Keyword.get(opts, :from), :from),
         {:ok, to} <- normalize_bound(Keyword.get(opts, :to), :to),
         {:ok, timeout} <- validate_timeout(Keyword.get(opts, :timeout, @default_timeout)),
         :ok <- validate_range(from, to) do
      {:ok, %{from: from, to: to, timeout: timeout}}
    end
  end

  defp validate_options(_opts), do: {:error, {:invalid_option, :opts}}

  # Bounds are bound against `timestamp without time zone` columns, which hold
  # UTC. A DateTime in any zone is converted to its UTC wall-clock time; the
  # value is padded to microsecond precision because :naive_datetime_usec
  # refuses to dump anything else.
  @spec normalize_bound(term(), :from | :to) ::
          {:ok, NaiveDateTime.t() | nil} | {:error, export_error()}
  defp normalize_bound(nil, _key), do: {:ok, nil}

  defp normalize_bound(%DateTime{} = datetime, _key) do
    naive =
      datetime
      |> DateTime.to_unix(:microsecond)
      |> DateTime.from_unix!(:microsecond)
      |> DateTime.to_naive()

    {:ok, naive}
  end

  defp normalize_bound(%NaiveDateTime{microsecond: {microsecond, _precision}} = naive, _key) do
    {:ok, %{naive | microsecond: {microsecond, 6}}}
  end

  defp normalize_bound(_other, key), do: {:error, {:invalid_option, key}}

  @spec validate_timeout(term()) :: {:ok, pos_integer()} | {:error, export_error()}
  defp validate_timeout(timeout) when is_integer(timeout) and timeout > 0, do: {:ok, timeout}
  defp validate_timeout(_timeout), do: {:error, {:invalid_option, :timeout}}

  @spec validate_range(NaiveDateTime.t() | nil, NaiveDateTime.t() | nil) ::
          :ok | {:error, export_error()}
  defp validate_range(%NaiveDateTime{} = from, %NaiveDateTime{} = to) do
    if NaiveDateTime.after?(from, to),
      do: {:error, {:invalid_option, :date_range}},
      else: :ok
  end

  defp validate_range(_from, _to), do: :ok

  # -- Database ---------------------------------------------------------------

  @spec read_database_records(String.t(), export_range()) ::
          {:ok, database_records()} | {:error, SubjectSessions.database_error()}
  defp read_database_records(visitor_id, range) do
    Repo.transact(
      fn ->
        with {:ok, session_ids} <-
               SubjectSessions.resolve_session_ids(visitor_id, timeout: range.timeout) do
          {:ok, read_session_records(session_ids, range)}
        end
      end,
      timeout: range.timeout
    )
  rescue
    exception in [DBConnection.ConnectionError, DBConnection.OwnershipError, Postgrex.Error] ->
      {:error, SubjectSessions.database_error(:export, exception)}
  end

  @spec read_session_records([Ecto.UUID.t()], export_range()) :: database_records()
  defp read_session_records([], _range), do: %{session_ids: [], sessions: [], events: [], inferences: []}

  defp read_session_records(session_ids, range) do
    %{
      session_ids: session_ids,
      sessions: stream_all(sessions_query(session_ids), range.timeout),
      events: stream_all(events_query(session_ids, range), range.timeout),
      inferences:
        session_ids
        |> inferences_query(range)
        |> stream_all(range.timeout)
        |> Enum.map(&inference_from_row/1)
    }
  end

  # Repo.stream/2 must run inside a transaction; read_database_records/2
  # provides it.
  @spec stream_all(Ecto.Query.t(), pos_integer()) :: [map()]
  defp stream_all(query, timeout) do
    query
    |> Repo.stream(max_rows: @stream_max_rows, timeout: timeout)
    |> Enum.to_list()
  end

  @spec sessions_query([Ecto.UUID.t()]) :: Ecto.Query.t()
  defp sessions_query(session_ids) do
    from(vs in "visitor_sessions",
      where: vs.session_id in type(^session_ids, {:array, Ecto.UUID}),
      order_by: [desc: vs.last_activity_at, asc: vs.session_id],
      select: %{
        session_id: type(vs.session_id, Ecto.UUID),
        fingerprint: vs.fingerprint,
        visitor_id: type(vs.visitor_id, Ecto.UUID),
        ip_address: fragment("host(?)", vs.ip_address),
        user_agent: vs.user_agent,
        country_code: vs.country_code,
        region: vs.region,
        city: vs.city,
        timezone: vs.timezone,
        latitude: vs.latitude,
        longitude: vs.longitude,
        device_type: vs.device_type,
        os: vs.os,
        browser: vs.browser,
        screen_resolution: vs.screen_resolution,
        page_views: vs.page_views,
        total_duration_ms: vs.total_duration_ms,
        engagement_score: vs.engagement_score,
        intent_score: vs.intent_score,
        intent_classification: vs.intent_classification,
        company_name: vs.company_name,
        company_domain: vs.company_domain,
        company_industry: vs.company_industry,
        company_size: vs.company_size,
        company_data: vs.company_data,
        inferred_roles: vs.inferred_roles,
        person_name: vs.person_name,
        person_email: vs.person_email,
        person_role: vs.person_role,
        person_department: vs.person_department,
        person_seniority: vs.person_seniority,
        person_linkedin_url: vs.person_linkedin_url,
        person_phone: vs.person_phone,
        person_source: vs.person_source,
        referrer_url: vs.referrer_url,
        referrer_domain: vs.referrer_domain,
        traffic_source: vs.traffic_source,
        utm_source: vs.utm_source,
        utm_medium: vs.utm_medium,
        utm_campaign: vs.utm_campaign,
        utm_term: vs.utm_term,
        utm_content: vs.utm_content,
        consent_given: vs.consent_given,
        consent_timestamp: type(vs.consent_timestamp, :utc_datetime_usec),
        data_retention_expires_at: type(vs.data_retention_expires_at, :utc_datetime_usec),
        first_seen_at: type(vs.first_seen_at, :utc_datetime_usec),
        last_activity_at: type(vs.last_activity_at, :utc_datetime_usec),
        session_ended_at: type(vs.session_ended_at, :utc_datetime_usec),
        metadata: vs.metadata
      }
    )
  end

  @spec events_query([Ecto.UUID.t()], export_range()) :: Ecto.Query.t()
  defp events_query(session_ids, range) do
    from(e in "visitor_events",
      where: e.session_id in type(^session_ids, {:array, Ecto.UUID}),
      order_by: [desc: e.timestamp, asc: e.id],
      select: %{
        session_id: type(e.session_id, Ecto.UUID),
        event_type: e.event_type,
        timestamp: type(e.timestamp, :utc_datetime_usec),
        page_url: e.page_url,
        page_path: e.page_path,
        page_title: e.page_title,
        referrer: e.referrer,
        time_on_page_seconds: e.time_on_page_seconds,
        scroll_depth_percent: e.scroll_depth_percent,
        click_target: e.click_target,
        form_id: e.form_id,
        utm_source: e.utm_source,
        utm_medium: e.utm_medium,
        utm_campaign: e.utm_campaign,
        utm_term: e.utm_term,
        utm_content: e.utm_content,
        screen_width: e.screen_width,
        screen_height: e.screen_height,
        user_agent: e.user_agent,
        metadata: e.metadata
      }
    )
    |> filter_events_from(range.from)
    |> filter_events_to(range.to)
  end

  defp filter_events_from(query, nil), do: query

  defp filter_events_from(query, from), do: where(query, [e], e.timestamp >= type(^from, :naive_datetime_usec))

  defp filter_events_to(query, nil), do: query

  defp filter_events_to(query, to), do: where(query, [e], e.timestamp <= type(^to, :naive_datetime_usec))

  # inference_timestamp is nullable; inserted_at is NOT NULL, so the coalesce
  # always yields the time the inference was made or, failing that, stored.
  @spec inferences_query([Ecto.UUID.t()], export_range()) :: Ecto.Query.t()
  defp inferences_query(session_ids, range) do
    from(i in "visitor_inferences",
      where: i.session_id in type(^session_ids, {:array, Ecto.UUID}),
      order_by: [
        desc: fragment("coalesce(?, ?)", i.inference_timestamp, i.inserted_at),
        asc: i.id
      ],
      select: %{
        session_id: type(i.session_id, Ecto.UUID),
        primary_role: i.primary_role,
        decision_authority: i.decision_authority,
        technical_depth: i.technical_depth,
        buying_stage: i.buying_stage,
        engagement_level: i.engagement_level,
        confidence: i.confidence,
        abstention_reason: i.abstention_reason,
        reasoning: i.reasoning,
        behavioral_signals: i.behavioral_signals,
        content_preferences: i.content_preferences,
        interaction_patterns: i.interaction_patterns,
        model_version: i.model_version,
        inferred_at:
          type(
            fragment("coalesce(?, ?)", i.inference_timestamp, i.inserted_at),
            :utc_datetime_usec
          )
      }
    )
    |> filter_inferences_from(range.from)
    |> filter_inferences_to(range.to)
  end

  defp filter_inferences_from(query, nil), do: query

  defp filter_inferences_from(query, from) do
    where(
      query,
      [i],
      fragment("coalesce(?, ?)", i.inference_timestamp, i.inserted_at) >=
        type(^from, :naive_datetime_usec)
    )
  end

  defp filter_inferences_to(query, nil), do: query

  defp filter_inferences_to(query, to) do
    where(
      query,
      [i],
      fragment("coalesce(?, ?)", i.inference_timestamp, i.inserted_at) <=
        type(^to, :naive_datetime_usec)
    )
  end

  @spec inference_from_row(map()) :: map()
  defp inference_from_row(row) do
    %{
      type: :behavioral_profile,
      value: row.primary_role,
      confidence: row.confidence,
      source: "visitor_inferences (model #{row.model_version})",
      created_at: row.inferred_at,
      session_id: row.session_id,
      attributes:
        Map.take(row, [
          :decision_authority,
          :technical_depth,
          :buying_stage,
          :engagement_level,
          :content_preferences,
          :abstention_reason
        ]),
      signals: Map.take(row, [:reasoning, :behavioral_signals, :interaction_patterns])
    }
  end

  # -- Cache and consent ------------------------------------------------------

  # Data the pipeline cached under the fingerprint is not disclosed when it
  # cannot be attributed (see the module documentation), but it exists, so
  # the subject must not be told that no data is held.
  @spec get_profile_data(String.t(), [map()], non_neg_integer()) ::
          {:ok, map()} | {:error, :not_found}
  defp get_profile_data(visitor_id, sessions, unattributed) do
    case get_cached_profile(visitor_id) do
      {:ok, profile} ->
        {:ok, profile}

      :none when sessions != [] ->
        {:ok, %{visitor_id: visitor_id, found_in: "database", session_count: length(sessions)}}

      :none when unattributed > 0 ->
        {:ok, %{visitor_id: visitor_id, found_in: "cache_unattributed", session_count: 0}}

      :none ->
        {:error, :not_found}
    end
  end

  @spec get_cached_profile(String.t()) :: {:ok, map()} | :none
  defp get_cached_profile(visitor_id) do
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
          :none
        end
    end
  end

  # Cache.update_session/2 keys :visitor_sessions by the bare session id and
  # Context keys it by "session:<id>"; neither key is the subject identifier.
  @spec get_cached_sessions([Ecto.UUID.t()]) :: [%{cache_key: String.t(), data: term()}]
  defp get_cached_sessions(session_ids) do
    session_ids
    |> Enum.flat_map(fn session_id -> [session_id, "session:#{session_id}"] end)
    |> Enum.flat_map(fn key ->
      case Cache.get(:visitor_sessions, key) do
        {:ok, data} -> [%{cache_key: key, data: data}]
        {:error, :not_found} -> []
      end
    end)
  end

  @spec count_unattributed_cached_sessions(String.t(), [map()]) :: non_neg_integer()
  defp count_unattributed_cached_sessions(visitor_id, cached_sessions) do
    attributed = MapSet.new(cached_sessions, & &1.cache_key)

    visitor_id
    |> SubjectSessions.cached_session_keys()
    |> Enum.count(&(not MapSet.member?(attributed, &1)))
  end

  @spec get_cached_inferences(String.t()) :: [map()]
  defp get_cached_inferences(visitor_id) do
    case Cache.get(:visitor_enrichment_cache, visitor_id) do
      {:ok, enrichment} when is_map(enrichment) -> extract_inferences_from_enrichment(enrichment)
      _ -> []
    end
  end

  # Consent is held only by ConsentManager (ETS tables :visitor_consent and
  # :visitor_consent_revocations); there is no consent table in Postgres.
  @spec get_consent_history(String.t()) :: {:ok, list()}
  defp get_consent_history(visitor_id) do
    case ConsentManager.get_consent(visitor_id) do
      {:ok, consent} ->
        categories = []
        categories = if consent.essential, do: ["essential" | categories], else: categories
        categories = if consent.analytics, do: ["analytics" | categories], else: categories
        categories = if consent.enrichment, do: ["enrichment" | categories], else: categories
        categories = if consent.marketing, do: ["marketing" | categories], else: categories

        {:ok,
         [
           %{
             granted_at: consent.consent_timestamp,
             categories: Enum.reverse(categories),
             version: consent.consent_version,
             status: "active",
             source: "consent_manager"
           }
         ]}

      {:error, :not_found} ->
        {:ok, []}
    end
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

  # -- Formatting -------------------------------------------------------------

  @spec anonymize_internal_fields(map()) :: map()
  defp anonymize_internal_fields(data) when is_map(data) do
    internal_fields = [:_id, :_rev, :_internal_score, :_processing_flags]
    Map.drop(data, internal_fields)
  end

  @spec format_inferences_for_export(list()) :: list()
  defp format_inferences_for_export(inferences) do
    Enum.map(inferences, fn inference ->
      inference
      |> Map.take([:session_id, :attributes, :signals])
      |> Map.merge(%{
        type: inference.type,
        value: inference.value,
        confidence: format_confidence(inference.confidence),
        confidence_numeric: inference.confidence,
        source: inference.source,
        inferred_at: inference.created_at,
        explanation: generate_inference_explanation(inference)
      })
    end)
  end

  # The is_number/1 guards matter: in Erlang term order `nil >= 0.9` is true,
  # so an unguarded nil would be reported as "Very High".
  @spec format_confidence(number() | nil) :: String.t()
  defp format_confidence(conf) when is_number(conf) and conf >= 0.9, do: "Very High (#{round(conf * 100)}%)"

  defp format_confidence(conf) when is_number(conf) and conf >= 0.7, do: "High (#{round(conf * 100)}%)"

  defp format_confidence(conf) when is_number(conf) and conf >= 0.5, do: "Moderate (#{round(conf * 100)}%)"

  defp format_confidence(conf) when is_number(conf), do: "Low (#{round(conf * 100)}%)"
  defp format_confidence(_conf), do: "Unknown"

  @spec generate_inference_explanation(map()) :: String.t()
  defp generate_inference_explanation(%{type: :industry, value: value}) do
    "Based on IP address and website behavior, we inferred you may work in #{value}"
  end

  defp generate_inference_explanation(%{type: :role, value: value}) do
    "Based on content interaction patterns, we inferred your role may be #{value}"
  end

  defp generate_inference_explanation(%{type: :behavioral_profile, value: role}) when is_binary(role) do
    "Based on your browsing behavior in this session, we inferred your role may be #{role}"
  end

  defp generate_inference_explanation(%{type: :behavioral_profile}) do
    "A behavioral profile was computed for this session, but no role was inferred"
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

    (rows ++ csv_rows)
    |> Enum.map_join("\n", fn row -> Enum.map_join(row, ",", &csv_escape/1) end)
  end

  @spec flatten_for_csv(atom() | String.t(), any()) :: list(list(String.t()))
  defp flatten_for_csv(category, values) when is_list(values) do
    Enum.with_index(values)
    |> Enum.flat_map(fn {value, idx} ->
      flatten_for_csv("#{category}[#{idx}]", value)
    end)
  end

  defp flatten_for_csv(category, %_{} = value) do
    [[to_string(category), "", csv_value(value)]]
  end

  defp flatten_for_csv(category, values) when is_map(values) do
    Enum.map(values, fn {k, v} ->
      [to_string(category), to_string(k), csv_value(v)]
    end)
  end

  defp flatten_for_csv(category, value) do
    [[to_string(category), "", csv_value(value)]]
  end

  # Database rows carry nested JSONB maps, arrays and timestamps, which
  # to_string/1 cannot render.
  @spec csv_value(term()) :: String.t()
  defp csv_value(nil), do: ""
  defp csv_value(%DateTime{} = value), do: DateTime.to_iso8601(value)
  defp csv_value(%NaiveDateTime{} = value), do: NaiveDateTime.to_iso8601(value)
  defp csv_value(%Date{} = value), do: Date.to_iso8601(value)
  defp csv_value(%_{} = value), do: inspect(value)
  defp csv_value(value) when is_map(value) or is_list(value), do: encode_json(value)
  defp csv_value(value) when is_binary(value) or is_atom(value) or is_number(value), do: to_string(value)

  defp csv_value(value), do: inspect(value)

  @spec encode_json(map() | list()) :: String.t()
  defp encode_json(value) do
    # Jason.encode/1 returns {:error, _} (it does not raise) for values with
    # no Jason.Encoder implementation, such as tuples.
    case Jason.encode(value) do
      {:ok, json} -> json
      {:error, _reason} -> inspect(value)
    end
  end

  # Visitor-controlled values (page titles, user agents, referrers, click
  # targets) end up in this file, which people open in spreadsheets. A field
  # that starts with =, +, -, @, a tab or a carriage return is prefixed with
  # an apostrophe so it is read as text, not as a formula (OWASP CSV
  # injection). Plain numbers such as a negative longitude are left alone.
  @formula_prefixes ["=", "+", "-", "@", "\t", "\r"]

  @spec neutralize_formula(String.t()) :: String.t()
  defp neutralize_formula(field) do
    if String.starts_with?(field, @formula_prefixes) and not (field =~ ~r/\A-?\d+(\.\d+)?\z/),
      do: "'" <> field,
      else: field
  end

  @spec csv_escape(String.t()) :: String.t()
  defp csv_escape(field) do
    field = neutralize_formula(field)

    if String.contains?(field, [",", "\"", "\n", "\r"]) do
      "\"" <> String.replace(field, "\"", "\"\"") <> "\""
    else
      field
    end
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
    case Plug.Crypto.verify(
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
