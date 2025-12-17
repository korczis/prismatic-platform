defmodule Prismatic.Hawkeye do
  @moduledoc """
  The Hawkeye context for visitor intelligence customer management.

  Handles beta customer onboarding, API key management, rate limiting,
  usage tracking, and feature access control.
  """

  import Ecto.Query, warn: false
  alias Prismatic.Repo
  alias Prismatic.Hawkeye.{Customer, CustomerUsage, ApiAuditLog}

  @doc """
  Creates a new beta customer with API credentials.

  Returns {:ok, %{customer: customer, api_secret: secret}} on success.
  The API secret is only returned once and should be securely transmitted to the customer.
  """
  def create_beta_customer(attrs \\ %{}) do
    {api_key, api_secret} = Customer.generate_api_credentials()
    beacon_script_id = Customer.generate_beacon_script_id()

    attrs =
      attrs
      |> Map.put(:api_key, api_key)
      |> Map.put(:api_secret_hash, Customer.hash_api_secret(api_secret))
      |> Map.put(:beacon_script_id, beacon_script_id)
      |> Map.put(:is_beta_customer, true)
      |> Map.put(:beta_expires_at, DateTime.utc_now() |> DateTime.add(90, :day) |> DateTime.truncate(:second))

    case %Customer{}
         |> Customer.changeset(attrs)
         |> Repo.insert() do
      {:ok, customer} ->
        {:ok, %{customer: customer, api_secret: api_secret}}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Lists all customers with optional filters.
  """
  def list_customers(filters \\ %{}) do
    query = from(c in Customer)

    query =
      Enum.reduce(filters, query, fn
        {:tier, tier}, query ->
          from c in query, where: c.tier == ^tier

        {:status, status}, query ->
          from c in query, where: c.status == ^status

        {:is_beta, true}, query ->
          from c in query, where: c.is_beta_customer == true

        _, query ->
          query
      end)

    Repo.all(query)
  end

  @doc """
  Gets a customer by ID.
  """
  def get_customer(id) do
    Repo.get(Customer, id)
  end

  @doc """
  Gets a customer by API key.
  """
  def get_customer_by_api_key(api_key) do
    Repo.get_by(Customer, api_key: api_key)
  end

  @doc """
  Authenticates a customer by API key and secret.
  """
  def authenticate_customer(api_key, api_secret) do
    with %Customer{} = customer <- get_customer_by_api_key(api_key),
         true <- Customer.verify_api_secret(api_secret, customer.api_secret_hash),
         true <- customer.status == "active" do
      {:ok, customer}
    else
      nil -> {:error, :invalid_credentials}
      false -> {:error, :invalid_credentials}
      _ -> {:error, :account_suspended}
    end
  end

  @doc """
  Updates customer information.
  """
  def update_customer(%Customer{} = customer, attrs) do
    customer
    |> Customer.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Tracks API usage for rate limiting and analytics.
  """
  def track_api_usage(%Customer{} = customer, endpoint, method, status_code, response_time_ms) do
    # Update customer's last activity
    customer
    |> Ecto.Changeset.change(%{
      last_activity_at: DateTime.utc_now() |> DateTime.truncate(:second),
      total_events_processed: customer.total_events_processed + 1
    })
    |> Repo.update()

    # Track hourly usage
    today = Date.utc_today()
    hour = DateTime.utc_now().hour

    usage =
      case Repo.get_by(CustomerUsage,
             customer_id: customer.id,
             date: today,
             hour: hour
           ) do
        nil ->
          %CustomerUsage{
            customer_id: customer.id,
            date: today,
            hour: hour
          }

        existing ->
          existing
      end

    usage
    |> Ecto.Changeset.change(%{
      api_calls_count: (usage.api_calls_count || 0) + 1,
      avg_response_time_ms: response_time_ms
    })
    |> Repo.insert_or_update()

    :ok
  end

  @doc """
  Checks if customer has exceeded rate limits.
  Returns {:ok, :within_limits} or {:error, :rate_limit_exceeded}
  """
  def check_rate_limit(%Customer{} = customer) do
    now = DateTime.utc_now()

    # Check minute rate limit
    minute_ago = DateTime.add(now, -60, :second)
    minute_count =
      from(a in ApiAuditLog,
        where: a.customer_id == ^customer.id,
        where: a.inserted_at >= ^minute_ago,
        select: count(a.id)
      )
      |> Repo.one()

    if minute_count >= customer.rate_limit_per_minute do
      {:error, :rate_limit_exceeded}
    else
      # Check hour rate limit
      hour_ago = DateTime.add(now, -3600, :second)
      hour_count =
        from(a in ApiAuditLog,
          where: a.customer_id == ^customer.id,
          where: a.inserted_at >= ^hour_ago,
          select: count(a.id)
        )
        |> Repo.one()

      if hour_count >= customer.rate_limit_per_hour do
        {:error, :rate_limit_exceeded}
      else
        # Check day rate limit
        day_ago = DateTime.add(now, -86400, :second)
        day_count =
          from(a in ApiAuditLog,
            where: a.customer_id == ^customer.id,
            where: a.inserted_at >= ^day_ago,
            select: count(a.id)
          )
          |> Repo.one()

        if day_count >= customer.rate_limit_per_day do
          {:error, :rate_limit_exceeded}
        else
          {:ok, :within_limits}
        end
      end
    end
  end

  @doc """
  Checks if customer has access to a specific feature.
  """
  def has_feature?(%Customer{} = customer, feature) do
    feature in (customer.features || [])
  end

  @doc """
  Gets usage statistics for a customer.
  """
  def get_customer_usage_stats(%Customer{} = customer, date_range \\ :last_30_days) do
    end_date = Date.utc_today()
    start_date =
      case date_range do
        :last_7_days -> Date.add(end_date, -7)
        :last_30_days -> Date.add(end_date, -30)
        :last_90_days -> Date.add(end_date, -90)
        {:custom, start, _end} -> start
      end

    usage_data =
      from(u in CustomerUsage,
        where: u.customer_id == ^customer.id,
        where: u.date >= ^start_date,
        where: u.date <= ^end_date,
        select: %{
          date: u.date,
          events: sum(u.events_count),
          sessions: sum(u.sessions_count),
          visitors: sum(u.unique_visitors_count),
          api_calls: sum(u.api_calls_count),
          enrichments: sum(u.enrichment_calls_count),
          errors: sum(u.error_count),
          rate_limits: sum(u.rate_limit_hits)
        },
        group_by: u.date,
        order_by: u.date
      )
      |> Repo.all()

    %{
      customer_id: customer.id,
      company: customer.company_name,
      tier: customer.tier,
      period: date_range,
      usage: usage_data,
      totals: calculate_totals(usage_data),
      quota_usage: calculate_quota_usage(customer, usage_data)
    }
  end

  @doc """
  Generates the beacon.js integration script for a customer.
  """
  def generate_beacon_script(%Customer{} = customer) do
    """
    <!-- HAWKEYE Visitor Intelligence Beacon -->
    <script>
      (function() {
        var script = document.createElement('script');
        script.src = '#{System.get_env("APP_URL", "https://prismatic.fly.dev")}/beacon/#{customer.beacon_script_id}/beacon.js';
        script.async = true;
        script.setAttribute('data-api-key', '#{customer.api_key}');
        script.setAttribute('data-domain', window.location.hostname);
        document.head.appendChild(script);
      })();
    </script>
    <!-- End HAWKEYE Beacon -->
    """
  end

  @doc """
  Creates the three beta customers as specified.
  """
  def setup_beta_customers do
    customers = [
      %{
        name: "TechStartup Demo",
        company_name: "TechStartup Demo",
        company_domain: "techstartup-demo.com",
        tier: :starter,
        billing_email: "billing@techstartup-demo.com",
        technical_contact_email: "tech@techstartup-demo.com",
        technical_contact_name: "Demo User",
        allowed_domains: ["techstartup-demo.com", "localhost"]
      },
      %{
        name: "SaaS Company Beta",
        company_name: "SaaS Company Beta",
        company_domain: "saas-beta.com",
        tier: :growth,
        billing_email: "billing@saas-beta.com",
        technical_contact_email: "tech@saas-beta.com",
        technical_contact_name: "Beta User",
        allowed_domains: ["saas-beta.com", "app.saas-beta.com", "localhost"]
      },
      %{
        name: "Enterprise Corp Test",
        company_name: "Enterprise Corp Test",
        company_domain: "enterprise-test.com",
        tier: :enterprise,
        billing_email: "billing@enterprise-test.com",
        technical_contact_email: "tech@enterprise-test.com",
        technical_contact_name: "Enterprise User",
        allowed_domains: ["enterprise-test.com", "*.enterprise-test.com", "localhost"]
      }
    ]

    results =
      Enum.map(customers, fn customer_attrs ->
        case create_beta_customer(customer_attrs) do
          {:ok, %{customer: customer, api_secret: secret}} ->
            %{
              success: true,
              company: customer.company_name,
              tier: customer.tier,
              api_key: customer.api_key,
              api_secret: secret,
              beacon_script_id: customer.beacon_script_id
            }

          {:error, changeset} ->
            %{
              success: false,
              company: customer_attrs.company_name,
              error: inspect(changeset.errors)
            }
        end
      end)

    {:ok, results}
  end

  # Private functions

  defp calculate_totals(usage_data) do
    Enum.reduce(usage_data, %{events: 0, sessions: 0, visitors: 0, api_calls: 0, errors: 0}, fn day, acc ->
      %{
        events: acc.events + (day.events || 0),
        sessions: acc.sessions + (day.sessions || 0),
        visitors: acc.visitors + (day.visitors || 0),
        api_calls: acc.api_calls + (day.api_calls || 0),
        errors: acc.errors + (day.errors || 0)
      }
    end)
  end

  defp calculate_quota_usage(customer, usage_data) do
    totals = calculate_totals(usage_data)

    %{
      events: %{
        used: totals.events,
        limit: customer.monthly_event_quota,
        percentage: Float.round(totals.events / customer.monthly_event_quota * 100, 2)
      },
      sessions: %{
        used: totals.sessions,
        limit: customer.max_sessions_per_month,
        percentage: Float.round(totals.sessions / customer.max_sessions_per_month * 100, 2)
      }
    }
  end
end