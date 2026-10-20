# ============================================================================
# HAWKEYE DEMO DATA GENERATION MIX TASK
# ============================================================================
# Creates demo account and populates realistic sample data for HAWKEYE local testing
#
# Usage:
#   mix hawkeye.demo                    # Create demo account + sample data
#   mix hawkeye.demo --account-only     # Create only demo account
#   mix hawkeye.demo --data-only        # Create only sample data (requires account)
#   mix hawkeye.demo --clean            # Remove all demo data

defmodule Mix.Tasks.Hawkeye.Demo do
  @moduledoc """
  HAWKEYE Demo Data Generation

  Creates demo account (demo@hawkeye.app / demo123456) and populates realistic
  sample data for HAWKEYE visitor intelligence local testing.

  ## Usage

      mix hawkeye.demo                    # Create demo account + sample data
      mix hawkeye.demo --account-only     # Create only demo account
      mix hawkeye.demo --data-only        # Create only sample data
      mix hawkeye.demo --clean            # Remove all demo data

  ## Demo Account Details

  - Email: demo@hawkeye.app
  - Password: demo123456
  - Roles: admin (full HAWKEYE access)
  - Confirmed: Yes (ready to use)

  ## Demo Data Generated

  - 50 realistic visitor sessions across 5 companies
  - IP geolocation data (US, EU, APAC regions)
  - Company enrichment data (tech, consulting, enterprise)
  - Lead scoring data (qualified, unqualified, high-intent)
  - Email tracking events (opens, clicks, conversions)
  """

  use Mix.Task

  # Suppress undefined module warnings - these modules are in prismatic_web umbrella app
  @compile {:no_warn_undefined,
            [PrismaticWeb.Accounts, PrismaticWeb.Accounts.User, PrismaticWeb.Repo]}

  alias PrismaticWeb.Accounts
  alias PrismaticWeb.Repo

  @shortdoc "Generate HAWKEYE demo account and sample data"

  # Demo account credentials
  @demo_email "demo@hawkeye.app"
  @demo_password "demo123456"

  # Demo companies for visitor attribution
  @demo_companies [
    %{
      name: "Acme Corporation",
      domain: "acme.com",
      country: "US",
      region: "North America",
      employees: 500,
      industry: "Technology",
      revenue: "$50M - $100M",
      lead_score: 85
    },
    %{
      name: "Tech Solutions s.r.o.",
      domain: "techsolutions.cz",
      country: "CZ",
      region: "Europe",
      employees: 150,
      industry: "Software Consulting",
      revenue: "$10M - $25M",
      lead_score: 72
    },
    %{
      name: "Global Consulting Ltd",
      domain: "globalconsulting.com",
      country: "UK",
      region: "Europe",
      employees: 1200,
      industry: "Business Consulting",
      revenue: "$100M - $500M",
      lead_score: 91
    },
    %{
      name: "StartupXYZ GmbH",
      domain: "startupxyz.io",
      country: "DE",
      region: "Europe",
      employees: 25,
      industry: "FinTech",
      revenue: "$1M - $5M",
      lead_score: 45
    },
    %{
      name: "Enterprise Inc",
      domain: "enterprise.com",
      country: "CA",
      region: "North America",
      employees: 5000,
      industry: "Enterprise Software",
      revenue: "$1B+",
      lead_score: 96
    }
  ]

  @impl Mix.Task
  def run(args) do
    Mix.Task.run("app.start")

    {opts, _args, _} =
      OptionParser.parse(args,
        switches: [
          account_only: :boolean,
          data_only: :boolean,
          clean: :boolean,
          help: :boolean
        ]
      )

    cond do
      Map.get(opts, :help) ->
        show_help()

      Map.get(opts, :clean) ->
        clean_demo_data()

      Map.get(opts, :account_only) ->
        create_demo_account()

      Map.get(opts, :data_only) ->
        populate_demo_data()

      true ->
        # Default: create both account and data
        create_demo_account()
        populate_demo_data()
    end
  end

  # ============================================================================
  # DEMO ACCOUNT CREATION
  # ============================================================================

  defp create_demo_account do
    Mix.shell().info("🚀 Creating HAWKEYE demo account...")

    case get_or_create_demo_user() do
      {:ok, user} ->
        # A demo account without the admin role is not ready: stop here
        # instead of printing its credentials as if it were. Re-running is
        # still idempotent: assign_role/2 on a user who already has the role
        # updates the same value and returns :ok.
        if assign_admin_role(user) != :ok, do: System.halt(1)

        Mix.shell().info("✅ Demo account ready!")
        Mix.shell().info("   📧 Email: #{@demo_email}")
        Mix.shell().info("   🔑 Password: #{@demo_password}")
        Mix.shell().info("   🌐 Login at: http://localhost:4000")

      {:error, :exists} ->
        Mix.shell().info("ℹ️  Demo account already exists: #{@demo_email}")

      {:error, reason} ->
        Mix.shell().error("❌ Failed to create demo account: #{inspect(reason)}")
        System.halt(1)
    end
  end

  defp get_or_create_demo_user do
    case Accounts.get_user_by_email(@demo_email) do
      nil ->
        # Create new demo user
        attrs = %{
          email: @demo_email,
          password: @demo_password
        }

        case Accounts.register_user(attrs) do
          {:ok, user} ->
            # Immediately confirm account (skip email verification)
            confirmed_user =
              user
              |> Accounts.User.confirm_changeset()
              |> Repo.update!()

            {:ok, confirmed_user}

          {:error, changeset} ->
            {:error, changeset}
        end

      _existing_user ->
        {:error, :exists}
    end
  end

  @doc """
  Gives the demo user the predefined "admin" role through `accounts`.

  `PrismaticWeb.Accounts` keeps roles predefined: `assign_role/2` takes the
  role name and returns `:ok` or `{:error, reason}`, and `create_role/1` always
  returns `{:error, :roles_are_predefined}`. This used to look the role up,
  "create" it when missing with a `{:ok, role} =` match that could never
  succeed, pass the role map where a name is expected and match a `{:ok, _}`
  result that `assign_role/2` never returns. The compiler's type check flags
  the impossible match once `PrismaticWeb.Accounts` is on the code path, which
  `mix compile.strict` turns into a failure (#2070).
  """
  @spec assign_admin_role(struct(), module()) :: :ok | {:error, term()}
  def assign_admin_role(user, accounts \\ Accounts) do
    case accounts.assign_role(user, "admin") do
      :ok ->
        Mix.shell().info("   👑 Admin role assigned")
        :ok

      {:error, reason} = error ->
        Mix.shell().error("   Admin role not assigned: #{inspect(reason)}")
        error
    end
  end

  # ============================================================================
  # Demo Data Population
  # ============================================================================

  defp populate_demo_data do
    Mix.shell().info("📊 Populating HAWKEYE demo data...")

    # Check if HAWKEYE mode is set to demo
    hawkeye_mode = System.get_env("HAWKEYE_MODE", "dev")

    if hawkeye_mode != "demo" do
      Mix.shell().info("⚠️  Consider setting HAWKEYE_MODE=demo for full demo experience")
      Mix.shell().info("   export HAWKEYE_MODE=demo")
    end

    # Generate demo visitor sessions
    generate_demo_visitors()

    # Generate demo companies in storage
    store_demo_companies()

    # Generate demo enrichment data
    generate_demo_enrichment()

    Mix.shell().info("✅ Demo data populated!")
    Mix.shell().info("   👥 50 visitor sessions across 5 companies")
    Mix.shell().info("   🌍 Geographic spread: US, EU, APAC")
    Mix.shell().info("   📈 Lead scores: 45-96 range")
  end

  defp generate_demo_visitors do
    Mix.shell().info("   Creating visitor sessions...")

    # This would interact with the visitor intelligence system
    # For now, we'll just show what would be created
    companies = @demo_companies

    Enum.each(1..50, fn i ->
      company = Enum.random(companies)

      # Demo visitor session data
      session_data = %{
        visitor_id: "demo_visitor_#{i}",
        ip_address: generate_demo_ip(company.country),
        user_agent: generate_demo_user_agent(),
        company: company,
        # 30 seconds to 30 minutes
        session_duration: Enum.random(30..1800),
        page_views: Enum.random(1..25),
        referrer: generate_demo_referrer(),
        created_at: DateTime.utc_now() |> DateTime.add(-Enum.random(0..30), :day)
      }

      # In a real implementation, this would store in the visitor intelligence system
      # For demo, we'll store in ETS cache or log for visibility
      store_demo_session(session_data)
    end)
  end

  defp generate_demo_ip(country) do
    case country do
      "US" ->
        "#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "UK" ->
        "#{Enum.random(80..90)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "CZ" ->
        "#{Enum.random(85..89)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "DE" ->
        "#{Enum.random(78..85)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      "CA" ->
        "#{Enum.random(24..25)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"

      _ ->
        "#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}.#{Enum.random(1..254)}"
    end
  end

  defp generate_demo_user_agent do
    user_agents = [
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:121.0) Gecko/20100101 Firefox/121.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:121.0) Gecko/20100101 Firefox/121.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.2 Safari/605.1.15"
    ]

    Enum.random(user_agents)
  end

  defp generate_demo_referrer do
    referrers = [
      "https://google.com",
      "https://www.linkedin.com",
      "https://github.com",
      "https://news.ycombinator.com",
      "direct",
      "https://twitter.com"
    ]

    Enum.random(referrers)
  end

  defp store_demo_session(session_data) do
    # Store in ETS for demo purposes
    # In real implementation, this would go through the visitor intelligence pipeline
    table_name = :hawkeye_demo_sessions

    # Ensure ETS table exists
    unless :ets.info(table_name) != :undefined do
      :ets.new(table_name, [:set, :named_table, :public])
    end

    :ets.insert(table_name, {session_data.visitor_id, session_data})
  end

  defp store_demo_companies do
    Mix.shell().info("   Creating company profiles...")

    # Store companies in appropriate storage layer
    table_name = :hawkeye_demo_companies

    unless :ets.info(table_name) != :undefined do
      :ets.new(table_name, [:set, :named_table, :public])
    end

    Enum.each(@demo_companies, fn company ->
      :ets.insert(table_name, {company.domain, company})
    end)
  end

  defp generate_demo_enrichment do
    Mix.shell().info("   Generating enrichment data...")

    # Demo enrichment data simulating API responses
    enrichment_data = %{
      ip_geo_cache: generate_ip_geo_cache(),
      company_cache: generate_company_cache(),
      email_cache: generate_email_cache()
    }

    # Store in demo cache
    table_name = :hawkeye_demo_enrichment

    unless :ets.info(table_name) != :undefined do
      :ets.new(table_name, [:set, :named_table, :public])
    end

    :ets.insert(table_name, {:enrichment_data, enrichment_data})
  end

  defp generate_ip_geo_cache do
    # Demo IP geolocation responses
    %{
      "acme_ips" => %{
        country: "US",
        region: "California",
        city: "San Francisco",
        timezone: "America/Los_Angeles",
        isp: "Acme Corp"
      },
      "tech_solutions_ips" => %{
        country: "CZ",
        region: "Prague",
        city: "Prague",
        timezone: "Europe/Prague",
        isp: "Tech Solutions s.r.o."
      }
    }
  end

  defp generate_company_cache do
    # Demo company enrichment responses
    Enum.into(@demo_companies, %{}, fn company ->
      {company.domain,
       %{
         name: company.name,
         domain: company.domain,
         employees: company.employees,
         industry: company.industry,
         revenue: company.revenue,
         technologies: generate_demo_technologies(company.industry),
         social_profiles: generate_demo_social_profiles(company.name)
       }}
    end)
  end

  defp generate_demo_technologies(industry) do
    tech_stacks = %{
      "Technology" => ["JavaScript", "Python", "AWS", "React", "Node.js"],
      "Software Consulting" => ["Java", "Spring", "Docker", "Kubernetes", "PostgreSQL"],
      "Business Consulting" => ["Salesforce", "Microsoft Office", "PowerBI", "Teams"],
      "FinTech" => ["Python", "Django", "Redis", "Kafka", "Stripe"],
      "Enterprise Software" => ["Java", "Oracle", "SAP", "IBM", "Microservices"]
    }

    Map.get(tech_stacks, industry, ["Generic Software"])
  end

  defp generate_demo_social_profiles(company_name) do
    slug = String.downcase(company_name) |> String.replace([" ", "."], "-")

    %{
      linkedin: "https://linkedin.com/company/#{slug}",
      twitter: "https://twitter.com/#{slug}",
      github: "https://github.com/#{slug}"
    }
  end

  defp generate_email_cache do
    # Demo email intelligence responses
    %{
      "demo@hawkeye.app" => %{
        deliverable: true,
        breaches: ["LinkedIn 2021"],
        first_seen: "2023-01-15",
        last_seen: "2024-12-24",
        confidence: 0.95
      }
    }
  end

  # ============================================================================
  # CLEANUP OPERATIONS
  # ============================================================================

  defp clean_demo_data do
    Mix.shell().info("🧹 Cleaning HAWKEYE demo data...")

    # Delete demo account
    case Accounts.get_user_by_email(@demo_email) do
      nil ->
        Mix.shell().info("   ℹ️  Demo account not found")

      user ->
        case Repo.delete(user) do
          {:ok, _user} ->
            Mix.shell().info("   🗑️  Demo account deleted")

          {:error, reason} ->
            Mix.shell().error("   ❌ Failed to delete demo account: #{inspect(reason)}")
        end
    end

    # Clean ETS tables
    clean_ets_tables()

    Mix.shell().info("✅ Demo data cleaned!")
  end

  defp clean_ets_tables do
    tables = [:hawkeye_demo_sessions, :hawkeye_demo_companies, :hawkeye_demo_enrichment]

    Enum.each(tables, fn table ->
      if :ets.info(table) != :undefined do
        :ets.delete_all_objects(table)
        Mix.shell().info("   🗑️  Cleaned ETS table: #{table}")
      end
    end)
  end

  # ============================================================================
  # HELP DISPLAY
  # ============================================================================

  defp show_help do
    Mix.shell().info("""
    🦅 HAWKEYE Demo Data Generation

    Creates demo account and populates realistic sample data for HAWKEYE
    visitor intelligence local testing.

    ## Usage

        mix hawkeye.demo                    # Create demo account + sample data
        mix hawkeye.demo --account-only     # Create only demo account
        mix hawkeye.demo --data-only        # Create only sample data
        mix hawkeye.demo --clean            # Remove all demo data
        mix hawkeye.demo --help             # Show this help

    ## Demo Account

        Email:    demo@hawkeye.app
        Password: demo123456
        Roles:    admin (full HAWKEYE access)
        Login:    http://localhost:4000

    ## Environment Setup

    For full demo experience, set HAWKEYE demo mode:

        export HAWKEYE_MODE=demo

    This will simulate all external API calls and use local enrichment data.

    ## Sample Data

    - 50 realistic visitor sessions
    - 5 companies (US, EU regions)
    - IP geolocation data
    - Company enrichment profiles
    - Lead scoring data (45-96 range)
    - Email intelligence data

    ## Prerequisites

    Ensure the following services are running:

        docker-compose -f docker-compose.dev.yml up -d
        mix ecto.migrate
    """)
  end
end
