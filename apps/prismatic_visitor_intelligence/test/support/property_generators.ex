defmodule PrismaticVisitorIntelligence.PropertyGenerators do
  @moduledoc """
  Property-based testing generators for Visitor Intelligence algorithms.
  Provides comprehensive generators for sessions, features, roles, and candidates.
  """

  use ExUnitProperties

  # Page URLs commonly visited
  @page_urls [
    "/pricing",
    "/plans",
    "/demo",
    "/trial",
    "/enterprise",
    "/solutions",
    "/security",
    "/compliance",
    "/api/docs",
    "/documentation",
    "/case-studies",
    "/customers",
    "/integrations",
    "/about",
    "/team",
    "/careers",
    "/blog",
    "/articles",
    "/support",
    "/contact",
    "/sales",
    "/features",
    "/products",
    "/",
    "/terms",
    "/privacy"
  ]

  @company_sizes ["small", "medium", "large", "enterprise", "10-50", "50-200", "200-1000", "1000-5000", "5000+"]
  @industries ["Software", "Technology", "Finance", "Healthcare", "Retail", "Manufacturing", "Education", "Media", "Real Estate"]
  @revenue_ranges ["<$1M", "$1M-$10M", "$10M-$50M", "$50M-$100M", "$100M-$500M", "$500M-$1B", ">$1B"]
  @locations ["United States", "Canada", "United Kingdom", "Germany", "France", "Australia", "Japan", "India"]
  @timezones ["America/New_York", "America/Los_Angeles", "Europe/London", "Europe/Paris", "Asia/Tokyo", "Australia/Sydney"]

  @doc """
  Generates a valid visitor session with realistic data.
  """
  def session_generator do
    gen all(
          session_id <- string(:alphanumeric, min_length: 10, max_length: 20),
          pages_visited <- list_of(member_of(@page_urls), min_length: 1, max_length: 30),
          page_views <- integer(1..100),
          total_duration_ms <- integer(1000..3600000), # 1 second to 1 hour
          visit_count <- integer(1..10),
          is_returning <- boolean(),
          company_size <- member_of(@company_sizes),
          company_industry <- member_of(@industries),
          company_revenue <- member_of(@revenue_ranges),
          company_location <- member_of(@locations),
          timezone <- member_of(@timezones),
          timestamp <- datetime_generator(),
          events <- list_of(event_generator(), min_length: 0, max_length: 50)
        ) do
      %{
        session_id: session_id,
        pages_visited: pages_visited,
        page_views: page_views,
        total_duration_ms: total_duration_ms,
        visit_count: visit_count,
        is_returning: is_returning,
        first_seen_at: timestamp,
        last_activity_at: DateTime.add(timestamp, total_duration_ms, :millisecond),
        timezone: timezone,
        company_profile: %{
          size: company_size,
          industry: company_industry,
          revenue_range: company_revenue,
          location: company_location,
          timezone: timezone
        },
        company_data: %{
          "size" => company_size,
          "industry" => company_industry,
          "revenue" => company_revenue,
          "location" => company_location
        },
        events: events,
        metadata: %{
          "visit_count" => visit_count
        }
      }
    end
  end

  @doc """
  Generates a minimal session for edge case testing.
  """
  def minimal_session_generator do
    gen all(session_id <- string(:alphanumeric, min_length: 10)) do
      %{
        session_id: session_id,
        pages_visited: [],
        page_views: 0,
        total_duration_ms: 0,
        first_seen_at: DateTime.utc_now()
      }
    end
  end

  @doc """
  Generates event data for sessions.
  """
  def event_generator do
    gen all(
          event_type <- member_of(["pageview", "scroll", "click", "form_submit"]),
          page_url <- member_of(@page_urls),
          scroll_depth <- integer(0..100),
          timestamp <- datetime_generator()
        ) do
      event_data = case event_type do
        "scroll" -> %{"scroll_depth" => scroll_depth}
        _ -> %{}
      end

      %{
        event_type: event_type,
        page_url: page_url,
        event_data: event_data,
        timestamp: timestamp
      }
    end
  end

  @doc """
  Generates a complete feature map with all 25 features.
  """
  def features_generator do
    gen all(
          # Page Intent Features (12)
          viewed_pricing <- boolean(),
          viewed_demo <- boolean(),
          viewed_enterprise <- boolean(),
          viewed_security <- boolean(),
          viewed_api_docs <- boolean(),
          viewed_case_studies <- boolean(),
          viewed_integrations <- boolean(),
          viewed_about <- boolean(),
          viewed_careers <- boolean(),
          viewed_blog <- boolean(),
          viewed_support <- boolean(),
          viewed_contact <- boolean(),
          # Intensity Features (5)
          pages_viewed <- integer(0..100),
          time_on_site_seconds <- integer(0..7200), # up to 2 hours
          depth_score <- float(min: 0.0, max: 1.0),
          return_visitor <- boolean(),
          scroll_depth_avg <- float(min: 0.0, max: 1.0),
          # Timing Features (3)
          business_hours_visit <- boolean(),
          weekday_visit <- boolean(),
          time_of_day <- member_of(["morning", "afternoon", "evening", "night"]),
          # Company Context Features (5)
          company_size <- one_of([constant(nil), member_of(@company_sizes)]),
          company_industry <- one_of([constant(nil), member_of(@industries)]),
          company_revenue <- one_of([constant(nil), member_of(@revenue_ranges)]),
          company_location <- one_of([constant(nil), member_of(@locations)]),
          company_is_tech <- boolean()
        ) do
      %{
        # Page Intent
        viewed_pricing: viewed_pricing,
        viewed_demo: viewed_demo,
        viewed_enterprise: viewed_enterprise,
        viewed_security: viewed_security,
        viewed_api_docs: viewed_api_docs,
        viewed_case_studies: viewed_case_studies,
        viewed_integrations: viewed_integrations,
        viewed_about: viewed_about,
        viewed_careers: viewed_careers,
        viewed_blog: viewed_blog,
        viewed_support: viewed_support,
        viewed_contact: viewed_contact,
        # Intensity
        pages_viewed: pages_viewed,
        time_on_site_seconds: time_on_site_seconds,
        depth_score: Float.round(depth_score, 3),
        return_visitor: return_visitor,
        scroll_depth_avg: Float.round(scroll_depth_avg, 3),
        # Timing
        business_hours_visit: business_hours_visit,
        weekday_visit: weekday_visit,
        time_of_day: time_of_day,
        # Company Context
        company_size: company_size,
        company_industry: company_industry,
        company_revenue: company_revenue,
        company_location: company_location,
        company_is_tech: company_is_tech
      }
    end
  end

  @doc """
  Generates partial feature maps for testing robustness.
  """
  def partial_features_generator do
    gen all(features <- features_generator()) do
      # Randomly remove 0-10 features
      keys_to_remove = Enum.take_random(Map.keys(features), :rand.uniform(10))
      Map.drop(features, keys_to_remove)
    end
  end

  @doc """
  Generates role inference results.
  """
  def roles_generator do
    gen all(
          num_roles <- integer(0..5),
          roles <- list_of(role_generator(), length: num_roles)
        ) do
      roles
      |> Enum.uniq_by(& &1.role)
      |> Enum.sort_by(& &1.confidence, :desc)
    end
  end

  @doc """
  Generates a single role inference result.
  """
  def role_generator do
    gen all(
          role <- member_of([:sales_leadership, :marketing_leadership, :technical_leadership, :procurement, :c_suite]),
          confidence <- float(min: 0.0, max: 1.0),
          evidence_count <- integer(0..10)
        ) do
      evidence = generate_evidence_for_role(role, evidence_count)

      role_key = case role do
        :sales_leadership -> "sales_leadership"
        :marketing_leadership -> "cmo_vp_marketing"
        :technical_leadership -> "cto_vp_engineering"
        :procurement -> "procurement_specialist"
        :c_suite -> "ceo_president"
      end

      %{
        role: role,
        role_key: role_key,
        confidence: Float.round(confidence, 2),
        evidence: evidence
      }
    end
  end

  @doc """
  Generates candidate data for scoring.
  """
  def candidates_generator do
    gen all(
          num_candidates <- integer(1..20),
          candidates <- list_of(candidate_generator(), length: num_candidates)
        ) do
      candidates
    end
  end

  @doc """
  Generates a single candidate.
  """
  def candidate_generator do
    titles = [
      "CEO", "CTO", "CFO", "CMO", "COO",
      "VP Sales", "VP Engineering", "VP Marketing", "VP Finance",
      "Director of Sales", "Director of Engineering", "Director of Marketing",
      "Sales Manager", "Engineering Manager", "Product Manager",
      "Senior Software Engineer", "Software Engineer", "Junior Developer",
      "Account Executive", "Sales Representative", "Business Development Representative",
      "Procurement Manager", "Supply Chain Manager", "Purchasing Agent"
    ]

    gen all(
          id <- positive_integer(),
          name <- string(:alphanumeric, min_length: 5, max_length: 30),
          email <- email_generator(),
          title <- member_of(titles),
          confidence <- float(min: 0.0, max: 1.0),
          is_current <- boolean(),
          months_since_left <- integer(0..36)
        ) do
      metadata = if is_current do
        %{"is_current_role" => true}
      else
        %{
          "is_current_role" => false,
          "employment_end_date" => DateTime.utc_now() |> DateTime.add(-months_since_left * 30, :day) |> DateTime.to_iso8601()
        }
      end

      %{
        id: id,
        name: name,
        email: email,
        title: title,
        confidence: Float.round(confidence, 2),
        source_provider: Enum.random(["clearbit", "apollo", "hunter", "pdl"]),
        metadata: metadata
      }
    end
  end

  @doc """
  Generates email addresses.
  """
  def email_generator do
    gen all(
          username <- string(:alphanumeric, min_length: 3, max_length: 15),
          domain <- member_of(["example.com", "test.com", "company.io", "corp.net", "business.org"])
        ) do
      "#{username}@#{domain}"
    end
  end

  @doc """
  Generates datetime values.
  """
  def datetime_generator do
    gen all(
          days_ago <- integer(0..365),
          hour <- integer(0..23),
          minute <- integer(0..59)
        ) do
      DateTime.utc_now()
      |> DateTime.add(-days_ago, :day)
      |> Map.put(:hour, hour)
      |> Map.put(:minute, minute)
      |> DateTime.truncate(:second)
    end
  end

  @doc """
  Generates match scores in valid range.
  """
  def match_score_generator do
    float(min: 0.0, max: 1.0)
  end

  # Helper functions

  defp generate_evidence_for_role(:sales_leadership, count) do
    evidence_pool = [
      "Viewed pricing page",
      "Viewed demo",
      "Viewed case studies",
      "Extended session (>5 min)",
      "Business hours visit",
      "Return visitor"
    ]
    Enum.take_random(evidence_pool, min(count, length(evidence_pool)))
  end

  defp generate_evidence_for_role(:marketing_leadership, count) do
    evidence_pool = [
      "Viewed blog content",
      "Viewed resources",
      "Viewed case studies",
      "Social media referral",
      "Campaign tracking present",
      "Downloaded content"
    ]
    Enum.take_random(evidence_pool, min(count, length(evidence_pool)))
  end

  defp generate_evidence_for_role(:technical_leadership, count) do
    evidence_pool = [
      "Viewed API documentation",
      "Viewed security info",
      "Deep technical exploration",
      "Viewed integrations",
      "Viewed technical specs",
      "Used developer tools"
    ]
    Enum.take_random(evidence_pool, min(count, length(evidence_pool)))
  end

  defp generate_evidence_for_role(:procurement, count) do
    evidence_pool = [
      "Viewed pricing page",
      "Viewed enterprise info",
      "Viewed security info",
      "Viewed compliance docs",
      "Viewed terms & conditions",
      "Large company (>200 employees)"
    ]
    Enum.take_random(evidence_pool, min(count, length(evidence_pool)))
  end

  defp generate_evidence_for_role(:c_suite, count) do
    evidence_pool = [
      "Viewed about page",
      "Viewed investor info",
      "Viewed leadership team",
      "Viewed strategy content",
      "Brief strategic review",
      "Business hours visit"
    ]
    Enum.take_random(evidence_pool, min(count, length(evidence_pool)))
  end

  defp generate_evidence_for_role(_, _), do: []
end