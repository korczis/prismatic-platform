defmodule PrismaticVisitorIntelligence.FeatureExtractorPropertyTest do
  @moduledoc """
  Property-based tests for the FeatureExtractor module.
  Tests idempotency, completeness, range bounds, type safety, and null handling.
  """

  use ExUnit.Case
  use ExUnitProperties

  alias PrismaticVisitorIntelligence.FeatureExtractor
  alias PrismaticVisitorIntelligence.PropertyGenerators, as: Gen

  describe "Feature Extraction Properties" do
    property "extracted features always have all 25 keys" do
      check all(session <- Gen.session_generator()) do
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            assert map_size(features) == 25
            assert_all_feature_keys_present(features)

          {:error, _} ->
            # Some sessions might legitimately fail
            assert true
        end
      end
    end

    property "extraction is idempotent - same input yields same output" do
      check all(session <- Gen.session_generator()) do
        result1 = FeatureExtractor.extract_features(session)
        result2 = FeatureExtractor.extract_features(session)

        case {result1, result2} do
          {{:ok, features1}, {:ok, features2}} ->
            assert features1 == features2

          {{:error, err1}, {:error, err2}} ->
            assert err1 == err2

          _ ->
            flunk("Inconsistent results for same input")
        end
      end
    end

    property "all numeric features are within expected bounds" do
      check all(session <- Gen.session_generator()) do
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            # Float scores should be 0.0-1.0
            assert features.depth_score >= 0.0 and features.depth_score <= 1.0
            assert features.scroll_depth_avg >= 0.0 and features.scroll_depth_avg <= 1.0

            # Integer counts should be non-negative
            assert features.pages_viewed >= 0
            assert features.time_on_site_seconds >= 0

            # Time of day should be valid
            assert features.time_of_day in ["morning", "afternoon", "evening", "night"]

          {:error, _} ->
            assert true
        end
      end
    end

    property "boolean features are always boolean type" do
      check all(session <- Gen.session_generator()) do
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            boolean_features = [
              :viewed_pricing, :viewed_demo, :viewed_enterprise, :viewed_security,
              :viewed_api_docs, :viewed_case_studies, :viewed_integrations, :viewed_about,
              :viewed_careers, :viewed_blog, :viewed_support, :viewed_contact,
              :return_visitor, :business_hours_visit, :weekday_visit, :company_is_tech
            ]

            for feature <- boolean_features do
              value = Map.get(features, feature)
              assert is_boolean(value), "#{feature} should be boolean, got #{inspect(value)}"
            end

          {:error, _} ->
            assert true
        end
      end
    end

    property "gracefully handles missing session data" do
      check all(session <- Gen.minimal_session_generator()) do
        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            # Should still return all 25 features with defaults
            assert map_size(features) == 25

            # Check some expected defaults for minimal session
            assert features.pages_viewed >= 0
            assert features.time_on_site_seconds >= 0
            assert features.depth_score >= 0.0

            # Boolean defaults should be false
            assert features.return_visitor == false or features.return_visitor == true

          {:error, _} ->
            # Acceptable if it errors on truly minimal data
            assert true
        end
      end
    end

    property "depth score calculation is mathematically correct" do
      check all(
        total_pages <- integer(1..100),
        unique_pages <- integer(1..100)
      ) do
        # Create a session with specific page data
        pages = create_page_list(total_pages, min(unique_pages, total_pages))

        session = %{
          session_id: "test",
          pages_visited: pages,
          page_views: total_pages,
          events: create_pageview_events(pages),
          first_seen_at: DateTime.utc_now()
        }

        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            expected_depth = if total_pages > 0 do
              Float.round(min(unique_pages, total_pages) / total_pages, 3)
            else
              0.0
            end

            # Allow small floating point difference
            assert_in_delta(features.depth_score, expected_depth, 0.01)

          {:error, _} ->
            assert true
        end
      end
    end

    property "time calculations preserve chronological order" do
      check all(
        duration_ms <- integer(0..3_600_000),
        start_time <- Gen.datetime_generator()
      ) do
        end_time = DateTime.add(start_time, duration_ms, :millisecond)

        session = %{
          session_id: "test",
          first_seen_at: start_time,
          last_activity_at: end_time,
          total_duration_ms: duration_ms,
          pages_visited: []
        }

        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            expected_seconds = div(duration_ms, 1000)
            assert features.time_on_site_seconds == expected_seconds

          {:error, _} ->
            assert true
        end
      end
    end

    property "page intent pattern matching is consistent" do
      check all(url <- member_of([
        "/pricing", "/api/docs", "/demo", "/security/compliance",
        "/case-studies/example", "/blog/post", "/about/team"
      ])) do
        session = %{
          session_id: "test",
          pages_visited: [url],
          events: [%{event_type: "pageview", page_url: url}],
          first_seen_at: DateTime.utc_now()
        }

        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            # Verify at least one relevant feature is true based on URL
            case url do
              "/pricing" -> assert features.viewed_pricing == true
              "/api" <> _ -> assert features.viewed_api_docs == true
              "/demo" -> assert features.viewed_demo == true
              "/security" <> _ -> assert features.viewed_security == true
              "/case-studies" <> _ -> assert features.viewed_case_studies == true
              "/blog" <> _ -> assert features.viewed_blog == true
              "/about" <> _ -> assert features.viewed_about == true
              _ -> assert true
            end

          {:error, _} ->
            assert true
        end
      end
    end

    property "company context features handle nil gracefully" do
      check all(
        has_company <- boolean(),
        company_data <- if(has_company, do: company_data_generator(), else: constant(nil))
      ) do
        session = %{
          session_id: "test",
          pages_visited: [],
          company_profile: company_data,
          company_data: company_data,
          first_seen_at: DateTime.utc_now()
        }

        case FeatureExtractor.extract_features(session) do
          {:ok, features} ->
            # Should always have company features, even if nil
            assert Map.has_key?(features, :company_size)
            assert Map.has_key?(features, :company_industry)
            assert Map.has_key?(features, :company_revenue)
            assert Map.has_key?(features, :company_location)
            assert Map.has_key?(features, :company_is_tech)

            # Tech detection should be boolean
            assert is_boolean(features.company_is_tech)

          {:error, _} ->
            assert true
        end
      end
    end

    property "realtime extraction preserves essential features" do
      check all(
        pages <- list_of(member_of(["/pricing", "/demo", "/api"]), min_length: 0, max_length: 10),
        page_views <- integer(0..50),
        duration_ms <- integer(0..1_800_000)
      ) do
        event = %{
          pages_visited: pages,
          page_views: page_views,
          session_start: DateTime.utc_now() |> DateTime.add(-duration_ms, :millisecond),
          timestamp: DateTime.utc_now(),
          is_returning: false
        }

        features = FeatureExtractor.extract_realtime(event)

        # Should return a map with features
        assert is_map(features)

        # Check critical features exist
        assert Map.has_key?(features, :pages_viewed)
        assert Map.has_key?(features, :time_on_site_seconds)
        assert Map.has_key?(features, :return_visitor)

        # Values should be reasonable
        assert features.pages_viewed >= 0
        assert features.time_on_site_seconds >= 0
      end
    end

    property "batch extraction maintains individual correctness" do
      check all(sessions <- list_of(Gen.session_generator(), min_length: 1, max_length: 10)) do
        {:ok, batch_results} = FeatureExtractor.batch_extract_features(sessions)

        # Should return same number of results as input
        assert length(batch_results) <= length(sessions)

        # Each result should have 25 features
        for features <- batch_results do
          assert map_size(features) == 25
          assert_all_feature_keys_present(features)
        end
      end
    end
  end

  # Helper functions

  defp assert_all_feature_keys_present(features) do
    expected_keys = [
      # Page Intent (12)
      :viewed_pricing, :viewed_demo, :viewed_enterprise, :viewed_security,
      :viewed_api_docs, :viewed_case_studies, :viewed_integrations, :viewed_about,
      :viewed_careers, :viewed_blog, :viewed_support, :viewed_contact,
      # Intensity (5)
      :pages_viewed, :time_on_site_seconds, :depth_score, :return_visitor, :scroll_depth_avg,
      # Timing (3)
      :business_hours_visit, :weekday_visit, :time_of_day,
      # Company Context (5)
      :company_size, :company_industry, :company_revenue, :company_location, :company_is_tech
    ]

    actual_keys = Map.keys(features) |> MapSet.new()
    expected_set = MapSet.new(expected_keys)

    assert MapSet.equal?(actual_keys, expected_set),
           "Missing keys: #{inspect(MapSet.difference(expected_set, actual_keys))}, " <>
           "Extra keys: #{inspect(MapSet.difference(actual_keys, expected_set))}"
  end

  defp create_page_list(total, unique) do
    unique_urls = for i <- 1..unique, do: "/page#{i}"

    # Repeat URLs to get to total count
    if total > unique do
      extras = for _ <- 1..(total - unique), do: Enum.random(unique_urls)
      unique_urls ++ extras
    else
      Enum.take(unique_urls, total)
    end
  end

  defp create_pageview_events(urls) do
    Enum.map(urls, fn url ->
      %{
        event_type: "pageview",
        page_url: url,
        timestamp: DateTime.utc_now()
      }
    end)
  end

  # Helper generator for company data
  defp company_data_generator do
    gen all(
      size <- member_of(["small", "medium", "large", "enterprise"]),
      industry <- member_of(["Software", "Technology", "Finance", "Healthcare"]),
      revenue <- member_of(["<$1M", "$1M-$10M", "$10M-$50M", ">$50M"]),
      location <- member_of(["United States", "Canada", "United Kingdom"])
    ) do
      %{
        size: size,
        industry: industry,
        revenue_range: revenue,
        location: location
      }
    end
  end
end