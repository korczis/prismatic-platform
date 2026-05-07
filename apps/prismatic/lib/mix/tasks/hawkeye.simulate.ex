# ============================================================================
# HAWKEYE VISITOR TRACKING SIMULATION MIX TASK
# ============================================================================
# Generates realistic visitor tracking events for HAWKEYE local testing
#
# Usage:
#   mix hawkeye.simulate                  # Run continuous simulation
#   mix hawkeye.simulate --burst 100     # Generate 100 events and stop
#   mix hawkeye.simulate --company acme  # Simulate specific company
#   mix hawkeye.simulate --stop          # Stop simulation

# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Simulation mix task — synthetic visitor intelligence data.
defmodule Mix.Tasks.Hawkeye.Simulate do
  @compile {:no_warn_undefined, [Prismatic.VisitorIntelligence.Broadway.Pipeline]}

  @moduledoc """
  HAWKEYE Visitor Tracking Simulation

  Generates realistic visitor tracking events for HAWKEYE local testing.
  Simulates various user behaviors, company visits, and lead flows.

  ## Usage

      mix hawkeye.simulate                  # Continuous simulation (10 events/min)
      mix hawkeye.simulate --burst 100     # Generate 100 events and stop
      mix hawkeye.simulate --rate 30       # 30 events per minute
      mix hawkeye.simulate --company acme  # Simulate specific company
      mix hawkeye.simulate --quiet         # Minimal output
      mix hawkeye.simulate --stop          # Stop any running simulation

  ## Event Types Simulated

  - Page views (landing, pricing, features, case studies)
  - Form submissions (demo requests, newsletter signups)
  - File downloads (whitepapers, case studies)
  - Video interactions (play, pause, complete)
  - Exit intent detection
  - Cross-session visitor return

  ## Companies Simulated

  - Acme Corp (Enterprise, Hot leads)
  - Tech Solutions (SMB, Warm leads)
  - Global Consulting (Enterprise, Hot leads)
  - StartupXYZ (Startup, Cool leads)
  - Enterprise Inc (Fortune 500, Hot leads)
  """

  use Mix.Task

  require Logger

  @shortdoc "Generate HAWKEYE visitor tracking events"

  # Simulation configuration
  # events per minute
  @default_rate 10
  @simulation_state_file ".hawkeye_simulation.pid"

  # Mock companies for simulation
  @companies %{
    "acme" => %{
      name: "Acme Corporation",
      domain: "acme.com",
      size: "Enterprise (500+ employees)",
      industry: "Technology",
      intent_level: :hot,
      conversion_rate: 0.15
    },
    "tech_solutions" => %{
      name: "Tech Solutions s.r.o.",
      domain: "techsolutions.cz",
      size: "SMB (50-250 employees)",
      industry: "Software Consulting",
      intent_level: :warm,
      conversion_rate: 0.08
    },
    "global_consulting" => %{
      name: "Global Consulting Ltd",
      domain: "globalconsulting.com",
      size: "Enterprise (1000+ employees)",
      industry: "Business Consulting",
      intent_level: :hot,
      conversion_rate: 0.12
    },
    "startupxyz" => %{
      name: "StartupXYZ GmbH",
      domain: "startupxyz.io",
      size: "Startup (<50 employees)",
      industry: "FinTech",
      intent_level: :cool,
      conversion_rate: 0.03
    },
    "enterprise_inc" => %{
      name: "Enterprise Inc",
      domain: "enterprise.com",
      size: "Fortune 500 (5000+ employees)",
      industry: "Enterprise Software",
      intent_level: :hot,
      conversion_rate: 0.18
    }
  }

  # Page types with intent scoring
  @page_types %{
    "landing" => %{intent_weight: 0.1, urls: ["/", "/home", "/welcome"]},
    "features" => %{intent_weight: 0.3, urls: ["/features", "/product", "/capabilities"]},
    "pricing" => %{intent_weight: 0.7, urls: ["/pricing", "/plans", "/quote"]},
    "case_studies" => %{
      intent_weight: 0.5,
      urls: ["/case-studies", "/customers", "/success-stories"]
    },
    "demo" => %{intent_weight: 0.8, urls: ["/demo", "/request-demo", "/get-started"]},
    "contact" => %{intent_weight: 0.9, urls: ["/contact", "/sales", "/book-meeting"]},
    "about" => %{intent_weight: 0.2, urls: ["/about", "/company", "/team"]},
    "blog" => %{intent_weight: 0.1, urls: ["/blog", "/resources", "/insights"]}
  }

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _args, _} =
      OptionParser.parse(args,
        switches: [
          burst: :integer,
          rate: :integer,
          company: :string,
          quiet: :boolean,
          stop: :boolean,
          help: :boolean
        ]
      )

    cond do
      Map.get(opts, :help) ->
        show_help()

      Map.get(opts, :stop) ->
        stop_simulation()

      Map.get(opts, :burst) ->
        run_burst_simulation(opts)

      true ->
        run_continuous_simulation(opts)
    end
  end

  # ============================================================================
  # SIMULATION MODES
  # ============================================================================

  defp run_continuous_simulation(opts) do
    if simulation_running?() do
      Mix.shell().error("❌ Simulation already running. Use --stop to stop it first.")
      System.halt(1)
    end

    rate = opts[:rate] || @default_rate
    company_filter = Map.get(opts, :company)
    quiet = Map.get(opts, :quiet, false)

    unless quiet do
      Mix.shell().info("🦅 Starting HAWKEYE visitor simulation...")
      Mix.shell().info("   📊 Rate: #{rate} events/minute")
      Mix.shell().info("   🏢 Company filter: #{company_filter || "all companies"}")
      Mix.shell().info("   ⏹️  Stop with: mix hawkeye.simulate --stop")
    end

    # Start simulation process
    pid = spawn(fn -> simulation_loop(rate, company_filter, quiet) end)
    save_simulation_pid(pid)

    unless quiet do
      Mix.shell().info("✅ Simulation started (PID: #{inspect(pid)})")
    end

    # Keep main process alive to show events in real-time
    if !quiet do
      Process.monitor(pid)
      wait_for_simulation()
    end
  end

  defp run_burst_simulation(opts) do
    count = Map.get(opts, :burst)
    company_filter = Map.get(opts, :company)
    quiet = Map.get(opts, :quiet, false)

    unless quiet do
      Mix.shell().info("🚀 Running HAWKEYE burst simulation...")
      Mix.shell().info("   📊 Events: #{count}")
      Mix.shell().info("   🏢 Company filter: #{company_filter || "all companies"}")
    end

    start_time = System.monotonic_time(:millisecond)

    Enum.each(1..count, fn i ->
      generate_visitor_event(company_filter)

      unless quiet or rem(i, 10) != 0 do
        Mix.shell().info("   Generated #{i}/#{count} events...")
      end
    end)

    duration = System.monotonic_time(:millisecond) - start_time

    unless quiet do
      Mix.shell().info("✅ Burst simulation complete!")
      Mix.shell().info("   ⏱️  Duration: #{duration}ms")
      Mix.shell().info("   🚀 Throughput: #{Float.round(count / (duration / 1000), 2)} events/sec")
    end
  end

  # ============================================================================
  # SIMULATION PROCESS MANAGEMENT
  # ============================================================================

  defp simulation_loop(rate, company_filter, quiet) do
    interval_ms = round(60_000 / rate)

    unless quiet do
      Mix.shell().info("🔄 Generating visitor event (next in #{interval_ms}ms)...")
    end

    generate_visitor_event(company_filter)

    # Schedule next event - intentional delay for simulation timing
    receive do
    after
      interval_ms -> :ok
    end

    simulation_loop(rate, company_filter, quiet)
  end

  defp stop_simulation do
    case get_simulation_pid() do
      nil ->
        Mix.shell().info("ℹ️  No simulation currently running")

      pid ->
        Process.exit(pid, :kill)
        File.rm(@simulation_state_file)
        Mix.shell().info("✅ Simulation stopped")
    end
  end

  defp simulation_running? do
    case get_simulation_pid() do
      nil -> false
      pid -> Process.alive?(pid)
    end
  end

  defp save_simulation_pid(pid) do
    File.write(@simulation_state_file, "#{:erlang.pid_to_list(pid)}")
  end

  defp get_simulation_pid do
    case File.read(@simulation_state_file) do
      {:ok, pid_string} ->
        try do
          :erlang.list_to_pid(String.to_charlist(String.trim(pid_string)))
        rescue
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp wait_for_simulation do
    receive do
      {:DOWN, _ref, :process, _pid, _reason} ->
        Mix.shell().info("🛑 Simulation stopped")
        File.rm(@simulation_state_file)
    end
  end

  # ============================================================================
  # EVENT GENERATION
  # ============================================================================

  defp generate_visitor_event(company_filter) do
    # Select company for this event
    company = select_company(company_filter)

    # Generate session or use existing
    session = generate_session(company)

    # Generate visitor event
    event = generate_event(session, company)

    # Store event for local testing
    store_event(event)

    # Log event for visibility
    log_event(event)

    event
  end

  defp select_company(nil) do
    # Random company selection
    company_key = Enum.random(Map.keys(@companies))
    {company_key, @companies[company_key]}
  end

  defp select_company(company_filter) do
    case @companies[company_filter] do
      nil ->
        Mix.shell().error("❌ Unknown company: #{company_filter}")
        Mix.shell().info("Available companies: #{Map.keys(@companies) |> Enum.join(", ")}")
        System.halt(1)

      company ->
        {company_filter, company}
    end
  end

  defp generate_session(company) do
    {_key, company_data} = company

    %{
      session_id: "sim_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower),
      fingerprint: generate_fingerprint(),
      ip_address: generate_ip_for_company(company_data),
      user_agent: generate_user_agent(),
      company_domain: company_data.domain,
      company_name: company_data.name,
      company_size: company_data.size,
      company_industry: company_data.industry,
      first_seen_at: DateTime.utc_now(),
      last_activity_at: DateTime.utc_now(),
      is_active: true,
      intent_level: company_data.intent_level
    }
  end

  defp generate_event(session, company) do
    {_key, company_data} = company
    page_type = select_page_type(company_data.intent_level)
    page_info = @page_types[page_type]

    %{
      event_id: "evt_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower),
      session_id: session.session_id,
      event_type: "page_view",
      page_url: "https://demo.hawkeye.app" <> Enum.random(page_info.urls),
      page_type: page_type,
      timestamp: DateTime.utc_now(),
      user_agent: session.user_agent,
      ip_address: session.ip_address,
      referrer: generate_referrer(),
      engagement_score: calculate_engagement_score(page_type, company_data.intent_level),
      intent_score: calculate_intent_score(page_type, company_data.intent_level),
      metadata: %{
        company: company_data.name,
        industry: company_data.industry,
        simulation: true,
        generated_at: DateTime.utc_now()
      }
    }
  end

  defp select_page_type(intent_level) do
    # Adjust page type probability based on intent level
    probabilities =
      case intent_level do
        :hot ->
          [
            {"pricing", 0.25},
            {"demo", 0.20},
            {"contact", 0.15},
            {"case_studies", 0.15},
            {"features", 0.15},
            {"landing", 0.05},
            {"about", 0.03},
            {"blog", 0.02}
          ]

        :warm ->
          [
            {"features", 0.30},
            {"case_studies", 0.25},
            {"pricing", 0.15},
            {"demo", 0.10},
            {"landing", 0.10},
            {"blog", 0.05},
            {"about", 0.03},
            {"contact", 0.02}
          ]

        :cool ->
          [
            {"landing", 0.35},
            {"features", 0.20},
            {"blog", 0.15},
            {"about", 0.10},
            {"case_studies", 0.10},
            {"pricing", 0.05},
            {"demo", 0.03},
            {"contact", 0.02}
          ]

        _ ->
          [
            {"landing", 0.40},
            {"blog", 0.20},
            {"features", 0.15},
            {"about", 0.10},
            {"case_studies", 0.08},
            {"pricing", 0.04},
            {"demo", 0.02},
            {"contact", 0.01}
          ]
      end

    # Select based on weighted probability
    rand_val = :rand.uniform()
    select_weighted(probabilities, rand_val, 0.0)
  end

  defp select_weighted([{item, weight} | _], rand_val, acc) when acc + weight >= rand_val do
    item
  end

  defp select_weighted([{_, weight} | rest], rand_val, acc) do
    select_weighted(rest, rand_val, acc + weight)
  end

  # fallback
  defp select_weighted([], _, _), do: "landing"

  defp generate_fingerprint do
    # Simulate device fingerprint
    components = [
      "screen_#{Enum.random(["1920x1080", "1366x768", "1440x900", "1280x720"])}",
      "tz_#{Enum.random(["UTC", "EST", "PST", "CET", "JST"])}",
      "lang_#{Enum.random(["en-US", "en-GB", "de-DE", "cs-CZ", "fr-FR"])}"
    ]

    :crypto.hash(:md5, Enum.join(components, ":")) |> Base.encode16(case: :lower)
  end

  defp generate_ip_for_company(%{domain: domain}) do
    # Generate IP addresses that roughly match company geography
    case domain do
      "acme.com" ->
        "#{Enum.random(50..70)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "techsolutions.cz" ->
        "#{Enum.random(85..89)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "globalconsulting.com" ->
        "#{Enum.random(80..90)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "startupxyz.io" ->
        "#{Enum.random(78..85)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "enterprise.com" ->
        "#{Enum.random(24..25)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      _ ->
        "#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"
    end
  end

  defp generate_user_agent do
    agents = [
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:121.0) Gecko/20100101 Firefox/121.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Safari/605.1.15"
    ]

    Enum.random(agents)
  end

  defp generate_referrer do
    referrers = [
      "https://google.com/search?q=B2B+intelligence+platform",
      "https://www.linkedin.com/feed/",
      "https://github.com/awesome-lists/awesome-b2b-tools",
      "https://news.ycombinator.com/item?id=12345678",
      "direct",
      "https://twitter.com/search?q=visitor+intelligence"
    ]

    Enum.random(referrers)
  end

  defp calculate_engagement_score(page_type, intent_level) do
    base_score = @page_types[page_type].intent_weight

    multiplier =
      case intent_level do
        :hot -> 1.2
        :warm -> 1.0
        :cool -> 0.8
        _ -> 0.6
      end

    # Add some randomness
    noise = (:rand.uniform() - 0.5) * 0.2

    (base_score * multiplier + noise)
    |> max(0.0)
    |> min(1.0)
    |> Float.round(3)
  end

  defp calculate_intent_score(page_type, intent_level) do
    base_score = @page_types[page_type].intent_weight

    multiplier =
      case intent_level do
        :hot -> 1.3
        :warm -> 1.0
        :cool -> 0.7
        _ -> 0.5
      end

    # Add some randomness
    noise = (:rand.uniform() - 0.5) * 0.15

    (base_score * multiplier + noise)
    |> max(0.0)
    |> min(1.0)
    |> Float.round(3)
  end

  # ============================================================================
  # EVENT STORAGE & LOGGING
  # ============================================================================

  defp store_event(event) do
    # Store in ETS for demo purposes
    table_name = :hawkeye_simulation_events

    unless :ets.info(table_name) != :undefined do
      :ets.new(table_name, [:set, :named_table, :public])
    end

    :ets.insert(table_name, {event.event_id, event})

    # Also store in Broadway pipeline if available
    try do
      case Code.ensure_loaded(Prismatic.VisitorIntelligence.Broadway.Pipeline) do
        {:module, _} ->
          Prismatic.VisitorIntelligence.Broadway.Pipeline.push_event(event)

        _ ->
          :pipeline_not_available
      end
    rescue
      _ -> :pipeline_not_available
    end
  end

  defp log_event(event) do
    Logger.info("HAWKEYE Simulation Event",
      event_id: event.event_id,
      session_id: event.session_id,
      page_type: event.page_type,
      company: event.metadata.company,
      engagement_score: event.engagement_score,
      intent_score: event.intent_score
    )
  end

  # ============================================================================
  # HELP & UTILITIES
  # ============================================================================

  defp show_help do
    Mix.shell().info("""
    🦅 HAWKEYE Visitor Tracking Simulation

    Generates realistic visitor tracking events for HAWKEYE local testing.

    ## Usage

        mix hawkeye.simulate                  # Continuous simulation (10 events/min)
        mix hawkeye.simulate --burst 100     # Generate 100 events and stop
        mix hawkeye.simulate --rate 30       # 30 events per minute
        mix hawkeye.simulate --company acme  # Simulate specific company
        mix hawkeye.simulate --quiet         # Minimal output
        mix hawkeye.simulate --stop          # Stop running simulation
        mix hawkeye.simulate --help          # Show this help

    ## Companies Available

        acme            - Acme Corporation (Enterprise, Hot leads)
        tech_solutions  - Tech Solutions s.r.o. (SMB, Warm leads)
        global_consulting - Global Consulting Ltd (Enterprise, Hot leads)
        startupxyz      - StartupXYZ GmbH (Startup, Cool leads)
        enterprise_inc  - Enterprise Inc (Fortune 500, Hot leads)

    ## Event Types Generated

        - Page views (weighted by intent level)
        - Company identification events
        - Engagement scoring events
        - Intent classification events
        - Geographic enrichment events

    ## Prerequisites

    Ensure HAWKEYE services are running:

        docker-compose -f docker-compose.dev.yml up -d
        export HAWKEYE_MODE=demo
        mix phx.server

    ## Monitoring

    Events are stored in ETS table `:hawkeye_simulation_events` and pushed
    to the Broadway pipeline if available.

    View live events in Phoenix logs or HAWKEYE dashboard.
    """)
  end
end
