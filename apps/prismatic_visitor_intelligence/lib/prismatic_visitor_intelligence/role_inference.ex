defmodule PrismaticVisitorIntelligence.RoleInference do
  @moduledoc """
  HAWKEYE-V2.2: Probabilistic Role Scoring Engine

  Implements weighted rule-based scoring for 5 decision-maker role categories.
  Returns confidence scores (0.0-1.0) with evidence collection for transparency.

  ## Role Categories
  - sales_leadership: VP Sales, Sales Director, BizDev
  - marketing_leadership: CMO, VP Marketing, Marketing Director
  - technical_leadership: CTO, VP Engineering, Engineering Manager
  - procurement: Procurement, Purchasing, Supply Chain
  - c_suite: CEO, CFO, COO, President

  ## Performance Target
  < 5ms inference time per session
  """

  require Logger

  # Role weight definitions with feature weights
  @sales_weights %{
    viewed_pricing: 0.35,
    viewed_demo: 0.25,
    viewed_case_studies: 0.20,
    time_on_site_high: 0.15,     # >300 seconds
    company_size_mid: 0.10,       # 50-200 employees
    business_hours: 0.05,
    return_visitor: 0.10
  }

  @marketing_weights %{
    viewed_blog: 0.25,
    viewed_resources: 0.20,
    viewed_case_studies: 0.20,
    viewed_about: 0.15,
    social_referrer: 0.15,
    campaign_tracking: 0.10,
    content_downloads: 0.10
  }

  @technical_weights %{
    viewed_api_docs: 0.40,
    viewed_security: 0.25,
    depth_score_high: 0.20,      # >0.7
    viewed_integrations: 0.15,
    viewed_technical_specs: 0.10,
    developer_tools: 0.05
  }

  @procurement_weights %{
    viewed_pricing: 0.30,
    viewed_enterprise: 0.25,
    viewed_security: 0.20,
    company_size_large: 0.15,    # >200 employees
    time_on_site_high: 0.10,
    viewed_compliance: 0.15,
    viewed_terms: 0.10
  }

  @c_suite_weights %{
    viewed_about: 0.20,
    viewed_investors: 0.25,
    viewed_leadership: 0.20,
    viewed_strategy: 0.15,
    company_size_large: 0.15,
    business_hours: 0.10,
    brief_focused_visit: 0.10    # <5 pages but strategic
  }

  @doc """
  Infer roles from extracted features with probabilistic scoring.

  Returns sorted list of roles with confidence > 0.3 threshold.

  ## Examples

      iex> RoleInference.infer_roles(%{viewed_pricing: true, viewed_demo: true})
      [
        %{
          role: :sales_leadership,
          confidence: 0.60,
          evidence: ["Viewed pricing page", "Viewed demo"]
        },
        %{
          role: :procurement,
          confidence: 0.30,
          evidence: ["Viewed pricing page"]
        }
      ]
  """
  @spec infer_roles(map()) :: list(map())
  def infer_roles(features) when is_map(features) do
    start_time = System.monotonic_time(:microsecond)

    # Score all roles in parallel for performance
    scores = [
      Task.async(fn -> {:sales_leadership, score_sales_leadership(features)} end),
      Task.async(fn -> {:marketing_leadership, score_marketing_leadership(features)} end),
      Task.async(fn -> {:technical_leadership, score_technical_leadership(features)} end),
      Task.async(fn -> {:procurement, score_procurement(features)} end),
      Task.async(fn -> {:c_suite, score_c_suite(features)} end)
    ]
    |> Enum.map(&Task.await(&1, 1000))
    |> Map.new()

    # Filter roles with confidence > 0.3 and sort by confidence
    result = scores
    |> Enum.filter(fn {_role, score} -> score > 0.3 end)
    |> Enum.sort_by(fn {_role, score} -> score end, :desc)
    |> Enum.map(fn {role, score} ->
      %{
        role: role,
        confidence: Float.round(score, 2),
        evidence: collect_evidence(role, features)
      }
    end)

    elapsed = System.monotonic_time(:microsecond) - start_time
    Logger.debug("[RoleInference] Completed in #{elapsed}μs (target: <5000μs)")

    result
  end

  # Sales Leadership Scorer
  defp score_sales_leadership(features) do
    score = 0.0

    score = score + if Map.get(features, :viewed_pricing, nil), do: @sales_weights.viewed_pricing, else: 0.0
    score = score + if Map.get(features, :viewed_demo, nil), do: @sales_weights.viewed_demo, else: 0.0
    score = score + if Map.get(features, :viewed_case_studies, nil), do: @sales_weights.viewed_case_studies, else: 0.0
    score = score + if get_time_on_site(features) > 300, do: @sales_weights.time_on_site_high, else: 0.0
    score = score + if company_size_mid?(features), do: @sales_weights.company_size_mid, else: 0.0
    score = score + if Map.get(features, :business_hours_visit, nil), do: @sales_weights.business_hours, else: 0.0
    score = score + if Map.get(features, :return_visitor, nil), do: @sales_weights.return_visitor, else: 0.0

    min(score, 1.0)
  end

  # Marketing Leadership Scorer
  defp score_marketing_leadership(features) do
    score = 0.0

    score = score + if Map.get(features, :viewed_blog, nil), do: @marketing_weights.viewed_blog, else: 0.0
    score = score + if Map.get(features, :viewed_resources, nil), do: @marketing_weights.viewed_resources, else: 0.0
    score = score + if Map.get(features, :viewed_case_studies, nil), do: @marketing_weights.viewed_case_studies, else: 0.0
    score = score + if Map.get(features, :viewed_about, nil), do: @marketing_weights.viewed_about, else: 0.0
    score = score + if Map.get(features, :social_referrer, nil), do: @marketing_weights.social_referrer, else: 0.0
    score = score + if has_campaign_tracking?(features), do: @marketing_weights.campaign_tracking, else: 0.0
    score = score + if Map.get(features, :content_downloads, nil), do: @marketing_weights.content_downloads, else: 0.0

    min(score, 1.0)
  end

  # Technical Leadership Scorer
  defp score_technical_leadership(features) do
    score = 0.0

    score = score + if Map.get(features, :viewed_api_docs, nil), do: @technical_weights.viewed_api_docs, else: 0.0
    score = score + if Map.get(features, :viewed_security, nil), do: @technical_weights.viewed_security, else: 0.0
    score = score + if depth_score_high?(features), do: @technical_weights.depth_score_high, else: 0.0
    score = score + if Map.get(features, :viewed_integrations, nil), do: @technical_weights.viewed_integrations, else: 0.0
    score = score + if Map.get(features, :viewed_technical_specs, nil), do: @technical_weights.viewed_technical_specs, else: 0.0
    score = score + if Map.get(features, :developer_tools, nil), do: @technical_weights.developer_tools, else: 0.0

    min(score, 1.0)
  end

  # Procurement Scorer
  defp score_procurement(features) do
    score = 0.0

    score = score + if Map.get(features, :viewed_pricing, nil), do: @procurement_weights.viewed_pricing, else: 0.0
    score = score + if Map.get(features, :viewed_enterprise, nil), do: @procurement_weights.viewed_enterprise, else: 0.0
    score = score + if Map.get(features, :viewed_security, nil), do: @procurement_weights.viewed_security, else: 0.0
    score = score + if company_size_large?(features), do: @procurement_weights.company_size_large, else: 0.0
    score = score + if get_time_on_site(features) > 300, do: @procurement_weights.time_on_site_high, else: 0.0
    score = score + if Map.get(features, :viewed_compliance, nil), do: @procurement_weights.viewed_compliance, else: 0.0
    score = score + if Map.get(features, :viewed_terms, nil), do: @procurement_weights.viewed_terms, else: 0.0

    min(score, 1.0)
  end

  # C-Suite Scorer
  defp score_c_suite(features) do
    score = 0.0

    score = score + if Map.get(features, :viewed_about, nil), do: @c_suite_weights.viewed_about, else: 0.0
    score = score + if Map.get(features, :viewed_investors, nil), do: @c_suite_weights.viewed_investors, else: 0.0
    score = score + if Map.get(features, :viewed_leadership, nil), do: @c_suite_weights.viewed_leadership, else: 0.0
    score = score + if Map.get(features, :viewed_strategy, nil), do: @c_suite_weights.viewed_strategy, else: 0.0
    score = score + if company_size_large?(features), do: @c_suite_weights.company_size_large, else: 0.0
    score = score + if Map.get(features, :business_hours_visit, nil), do: @c_suite_weights.business_hours, else: 0.0
    score = score + if brief_strategic_visit?(features), do: @c_suite_weights.brief_focused_visit, else: 0.0

    min(score, 1.0)
  end

  # Evidence Collection
  defp collect_evidence(:sales_leadership, features) do
    evidence = []
    evidence = if Map.get(features, :viewed_pricing, nil), do: ["Viewed pricing page" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_demo, nil), do: ["Viewed demo" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_case_studies, nil), do: ["Viewed case studies" | evidence], else: evidence
    evidence = if get_time_on_site(features) > 300, do: ["Extended session (>5 min)" | evidence], else: evidence
    evidence = if Map.get(features, :business_hours_visit, nil), do: ["Business hours visit" | evidence], else: evidence
    evidence = if Map.get(features, :return_visitor, nil), do: ["Return visitor" | evidence], else: evidence
    Enum.reverse(evidence)
  end

  defp collect_evidence(:marketing_leadership, features) do
    evidence = []
    evidence = if Map.get(features, :viewed_blog, nil), do: ["Viewed blog content" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_resources, nil), do: ["Viewed resources" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_case_studies, nil), do: ["Viewed case studies" | evidence], else: evidence
    evidence = if Map.get(features, :social_referrer, nil), do: ["Social media referral" | evidence], else: evidence
    evidence = if has_campaign_tracking?(features), do: ["Campaign tracking present" | evidence], else: evidence
    evidence = if Map.get(features, :content_downloads, nil), do: ["Downloaded content" | evidence], else: evidence
    Enum.reverse(evidence)
  end

  defp collect_evidence(:technical_leadership, features) do
    evidence = []
    evidence = if Map.get(features, :viewed_api_docs, nil), do: ["Viewed API documentation" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_security, nil), do: ["Viewed security info" | evidence], else: evidence
    evidence = if depth_score_high?(features), do: ["Deep technical exploration" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_integrations, nil), do: ["Viewed integrations" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_technical_specs, nil), do: ["Viewed technical specs" | evidence], else: evidence
    Enum.reverse(evidence)
  end

  defp collect_evidence(:procurement, features) do
    evidence = []
    evidence = if Map.get(features, :viewed_pricing, nil), do: ["Viewed pricing page" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_enterprise, nil), do: ["Viewed enterprise info" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_security, nil), do: ["Viewed security info" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_compliance, nil), do: ["Viewed compliance docs" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_terms, nil), do: ["Viewed terms & conditions" | evidence], else: evidence
    evidence = if company_size_large?(features), do: ["Large company (>200 employees)" | evidence], else: evidence
    Enum.reverse(evidence)
  end

  defp collect_evidence(:c_suite, features) do
    evidence = []
    evidence = if Map.get(features, :viewed_about, nil), do: ["Viewed about page" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_investors, nil), do: ["Viewed investor info" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_leadership, nil), do: ["Viewed leadership team" | evidence], else: evidence
    evidence = if Map.get(features, :viewed_strategy, nil), do: ["Viewed strategy content" | evidence], else: evidence
    evidence = if brief_strategic_visit?(features), do: ["Brief strategic review" | evidence], else: evidence
    evidence = if Map.get(features, :business_hours_visit, nil), do: ["Business hours visit" | evidence], else: evidence
    Enum.reverse(evidence)
  end

  defp collect_evidence(_, _), do: []

  # Helper Functions
  defp get_time_on_site(features) do
    Map.get(features, :time_on_site_seconds, 0)
  end

  defp company_size_mid?(features) do
    Map.get(features, :company_size, nil) in ["50-200", "51-200", "100-500"]
  end

  defp company_size_large?(features) do
    Map.get(features, :company_size, nil) in ["200-1000", "201-500", "501-1000", "1000-5000", "5000+", "10000+"]
  end

  defp has_campaign_tracking?(features) do
    Map.get(features, :utm_source, features[:utm_campaign] || Map.get(features, :utm_medium, nil))
  end

  defp depth_score_high?(features) do
    (Map.get(features, :depth_score, 0) > 0.7)
  end

  defp brief_strategic_visit?(features) do
    page_count = Map.get(features, :page_count, 0)
    has_strategic = Map.get(features, :viewed_about, features[:viewed_leadership] || Map.get(features, :viewed_investors, nil))

    page_count <= 5 && has_strategic
  end

  @doc """
  Process a visitor session and infer roles.
  Extracts features from session data and runs inference.
  """
  @spec process_session(map()) :: {:ok, list(map())} | {:error, term()}
  def process_session(session) when is_map(session) do
    try do
      features = extract_features(session)
      roles = infer_roles(features)
      {:ok, roles}
    rescue
      e ->
        Logger.error("[RoleInference] Error processing session: #{inspect(e)}")
        {:error, :inference_failed}
    end
  end

  # Feature Extraction from Session
  defp extract_features(session) do
    %{
      # Page features
      viewed_pricing: check_page_visited(session, ~r/pricing|plans|cost/i),
      viewed_demo: check_page_visited(session, ~r/demo|trial|sandbox/i),
      viewed_case_studies: check_page_visited(session, ~r/case-stud|testimonial|customer/i),
      viewed_api_docs: check_page_visited(session, ~r/api|docs|documentation|developer/i),
      viewed_security: check_page_visited(session, ~r/security|compliance|gdpr|soc2/i),
      viewed_integrations: check_page_visited(session, ~r/integration|connect|plugin/i),
      viewed_blog: check_page_visited(session, ~r/blog|article|post/i),
      viewed_resources: check_page_visited(session, ~r/resource|whitepaper|ebook|guide/i),
      viewed_about: check_page_visited(session, ~r/about|company|story/i),
      viewed_enterprise: check_page_visited(session, ~r/enterprise|corporate/i),
      viewed_compliance: check_page_visited(session, ~r/compliance|regulatory|audit/i),
      viewed_terms: check_page_visited(session, ~r/terms|legal|privacy/i),
      viewed_investors: check_page_visited(session, ~r/investor|shareholder|financial/i),
      viewed_leadership: check_page_visited(session, ~r/leadership|executive|team|founder/i),
      viewed_strategy: check_page_visited(session, ~r/strategy|vision|mission/i),
      viewed_technical_specs: check_page_visited(session, ~r/specification|requirement|architecture/i),

      # Behavioral features
      time_on_site_seconds: Map.get(session, :total_duration_ms, 0) / 1000,
      company_size: get_company_size(session),
      business_hours_visit: is_business_hours?(session),
      return_visitor: Map.get(session, :page_views, 0) > 5,
      social_referrer: is_social_referrer?(session),
      developer_tools: check_page_visited(session, ~r/github|gitlab|sdk|cli/i),
      content_downloads: false, # Would need event tracking
      depth_score: calculate_depth_score(session),
      page_count: Map.get(session, :page_views, 0),

      # UTM parameters
      utm_source: Map.get(session, :utm_source),
      utm_campaign: Map.get(session, :utm_campaign),
      utm_medium: Map.get(session, :utm_medium)
    }
  end

  defp check_page_visited(session, pattern) do
    # Check visited URLs from session events and pages
    pages = extract_visited_pages(session)

    Enum.any?(pages, fn page ->
      Regex.match?(pattern, page || "")
    end)
  end

  defp extract_visited_pages(session) do
    # Get pages from events
    event_pages = case Map.get(session, :events) do
      nil -> []
      events when is_list(events) ->
        events
        |> Enum.filter(fn event -> Map.get(event, :event_type, nil) == "pageview" end)
        |> Enum.map(fn event -> Map.get(event, :page_url, Map.get(event, :url, nil)) end)
      _ -> []
    end

    # Get pages from metadata
    metadata_pages = case get_in(session, [:metadata, "pages_visited"]) do
      pages when is_list(pages) -> pages
      _ -> []
    end

    # Get pages from direct field
    direct_pages = case Map.get(session, :pages_visited) do
      pages when is_list(pages) -> pages
      _ -> []
    end

    # Combine all sources
    (event_pages ++ metadata_pages ++ direct_pages)
    |> Enum.filter(&is_binary/1)
    |> Enum.uniq()
  end

  defp get_company_size(session) do
    Map.get(session, :company_size, "unknown")
  end

  defp is_business_hours?(session) do
    case Map.get(session, :first_seen_at) do
      nil -> false
      datetime ->
        hour = datetime.hour
        hour >= 9 && hour < 17
    end
  end

  defp is_social_referrer?(session) do
    referrer = Map.get(session, :referrer_domain, "")
    String.contains?(referrer, ["linkedin", "twitter", "facebook", "instagram"])
  end

  defp calculate_depth_score(session) do
    page_views = Map.get(session, :page_views, 0)
    duration_ms = Map.get(session, :total_duration_ms, 0)
    engagement = Map.get(session, :engagement_score, 0.0)

    # Weighted combination
    page_score = min(1.0, page_views / 20)
    duration_score = min(1.0, duration_ms / 600_000) # 10 minutes max

    (page_score * 0.3 + duration_score * 0.3 + engagement * 0.4)
    |> Float.round(2)
  end
end