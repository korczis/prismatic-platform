defmodule Prismatic.VisitorIntelligence.Broadway.Stages do
  @moduledoc """
  Broadway pipeline processing stages for HAWKEYE.

  Provides the 4-stage processing pipeline:
  1. Validation - Data cleaning and schema validation
  2. Enrichment - Company and person identification
  3. Scoring - Engagement and intent calculation
  4. Inference - Probabilistic decision-making
  """
end

defmodule Prismatic.VisitorIntelligence.Broadway.Stages.Validation do
  @moduledoc """
  Stage 1: Validation and data cleaning.

  Responsibilities:
  - Schema validation
  - Data type conversion
  - Required field checking
  - Data sanitization
  """

  require Logger

  @required_fields [:session_id, :page_url, :timestamp]

  def process(raw_event) do
    with :ok <- validate_required_fields(raw_event),
         {:ok, cleaned} <- clean_data(raw_event),
         {:ok, normalized} <- normalize_fields(cleaned) do
      {:ok, normalized}
    end
  end

  defp validate_required_fields(event) do
    missing = Enum.filter(@required_fields, &(not Map.has_key?(event, &1)))

    if Enum.empty?(missing) do
      :ok
    else
      {:error, {:missing_fields, missing}}
    end
  end

  defp clean_data(event) do
    cleaned =
      event
      |> Map.update(:page_url, nil, &clean_url/1)
      |> Map.update(:referrer, nil, &clean_url/1)
      |> Map.update(:user_agent, nil, &clean_string/1)
      |> Map.update(:session_id, nil, &clean_string/1)

    {:ok, cleaned}
  end

  defp normalize_fields(event) do
    normalized =
      event
      |> normalize_timestamp()
      |> normalize_event_type()
      |> extract_url_components()
      |> ensure_metadata()

    {:ok, normalized}
  end

  defp clean_url(nil), do: nil
  defp clean_url(url) when is_binary(url) do
    url
    |> String.trim()
    |> URI.encode()
  end

  defp clean_string(nil), do: nil
  defp clean_string(str) when is_binary(str), do: String.trim(str)
  defp clean_string(_), do: nil

  defp normalize_timestamp(%{timestamp: timestamp} = event) when is_binary(timestamp) do
    case DateTime.from_iso8601(timestamp) do
      {:ok, dt, _} -> Map.put(event, :timestamp, dt)
      _ -> Map.put(event, :timestamp, DateTime.utc_now())
    end
  end
  defp normalize_timestamp(event), do: Map.put(event, :timestamp, DateTime.utc_now())

  defp normalize_event_type(%{event_type: type} = event) when is_binary(type) do
    Map.put(event, :event_type, String.to_atom(type))
  end
  defp normalize_event_type(event), do: Map.put(event, :event_type, :pageview)

  defp extract_url_components(%{page_url: url} = event) when is_binary(url) do
    case URI.parse(url) do
      %URI{host: host, path: path, query: query} ->
        event
        |> Map.put(:page_host, host)
        |> Map.put(:page_path, path)
        |> Map.put(:query_params, decode_query(query))

      _ ->
        event
    end
  end
  defp extract_url_components(event), do: event

  defp decode_query(nil), do: %{}
  defp decode_query(query), do: URI.decode_query(query)

  defp ensure_metadata(%{metadata: meta} = event) when is_map(meta), do: event
  defp ensure_metadata(event), do: Map.put(event, :metadata, %{})
end

defmodule Prismatic.VisitorIntelligence.Broadway.Stages.Enrichment do
  @moduledoc """
  Stage 2: Data enrichment via external APIs.

  Responsibilities:
  - IP geolocation
  - Company identification (Clearbit, Apollo)
  - Person identification (RB2B, Apollo)
  - Domain intelligence
  """

  alias Prismatic.VisitorIntelligence.Broadway.CircuitBreaker
  alias Prismatic.VisitorIntelligence.FeatureControl
  require Logger

  def process(event, context) do
    # Extract workspace_id from session_id for feature flag check
    workspace_id = extract_workspace_id(event)

    # Check if enrichment is enabled for this workspace
    if FeatureControl.enrichment_enabled?(workspace_id) do
      # Enrichment enabled - process normally
      enriched =
        event
        |> enrich_ip_location(context)
        |> enrich_company_data(context)
        |> enrich_person_data(context)
        |> add_enrichment_metadata()

      {:ok, enriched}
    else
      # Enrichment disabled - pass through unchanged with metadata
      event_with_metadata =
        event
        |> Map.put(:enrichment_skipped, true)
        |> Map.update(:metadata, %{}, fn meta ->
          Map.put(meta, :enrichment_disabled, true)
        end)

      Logger.debug("Enrichment stage skipped by feature flags",
        workspace_id: workspace_id,
        session_id: Map.get(event, :session_id)
      )

      {:ok, event_with_metadata}
    end
  end

  # Helper function to extract workspace_id
  # Prefers metadata.workspace_id, falls back to parsing session_id
  defp extract_workspace_id(event) do
    cond do
      # First priority: workspace_id from metadata (added by Ingest)
      is_map(event) and Map.has_key?(event, :metadata) and Map.has_key?(event.metadata, :workspace_id) ->
        workspace_id = event.metadata.workspace_id
        if is_binary(workspace_id) and workspace_id != "", do: workspace_id, else: "default"

      # Second priority: extract from namespaced session_id
      is_map(event) and Map.has_key?(event, :session_id) ->
        extract_workspace_from_session_id(event.session_id)

      # Third priority: check data.session_id (Broadway wraps event in data field)
      is_map(event) and Map.has_key?(event, :data) and is_map(event.data) and Map.has_key?(event.data, "session_id") ->
        extract_workspace_from_session_id(event.data["session_id"])

      true ->
        "default"
    end
  end

  # Helper to safely extract workspace_id from session_id string
  defp extract_workspace_from_session_id(session_id) when is_binary(session_id) do
    case String.split(session_id, ":", parts: 2) do
      [workspace_id, _session] when workspace_id != "" -> workspace_id
      _other -> "default"
    end
  end

  defp extract_workspace_from_session_id(_), do: "default"

  defp enrich_ip_location(%{ip_address: ip} = event, context) when is_binary(ip) do
    case CircuitBreaker.call(context.circuit_breakers.ip_api, fn ->
      fetch_ip_location(ip)
    end) do
      {:ok, location} ->
        event
        |> Map.put(:visitor_country, location[:country])
        |> Map.put(:visitor_city, location[:city])
        |> Map.put(:visitor_region, location[:region])
        |> Map.put(:visitor_timezone, location[:timezone])

      {:error, :circuit_open} ->
        Logger.debug("IP enrichment circuit breaker open")
        event

      {:error, reason} ->
        Logger.debug("IP enrichment failed: #{inspect(reason)}")
        event
    end
  end
  defp enrich_ip_location(event, _context), do: event

  defp enrich_company_data(event, context) do
    # Try multiple enrichment sources
    cond do
      company = try_clearbit_company(event, context) ->
        Map.merge(event, company)

      company = try_apollo_company(event, context) ->
        Map.merge(event, company)

      company = infer_company_from_domain(event) ->
        Map.merge(event, company)

      true ->
        event
    end
  end

  defp enrich_person_data(event, context) do
    # Try RB2B for person identification
    case try_rb2b_person(event, context) do
      nil -> event
      person -> Map.merge(event, person)
    end
  end

  defp try_clearbit_company(%{ip_address: ip, page_host: domain}, context)
       when is_binary(ip) and is_binary(domain) do
    case CircuitBreaker.call(context.circuit_breakers.clearbit, fn ->
      # Mock implementation - would call actual Clearbit API
      {:ok, %{
        company_name: "Example Corp",
        company_domain: domain,
        company_industry: "Technology",
        company_size: "51-200",
        company_profile_id: "clearbit_" <> Base.encode16(:crypto.strong_rand_bytes(6))
      }}
    end) do
      {:ok, company} -> company
      _ -> nil
    end
  end
  defp try_clearbit_company(_, _), do: nil

  defp try_apollo_company(%{page_host: domain}, context) when is_binary(domain) do
    case CircuitBreaker.call(context.circuit_breakers.apollo, fn ->
      # Mock implementation - would call actual Apollo API
      {:ok, %{
        company_name: "Apollo Example Inc",
        company_domain: domain,
        company_industry: "Software",
        company_size: "11-50"
      }}
    end) do
      {:ok, company} -> company
      _ -> nil
    end
  end
  defp try_apollo_company(_, _), do: nil

  defp try_rb2b_person(%{session_id: session_id}, context) when is_binary(session_id) do
    case CircuitBreaker.call(context.circuit_breakers.rb2b, fn ->
      # Mock implementation - would call actual RB2B API
      if :rand.uniform() > 0.7 do  # 30% identification rate
        {:ok, %{
          person_name: "John Doe",
          person_email: "john.doe@example.com",
          person_role: "VP Sales",
          person_department: "Sales",
          person_seniority: "VP",
          person_confidence: 0.85,
          person_source: "rb2b"
        }}
      else
        {:ok, nil}
      end
    end) do
      {:ok, person} -> person
      _ -> nil
    end
  end
  defp try_rb2b_person(_, _), do: nil

  defp infer_company_from_domain(%{page_host: domain}) when is_binary(domain) do
    # Basic inference from domain
    cleaned_domain = domain
      |> String.replace(~r/^www\./, "")
      |> String.split(".")
      |> List.first()

    if cleaned_domain && String.length(cleaned_domain) > 2 do
      %{
        company_name: String.capitalize(cleaned_domain),
        company_domain: domain,
        company_profile_id: "inferred_" <> domain
      }
    else
      nil
    end
  end
  defp infer_company_from_domain(_), do: nil

  defp fetch_ip_location(_ip) do
    # Mock implementation - would call actual IP API
    {:ok, %{
      country: "United States",
      city: "San Francisco",
      region: "California",
      timezone: "America/Los_Angeles"
    }}
  end

  defp add_enrichment_metadata(event) do
    sources = []
    sources = if event[:company_profile_id], do: ["company" | sources], else: sources
    sources = if event[:person_name], do: ["person" | sources], else: sources
    sources = if event[:visitor_country], do: ["location" | sources], else: sources

    Map.put(event, :enrichment_sources, sources)
  end
end

defmodule Prismatic.VisitorIntelligence.Broadway.Stages.Scoring do
  @moduledoc """
  Stage 3: Engagement and intent scoring.

  Calculates:
  - Engagement score based on behavior
  - Intent score based on page visits and actions
  - Classification labels (hot, warm, cool, cold)
  """

  def process(event) do
    scored =
      event
      |> calculate_engagement_score()
      |> calculate_intent_score()
      |> classify_intent()

    {:ok, scored}
  end

  defp calculate_engagement_score(event) do
    # Factors for engagement scoring
    base_score = 0.1

    # Page depth (more pages = more engaged)
    page_score = min(0.3, (event[:page_views] || 1) * 0.05)

    # Time on page
    time_score =
      case event[:time_on_page_seconds] do
        nil -> 0
        t when t < 10 -> 0
        t when t < 30 -> 0.1
        t when t < 60 -> 0.2
        t when t < 180 -> 0.3
        _ -> 0.4
      end

    # Has performed actions
    action_score =
      case event[:event_type] do
        :click -> 0.1
        :form_submit -> 0.3
        :download -> 0.2
        _ -> 0
      end

    # Company identification bonus
    company_bonus = if event[:company_name], do: 0.1, else: 0

    total_score = min(1.0, base_score + page_score + time_score + action_score + company_bonus)

    Map.put(event, :engagement_score, total_score)
  end

  defp calculate_intent_score(event) do
    # Factors for intent scoring
    base_score = 0.0

    # High-value pages
    page_intent =
      case event[:page_path] do
        "/pricing" <> _ -> 0.4
        "/demo" <> _ -> 0.5
        "/contact" <> _ -> 0.3
        "/features" <> _ -> 0.2
        "/case-studies" <> _ -> 0.2
        "/docs" <> _ -> 0.1
        _ -> 0
      end

    # UTM campaign indicates intent
    utm_intent =
      case event[:utm_source] do
        "google" -> 0.1
        "linkedin" -> 0.2
        "email" -> 0.15
        _ -> 0
      end

    # Person identification indicates higher intent
    person_bonus = if event[:person_name], do: 0.2, else: 0

    # Multiple sessions indicate research phase
    session_bonus = if event[:page_views] && event[:page_views] > 3, do: 0.1, else: 0

    total_score = min(1.0, base_score + page_intent + utm_intent + person_bonus + session_bonus)

    Map.put(event, :intent_score, total_score)
  end

  defp classify_intent(event) do
    classification =
      case event[:intent_score] do
        s when s >= 0.8 -> :hot
        s when s >= 0.6 -> :warm
        s when s >= 0.4 -> :cool
        _ -> :cold
      end

    Map.put(event, :intent_classification, classification)
  end
end

defmodule Prismatic.VisitorIntelligence.Broadway.Stages.Inference do
  @moduledoc """
  Stage 4: Probabilistic inference and decision-making.

  Uses Bayesian inference to:
  - Predict conversion probability
  - Identify decision-maker likelihood
  - Suggest next best actions
  """

  alias Prismatic.VisitorIntelligence.FeatureControl
  require Logger

  def process(event) do
    # Extract workspace_id from session_id for feature flag check
    workspace_id = extract_workspace_id(event)

    # Check if inference is enabled for this workspace
    if FeatureControl.inference_enabled?(workspace_id) do
      # Inference enabled - process normally
      inferred =
        event
        |> calculate_conversion_probability()
        |> infer_decision_maker_likelihood()
        |> suggest_next_actions()
        |> add_inference_metadata()

      {:ok, inferred}
    else
      # Inference disabled - pass through unchanged with metadata
      event_with_metadata =
        event
        |> Map.put(:inference_skipped, true)
        |> Map.update(:metadata, %{}, fn meta ->
          Map.put(meta, :inference_disabled, true)
        end)

      Logger.debug("Inference stage skipped by feature flags",
        workspace_id: workspace_id,
        session_id: Map.get(event, :session_id)
      )

      {:ok, event_with_metadata}
    end
  end

  # Helper function to extract workspace_id
  # Prefers metadata.workspace_id, falls back to parsing session_id
  defp extract_workspace_id(event) do
    cond do
      # First priority: workspace_id from metadata (added by Ingest)
      is_map(event) and Map.has_key?(event, :metadata) and Map.has_key?(event.metadata, :workspace_id) ->
        workspace_id = event.metadata.workspace_id
        if is_binary(workspace_id) and workspace_id != "", do: workspace_id, else: "default"

      # Second priority: extract from namespaced session_id
      is_map(event) and Map.has_key?(event, :session_id) ->
        extract_workspace_from_session_id(event.session_id)

      # Third priority: check data.session_id (Broadway wraps event in data field)
      is_map(event) and Map.has_key?(event, :data) and is_map(event.data) and Map.has_key?(event.data, "session_id") ->
        extract_workspace_from_session_id(event.data["session_id"])

      true ->
        "default"
    end
  end

  # Helper to safely extract workspace_id from session_id string
  defp extract_workspace_from_session_id(session_id) when is_binary(session_id) do
    case String.split(session_id, ":", parts: 2) do
      [workspace_id, _session] when workspace_id != "" -> workspace_id
      _other -> "default"
    end
  end

  defp extract_workspace_from_session_id(_), do: "default"

  defp calculate_conversion_probability(event) do
    # Bayesian probability calculation
    # P(conversion|evidence) = P(evidence|conversion) * P(conversion) / P(evidence)

    # Prior probability of conversion (baseline)
    prior = 0.02  # 2% baseline conversion rate

    # Likelihood based on evidence
    likelihood = 1.0

    # Adjust likelihood based on signals
    likelihood = likelihood * (if event[:company_name], do: 2.0, else: 1.0)
    likelihood = likelihood * (if event[:person_name], do: 3.0, else: 1.0)
    likelihood = likelihood * (if event[:intent_score] > 0.6, do: 2.5, else: 1.0)
    likelihood = likelihood * (if event[:engagement_score] > 0.5, do: 1.5, else: 1.0)
    likelihood = likelihood * (if is_binary(event[:page_path]) && event[:page_path] =~ ~r/pricing|demo/, do: 2.0, else: 1.0)

    # Calculate posterior probability
    # Simplified - would use proper Bayesian updating in production
    posterior = min(1.0, prior * likelihood)

    Map.put(event, :conversion_probability, posterior)
  end

  defp infer_decision_maker_likelihood(event) do
    # Score likelihood that visitor is a decision-maker
    score = 0.0

    # Job title indicators
    score = score + case event[:person_role] do
      role when is_binary(role) ->
        cond do
          role =~ ~r/CEO|CTO|CFO|President|Owner/i -> 1.0
          role =~ ~r/VP|Vice President|Director|Head/i -> 0.8
          role =~ ~r/Manager|Lead/i -> 0.5
          true -> 0.2
        end
      _ -> 0
    end

    # Department indicators
    score = score * case event[:person_department] do
      dept when is_binary(dept) ->
        if dept =~ ~r/Executive|C-Suite|Leadership/i, do: 1.5, else: 1.0
      _ -> 0.8
    end

    # Behavioral indicators
    score = if is_binary(event[:page_path]) && event[:page_path] =~ ~r/pricing|roi|case-studies/i, do: score * 1.2, else: score

    likelihood = min(1.0, score)
    Map.put(event, :decision_maker_likelihood, likelihood)
  end

  defp suggest_next_actions(event) do
    actions = []

    # High intent visitor
    actions = if event[:intent_score] >= 0.8 do
      ["immediate_sales_alert" | actions]
    else
      actions
    end

    # Identified decision maker
    actions = if event[:decision_maker_likelihood] >= 0.7 do
      ["executive_outreach" | actions]
    else
      actions
    end

    # High conversion probability
    actions = if event[:conversion_probability] >= 0.3 do
      ["personalized_demo_offer" | actions]
    else
      actions
    end

    # Engaged but not converting
    actions = if event[:engagement_score] >= 0.6 && event[:conversion_probability] < 0.2 do
      ["nurture_campaign" | actions]
    else
      actions
    end

    # Default action if no specific triggers
    actions = if Enum.empty?(actions) do
      ["standard_follow_up"]
    else
      actions
    end

    Map.put(event, :suggested_actions, actions)
  end

  defp add_inference_metadata(event) do
    Map.put(event, :inference_timestamp, DateTime.utc_now())
  end
end