defmodule HawkeyeTest.Generators.VisitorJourneyGenerator do
  @moduledoc """
  Generates realistic visitor browsing journeys based on role and intent.

  Creates believable page view sequences, timing patterns, and engagement
  metrics that match real-world visitor behavior.

  ## Journey Types

  - **:high_intent** - Pricing → Enterprise → Demo (decision-maker behavior)
  - **:evaluation** - Docs → Features → Comparison (evaluating product)
  - **:technical_research** - API Docs → GitHub → Blog (technical deep-dive)
  - **:casual_browse** - Homepage → About → Blog (low intent)
  - **:job_seeker** - Careers → Team → Culture (looking for job)
  - **:quick_check** - Single page, quick exit (bounce)

  ## Usage

      journey = VisitorJourneyGenerator.generate(
        person: %Person{title: "CTO", ...},
        company: %Company{name: "Avast", ...},
        journey_type: :high_intent,
        ip_address: "185.225.18.45"
      )

      journey.page_views
      # => [
      #   {"/", 15},
      #   {"/pricing", 45},
      #   {"/enterprise", 60},
      #   {"/demo", 120}
      # ]
  """

  alias HawkeyeTest.Types.VisitorJourney

  @doc """
  Generate a complete visitor journey.

  ## Options

  - `:person` - Person struct (required)
  - `:company` - Company struct (required)
  - `:journey_type` - Journey type atom (default: :high_intent)
  - `:ip_address` - IP address string (required)
  - `:entry_source` - Entry source (default: :organic)
  - `:user_agent` - User agent string (default: Chrome on macOS)
  """
  def generate(opts) do
    person = Keyword.fetch!(opts, :person)
    company = Keyword.fetch!(opts, :company)
    journey_type = Keyword.get(opts, :journey_type, :high_intent)
    ip_address = Keyword.fetch!(opts, :ip_address)
    entry_source = Keyword.get(opts, :entry_source, :organic)
    user_agent = Keyword.get(opts, :user_agent, default_user_agent())

    # Generate timing based on business hours
    {day_of_week, hour_of_day, started_at} = generate_timing(company.timezone, person.seniority)

    # Generate page views based on journey type and person role
    page_views = generate_page_views(journey_type, person)

    # Calculate expected HAWKEYE results
    {expected_confidence, expected_status} = calculate_expected_outcomes(
      journey_type,
      person,
      company,
      page_views
    )

    %VisitorJourney{
      session_id: generate_session_id(),
      person: person,
      company: company,
      ip_address: ip_address,
      user_agent: user_agent,
      accept_language: accept_language_for_region(company.country_code),
      journey_type: journey_type,
      entry_source: entry_source,
      entry_url: entry_url_for_source(entry_source),
      referrer: referrer_for_source(entry_source),
      page_views: page_views,
      started_at: started_at,
      day_of_week: day_of_week,
      hour_of_day: hour_of_day,
      timezone: company.timezone,
      scroll_depth: scroll_depth_for_journey(journey_type),
      clicks: clicks_for_journey(journey_type),
      form_interactions: form_interactions_for_journey(journey_type),
      expected_confidence: expected_confidence,
      expected_status: expected_status
    }
  end

  # ============================================================================
  # PAGE VIEW GENERATION - Role-Based Patterns
  # ============================================================================

  defp generate_page_views(journey_type, person) do
    case journey_type do
      :high_intent ->
        high_intent_journey(person)

      :evaluation ->
        evaluation_journey(person)

      :technical_research ->
        technical_research_journey(person)

      :casual_browse ->
        casual_browse_journey(person)

      :job_seeker ->
        job_seeker_journey(person)

      :quick_check ->
        quick_check_journey(person)

      :bot_traffic ->
        bot_traffic_journey(person)
    end
  end

  # High-intent journeys (decision-makers looking to buy)
  defp high_intent_journey(person) do
    base = [
      {"/", time_on_homepage(person.seniority)},
      {"/pricing", 45 + :rand.uniform(30)},
      # KEY SIGNAL
      {"/enterprise", 60 + :rand.uniform(40)}
      # Enterprise page
    ]

    # Executives spend more time on ROI/case studies
    additional =
      if person.seniority in [:c_level, :vp, :director] do
        [
          {"/customers", 30 + :rand.uniform(20)},
          {"/case-studies", 45 + :rand.uniform(30)},
          {"/demo", 120 + :rand.uniform(60)}
          # Request demo (HIGH VALUE)
        ]
      else
        [
          {"/features", 40 + :rand.uniform(20)},
          {"/demo", 90 + :rand.uniform(40)}
        ]
      end

    base ++ additional
  end

  # Evaluation journeys (comparing products)
  defp evaluation_journey(person) do
    base = [
      {"/", time_on_homepage(person.seniority)},
      {"/features", 50 + :rand.uniform(30)},
      {"/pricing", 35 + :rand.uniform(25)}
    ]

    # Technical roles read docs more
    additional =
      if person.department == :engineering do
        [
          {"/docs", 90 + :rand.uniform(60)},
          {"/api", 60 + :rand.uniform(40)},
          {"/integrations", 45 + :rand.uniform(25)}
        ]
      else
        [
          {"/customers", 30 + :rand.uniform(20)},
          {"/comparison", 40 + :rand.uniform(30)}
        ]
      end

    base ++ additional
  end

  # Technical research (engineers doing deep dive)
  defp technical_research_journey(_person) do
    [
      {"/docs", 120 + :rand.uniform(80)},
      # Long time in docs
      {"/api", 90 + :rand.uniform(60)},
      {"/docs/getting-started", 60 + :rand.uniform(40)},
      {"/docs/advanced", 75 + :rand.uniform(50)},
      {"/github", 30 + :rand.uniform(20)},
      # Check GitHub repo
      {"/blog/technical-deep-dive", 120 + :rand.uniform(60)}
    ]
  end

  # Casual browsing (low intent)
  defp casual_browse_journey(_person) do
    [
      {"/", 20 + :rand.uniform(15)},
      {"/about", 25 + :rand.uniform(15)},
      {"/blog", 40 + :rand.uniform(20)},
      {"/blog/post-1", 60 + :rand.uniform(30)}
    ]
  end

  # Job seeker
  defp job_seeker_journey(_person) do
    [
      {"/", 10 + :rand.uniform(10)},
      {"/careers", 45 + :rand.uniform(25)},
      {"/careers/engineering", 60 + :rand.uniform(30)},
      {"/team", 30 + :rand.uniform(20)},
      {"/culture", 40 + :rand.uniform(25)}
    ]
  end

  # Quick check (bounce)
  defp quick_check_journey(_person) do
    [
      {"/", 5 + :rand.uniform(10)}
      # Quick exit
    ]
  end

  # Bot traffic (suspicious pattern)
  defp bot_traffic_journey(_person) do
    # Very fast, many pages
    for i <- 1..20 do
      {"/page-#{i}", 1 + :rand.uniform(2)}
    end
  end

  # ============================================================================
  # TIMING GENERATION
  # ============================================================================

  defp generate_timing(timezone, seniority) do
    # Business days (Monday-Friday)
    day_of_week = Enum.random(1..5)

    # Hour based on seniority
    hour_of_day =
      case seniority do
        s when s in [:c_level, :vp] ->
          # Executives browse early morning or evening
          Enum.random([7, 8, 9, 18, 19, 20])

        :director ->
          Enum.random([8, 9, 10, 17, 18])

        _ ->
          # ICs during work hours
          Enum.random(9..17)
      end

    # Generate DateTime
    days_ago = :rand.uniform(7)

    # Find next occurrence of day_of_week going backwards
    target_date =
      Date.utc_today()
      |> Date.add(-days_ago)

    started_at =
      DateTime.new!(
        target_date,
        Time.new!(hour_of_day, :rand.uniform(60) - 1, :rand.uniform(60) - 1),
        timezone
      )
      |> DateTime.shift_zone!("Etc/UTC")

    {day_of_week, hour_of_day, started_at}
  end

  # ============================================================================
  # ENGAGEMENT METRICS
  # ============================================================================

  defp scroll_depth_for_journey(:high_intent), do: 0.85 + :rand.uniform() * 0.15
  defp scroll_depth_for_journey(:evaluation), do: 0.75 + :rand.uniform() * 0.20
  defp scroll_depth_for_journey(:technical_research), do: 0.90 + :rand.uniform() * 0.10
  defp scroll_depth_for_journey(:casual_browse), do: 0.40 + :rand.uniform() * 0.30
  defp scroll_depth_for_journey(:job_seeker), do: 0.60 + :rand.uniform() * 0.25
  defp scroll_depth_for_journey(:quick_check), do: 0.10 + :rand.uniform() * 0.20
  defp scroll_depth_for_journey(:bot_traffic), do: 0.0

  defp clicks_for_journey(:high_intent), do: 8 + :rand.uniform(7)
  defp clicks_for_journey(:evaluation), do: 6 + :rand.uniform(5)
  defp clicks_for_journey(:technical_research), do: 12 + :rand.uniform(8)
  defp clicks_for_journey(:casual_browse), do: 3 + :rand.uniform(4)
  defp clicks_for_journey(:job_seeker), do: 5 + :rand.uniform(4)
  defp clicks_for_journey(:quick_check), do: 0 + :rand.uniform(2)
  defp clicks_for_journey(:bot_traffic), do: 0

  defp form_interactions_for_journey(:high_intent), do: true
  defp form_interactions_for_journey(:evaluation), do: Enum.random([true, false])
  defp form_interactions_for_journey(:technical_research), do: Enum.random([true, false])
  defp form_interactions_for_journey(_), do: false

  # ============================================================================
  # EXPECTED OUTCOMES (for test validation)
  # ============================================================================

  defp calculate_expected_outcomes(journey_type, person, _company, page_views) do
    # Base confidence from journey type
    base_confidence =
      case journey_type do
        :high_intent -> 0.80
        :evaluation -> 0.70
        :technical_research -> 0.75
        :casual_browse -> 0.50
        :job_seeker -> 0.45
        :quick_check -> 0.30
        :bot_traffic -> 0.10
      end

    # Boost for decision-makers
    seniority_boost =
      case person.seniority do
        :c_level -> 0.10
        :vp -> 0.08
        :director -> 0.05
        _ -> 0.0
      end

    # Boost for time spent
    total_time = Enum.reduce(page_views, 0, fn {_path, time}, acc -> acc + time end)

    time_boost =
      cond do
        total_time > 300 -> 0.05
        # 5+ minutes
        total_time > 180 -> 0.03
        # 3+ minutes
        true -> 0.0
      end

    # Final confidence
    confidence = min(base_confidence + seniority_boost + time_boost, 0.95)

    # Status based on confidence
    status =
      cond do
        confidence >= 0.70 -> :green
        confidence >= 0.50 -> :yellow
        true -> :gray
      end

    {confidence, status}
  end

  # ============================================================================
  # HELPERS
  # ============================================================================

  defp time_on_homepage(:c_level), do: 10 + :rand.uniform(10)
  defp time_on_homepage(:vp), do: 12 + :rand.uniform(10)
  defp time_on_homepage(_), do: 15 + :rand.uniform(15)

  defp generate_session_id do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
  end

  defp default_user_agent do
    # Chrome on macOS (most common for B2B)
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
  end

  defp accept_language_for_region("CZ"), do: "cs,en-US;q=0.9,en;q=0.8"
  defp accept_language_for_region("SK"), do: "sk,en-US;q=0.9,en;q=0.8"
  defp accept_language_for_region("DE"), do: "de,en-US;q=0.9,en;q=0.8"
  defp accept_language_for_region(_), do: "en-US,en;q=0.9"

  defp entry_url_for_source(:organic), do: "https://www.google.com/"
  defp entry_url_for_source(:direct), do: nil
  defp entry_url_for_source(:referral), do: "https://news.ycombinator.com/"
  defp entry_url_for_source(:social), do: "https://linkedin.com/"
  defp entry_url_for_source(:paid), do: "https://www.google.com/aclk"

  defp referrer_for_source(:organic), do: "https://www.google.com/"
  defp referrer_for_source(:direct), do: nil
  defp referrer_for_source(:referral), do: "https://news.ycombinator.com/"
  defp referrer_for_source(:social), do: "https://linkedin.com/"
  defp referrer_for_source(:paid), do: "https://www.google.com/"
end
