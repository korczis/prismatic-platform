# Test helper for PrismaticVisitorIntelligence

ExUnit.start(capture_log: true)

# Configure test environment
Application.put_env(:prismatic_visitor_intelligence, :test_mode, true)
Application.put_env(:prismatic_visitor_intelligence, :enable_enrichment, false)

# Mock ETS tables for testing
defmodule PrismaticVisitorIntelligence.TestHelpers do
  @moduledoc """
  Test helper functions for Visitor Intelligence tests.
  """

  alias PrismaticVisitorIntelligence.Schemas.{
    VisitorSession,
    VisitorEvent,
    CompanyProfile,
    VisitorEnrichment,
    ComplianceConsent
  }

  @doc """
  Generate a valid visitor event for testing.
  """
  def build_event(attrs \\ %{}) do
    Map.merge(
      %{
        event_id: "evt_" <> random_string(16),
        type: "pageview",
        ip_address: random_ip(),
        user_agent: "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36",
        page_url: "/pricing",
        referrer: "https://google.com",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        session_id: "sess_" <> random_string(12),
        visitor_fingerprint: "fp_" <> random_string(16),
        headers: %{},
        metadata: %{}
      },
      attrs
    )
  end

  @doc """
  Generate a batch of events.
  """
  def build_events(count, base_attrs \\ %{}) do
    Enum.map(1..count, fn i ->
      build_event(Map.merge(base_attrs, %{
        page_url: "/page-#{i}",
        timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second) |> DateTime.truncate(:second)
      }))
    end)
  end

  @doc """
  Generate a visitor session.
  """
  def build_session(attrs \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    fingerprint = attrs[:fingerprint] || "fp_" <> random_string(16)
    device_type = attrs[:device_type] || "desktop"
    is_bot = attrs[:is_bot] || false

    %VisitorSession{
      id: Ecto.UUID.generate(),
      session_id: attrs[:session_id] || "sess_" <> random_string(12),
      ip_address: attrs[:ip_address] || random_ip(),
      ip_version: attrs[:ip_version] || :ipv4,
      user_agent: attrs[:user_agent] || "Mozilla/5.0 (Test)",
      user_agent_parsed: attrs[:user_agent_parsed] || %{},
      first_seen_at: attrs[:first_seen_at] || now,
      last_seen_at: attrs[:last_seen_at] || now,
      page_views: attrs[:page_views] || 0,
      unique_pages: attrs[:unique_pages] || 0,
      total_time_seconds: attrs[:total_time_seconds] || 0,
      engagement_score: attrs[:engagement_score] || 0.0,
      intent_score: attrs[:intent_score] || 0.0,
      status: attrs[:status] || :active,
      referrer_domain: attrs[:referrer_domain],
      entry_page: attrs[:entry_page],
      exit_page: attrs[:exit_page],
      country_code: attrs[:country_code],
      region: attrs[:region],
      city: attrs[:city],
      metadata: %{
        fingerprint: fingerprint,
        is_bot: is_bot,
        device_type: device_type,
        pages_visited: attrs[:pages_visited] || []
      },
      company_profile_id: attrs[:company_profile_id]
    }
  end

  @doc """
  Generate a company profile.
  """
  def build_company(attrs \\ %{}) do
    domain = attrs[:domain] || "example-#{random_string(6)}.com"
    company_id = attrs[:company_id] || CompanyProfile.generate_company_id(domain)

    %CompanyProfile{
      id: attrs[:id] || Ecto.UUID.generate(),
      company_id: company_id,
      domain: domain,
      domains: attrs[:domains] || [domain],
      name: attrs[:name] || "Test Company #{random_string(4)}",
      industry: attrs[:industry] || "technology",
      employee_count: attrs[:employee_count] || 100,
      employee_range: attrs[:employee_range],
      revenue_range: attrs[:revenue_range] || "$10M-$50M",
      technologies: attrs[:technologies] || ["elixir", "phoenix"],
      technology_categories: attrs[:technology_categories] || ["backend"],
      is_b2b: attrs[:is_b2b] || true,
      is_b2c: attrs[:is_b2c] || false,
      lead_score: attrs[:lead_score] || 0.5,
      confidence_score: attrs[:confidence_score] || 0.8,
      metadata: attrs[:metadata] || %{
        first_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        last_seen: DateTime.utc_now() |> DateTime.truncate(:second),
        total_sessions: 1
      }
    }
  end

  @doc """
  Generate compliance consent.
  """
  def build_consent(attrs \\ %{}) do
    %ComplianceConsent{
      visitor_fingerprint: attrs[:visitor_fingerprint] || "fp_" <> random_string(16),
      ip_address: attrs[:ip_address] || random_ip(),
      consent_analytics: attrs[:consent_analytics] || true,
      consent_marketing: attrs[:consent_marketing] || false,
      consent_personalization: attrs[:consent_personalization] || true,
      consent_essential: true,
      consent_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      consent_source: attrs[:consent_source] || :banner,
      geo_region: attrs[:geo_region] || "US"
    }
  end

  @doc """
  Generate a random IP address.
  """
  def random_ip do
    Enum.map(1..4, fn _ -> :rand.uniform(255) end)
    |> Enum.join(".")
  end

  @doc """
  Generate a random string.
  """
  def random_string(length) do
    :crypto.strong_rand_bytes(length)
    |> Base.encode16(case: :lower)
    |> binary_part(0, length)
  end

  @doc """
  Setup ETS tables for testing.
  """
  def setup_test_tables do
    tables = [
      :visitor_sessions,
      :visitor_company_profiles,
      :visitor_enrichment_cache,
      :visitor_rate_limits
    ]

    Enum.each(tables, fn table ->
      if :ets.whereis(table) != :undefined do
        :ets.delete_all_objects(table)
      else
        :ets.new(table, [:set, :public, :named_table])
      end
    end)

    :ok
  end

  @doc """
  Cleanup test tables.
  """
  def cleanup_test_tables do
    tables = [
      :visitor_sessions,
      :visitor_company_profiles,
      :visitor_enrichment_cache,
      :visitor_rate_limits
    ]

    Enum.each(tables, fn table ->
      if :ets.whereis(table) != :undefined do
        :ets.delete_all_objects(table)
      end
    end)

    :ok
  end

  @doc """
  Assert approximate equality for floats.
  """
  def assert_approx(actual, expected, delta \\ 0.01) do
    abs(actual - expected) < delta
  end

  @doc """
  Wait for async operations to complete.
  """
  def wait_for_async(timeout \\ 100) do
    Process.sleep(timeout)
  end
end
