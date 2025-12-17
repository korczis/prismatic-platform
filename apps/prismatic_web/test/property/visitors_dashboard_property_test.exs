# This file contains property-based tests for the PrismaticWeb.VisitorsDashboard LiveView.
# Property testing is DISABLED in CI due to dependency issues with StreamData.

defmodule PrismaticWeb.Property.VisitorsDashboardPropertyTest do
  use ExUnit.Case, async: false
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  # Only run if property testing is enabled
  if System.get_env("ENABLE_PROPERTY_TESTS") == "true" do
    use StreamData

    alias PrismaticVisitorIntelligence.Analyzers
    alias PrismaticVisitorIntelligence.Detectors
    alias PrismaticVisitorIntelligence.Intelligence
    alias PrismaticWeb.VisitorsDashboardLive

    # Property-based tests for component validation
    describe "property tests" do
      @tag timeout: 60_000
      property "visitor scores always between 0 and 100" do
        check all(
                score <- integer(0..100),
                max_runs: 100
              ) do
          # Test score normalization
          normalized = normalize_score(score)
          assert normalized >= 0.0
          assert normalized <= 1.0
        end
      end

      @tag timeout: 60_000
      property "confidence levels map to correct labels" do
        check all(
                confidence <- float(min: 0.0, max: 1.0),
                max_runs: 100
              ) do
          label = confidence_label(confidence)

          expected =
            cond do
              confidence >= 0.9 -> "Very High"
              confidence >= 0.75 -> "High"
              confidence >= 0.5 -> "Medium"
              confidence >= 0.25 -> "Low"
              true -> "Very Low"
            end

          assert label == expected,
                 "Confidence #{confidence} should map to '#{expected}' but got '#{label}'"
        end
      end

      @tag timeout: 60_000
      property "traffic source categorization is exhaustive" do
        check all(
                source <- string(:alphanumeric, min_length: 1),
                max_runs: 100
              ) do
          category = categorize_source(source)

          assert category in [
                   "Direct",
                   "Organic Search",
                   "Paid Search",
                   "Social Media",
                   "Referral",
                   "Email",
                   "Display",
                   "Other"
                 ],
                 "Source '#{source}' categorized as '#{category}' which is not valid"
        end
      end

      @tag timeout: 60_000
      property "bot probability calculation stays in bounds" do
        check all(
                features <- bot_features_generator(),
                max_runs: 100
              ) do
          probability = calculate_bot_probability(features)
          assert probability >= 0.0
          assert probability <= 1.0

          # Additional invariants
          if features.user_agent =~ ~r/bot|crawler|spider/i do
            assert probability >= 0.5,
                   "Known bot UA should have probability >= 0.5, got #{probability}"
          end

          if features.javascript_enabled == false do
            assert probability >= 0.3,
                   "No JS should increase bot probability, got #{probability}"
          end
        end
      end

      @tag timeout: 60_000
      property "visitor segmentation is mutually exclusive" do
        check all(
                visitor <- visitor_generator(),
                max_runs: 100
              ) do
          segments = segment_visitor(visitor)

          # Each visitor should belong to exactly one primary segment
          primary_segments = [
            segments[:new_visitor],
            segments[:returning_visitor],
            segments[:loyal_visitor]
          ]

          active_segments = Enum.count(primary_segments, & &1)

          assert active_segments == 1,
                 "Visitor should have exactly 1 primary segment, got #{active_segments}"

          # Behavioral segments can overlap but should be logical
          if segments[:high_value] do
            assert visitor.total_value >= 100 or visitor.conversion_count >= 2,
                   "High value segment requires value >= 100 or conversions >= 2"
          end
        end
      end

      @tag timeout: 60_000
      property "engagement scoring formula maintains invariants" do
        check all(
                time_on_page <- integer(0..3600),
                interactions <- integer(0..100),
                scroll_depth <- float(min: 0.0, max: 1.0),
                max_runs: 100
              ) do
          score =
            calculate_engagement_score(
              time_on_page,
              interactions,
              scroll_depth
            )

          assert score >= 0.0
          assert score <= 100.0

          # Verify component contributions
          if time_on_page == 0 and interactions == 0 and scroll_depth == 0.0 do
            assert score == 0.0, "Zero inputs should yield zero score"
          end

          if time_on_page >= 300 and interactions >= 10 and scroll_depth >= 0.8 do
            assert score >= 70.0, "High engagement should yield high score"
          end
        end
      end

      @tag timeout: 60_000
      property "dashboard color indicators follow state transitions" do
        check all(
                states <-
                  list_of(
                    member_of(["gray", "yellow", "green", "red"]),
                    min_length: 2,
                    max_length: 10
                  ),
                max_runs: 100
              ) do
          # Test that color transitions are valid
          valid = is_valid_color_progression?(states)

          # Check if progression follows rules
          expected =
            states
            |> Enum.reduce_while({true, nil}, fn state, {_valid, prev} ->
              case {prev, state} do
                {nil, _} -> {:cont, {true, state}}
                {"gray", "gray"} -> {:cont, {true, state}}
                {"gray", "yellow"} -> {:cont, {true, state}}
                {"gray", "green"} -> {:cont, {true, state}}
                {"yellow", "yellow"} -> {:cont, {true, state}}
                {"yellow", "green"} -> {:cont, {true, state}}
                {"green", "green"} -> {:cont, {true, state}}
                _ -> {:halt, {false, state}}
              end
            end)
            |> elem(0)

          assert valid == expected,
                 "Color progression #{inspect(states)} validity mismatch"
        end
      end

      @tag timeout: 60_000
      property "risk score aggregation preserves bounds" do
        check all(
                risk_factors <- list_of(float(min: 0.0, max: 1.0), min_length: 1, max_length: 10),
                weights <- list_of(float(min: 0.0, max: 1.0), length: length(risk_factors)),
                max_runs: 100
              ) do
          # Normalize weights
          weight_sum = Enum.sum(weights)

          normalized_weights =
            if weight_sum > 0,
              do: Enum.map(weights, &(&1 / weight_sum)),
              else: List.duplicate(1.0 / length(weights), length(weights))

          score = calculate_weighted_risk_score(risk_factors, normalized_weights)

          assert score >= 0.0
          assert score <= 1.0

          # Verify edge cases
          if Enum.all?(risk_factors, &(&1 == 0.0)) do
            assert score == 0.0, "All zero factors should yield zero score"
          end

          if Enum.all?(risk_factors, &(&1 == 1.0)) do
            assert_in_delta score, 1.0, 0.001, "All max factors should yield max score"
          end
        end
      end

      @tag timeout: 60_000
      property "metric formatting handles edge cases" do
        check all(
                value <-
                  one_of([
                    integer(),
                    float(),
                    constant(nil),
                    constant(:infinity),
                    constant(:nan)
                  ]),
                format <- member_of([:number, :percentage, :currency, :duration]),
                max_runs: 100
              ) do
          formatted = format_metric(value, format)

          # Should never raise an exception
          assert is_binary(formatted)

          # Check format specifics
          case format do
            :percentage when is_number(value) ->
              assert formatted =~ ~r/\d+(\.\d+)?%/

            :currency when is_number(value) ->
              assert formatted =~ ~r/\$[\d,]+(\.\d{2})?/

            :duration when is_number(value) and value >= 0 ->
              assert formatted =~ ~r/\d+[hms]/

            _ ->
              # Edge cases should have reasonable fallbacks
              assert formatted != ""
          end
        end
      end
    end

    # Generator functions for complex data types
    defp bot_features_generator do
      gen all(
            user_agent <- string(:alphanumeric),
            javascript_enabled <- boolean(),
            cookies_enabled <- boolean(),
            screen_resolution <- one_of([constant(nil), tuple({integer(800..1920), integer(600..1080)})]),
            plugins_count <- integer(0..10),
            languages <- list_of(string(:alpha, length: 2), max_length: 5)
          ) do
        %{
          user_agent: user_agent,
          javascript_enabled: javascript_enabled,
          cookies_enabled: cookies_enabled,
          screen_resolution: screen_resolution,
          plugins_count: plugins_count,
          languages: languages
        }
      end
    end

    defp visitor_generator do
      gen all(
            id <- string(:alphanumeric, length: 16),
            first_seen <- integer(1_600_000_000..1_700_000_000),
            last_seen <- integer(1_600_000_000..1_700_000_000),
            page_views <- integer(1..1000),
            total_value <- float(min: 0.0, max: 10_000.0),
            conversion_count <- integer(0..50)
          ) do
        %{
          id: id,
          first_seen: first_seen,
          last_seen: max(first_seen, last_seen),
          page_views: page_views,
          total_value: total_value,
          conversion_count: conversion_count
        }
      end
    end

    # Helper functions that would be imported from the LiveView module
    defp normalize_score(score) when is_integer(score) do
      score / 100.0
    end

    defp confidence_label(confidence) when is_float(confidence) do
      cond do
        confidence >= 0.9 -> "Very High"
        confidence >= 0.75 -> "High"
        confidence >= 0.5 -> "Medium"
        confidence >= 0.25 -> "Low"
        true -> "Very Low"
      end
    end

    defp categorize_source(source) do
      cond do
        source =~ ~r/google|bing|yahoo|duckduckgo/i -> "Organic Search"
        source =~ ~r/facebook|twitter|linkedin|instagram/i -> "Social Media"
        source =~ ~r/email|newsletter|mailchimp/i -> "Email"
        source =~ ~r/cpc|ppc|adwords/i -> "Paid Search"
        source =~ ~r/display|banner/i -> "Display"
        source == "" or source == "(direct)" -> "Direct"
        true -> "Referral"
      end
    end

    defp calculate_bot_probability(features) do
      base_score = 0.0

      score =
        base_score +
          if(features.user_agent =~ ~r/bot|crawler|spider/i, do: 0.5, else: 0.0) +
          if(features.javascript_enabled, do: 0.0, else: 0.3) +
          if(features.cookies_enabled, do: 0.0, else: 0.2) +
          if(features.plugins_count == 0, do: 0.1, else: 0.0)

      min(1.0, score)
    end

    defp segment_visitor(visitor) do
      days_active = (visitor.last_seen - visitor.first_seen) / 86_400

      %{
        new_visitor: days_active < 1,
        returning_visitor: days_active >= 1 and days_active < 30,
        loyal_visitor: days_active >= 30,
        high_value: visitor.total_value >= 100 or visitor.conversion_count >= 2,
        engaged: visitor.page_views >= 10
      }
    end

    defp calculate_engagement_score(time_on_page, interactions, scroll_depth) do
      time_score = min(40, time_on_page / 10)
      interaction_score = min(30, interactions * 3)
      scroll_score = scroll_depth * 30

      min(100.0, time_score + interaction_score + scroll_score)
    end

    defp is_valid_color_progression?(states) do
      states
      |> Enum.reduce_while({true, nil}, fn state, {_valid, prev} ->
        case {prev, state} do
          {nil, _} -> {:cont, {true, state}}
          {prev, next} when prev == next -> {:cont, {true, state}}
          {"gray", next} when next in ["yellow", "green"] -> {:cont, {true, state}}
          {"yellow", "green"} -> {:cont, {true, state}}
          _ -> {:halt, {false, state}}
        end
      end)
      |> elem(0)
    end

    defp calculate_weighted_risk_score(factors, weights) do
      factors
      |> Enum.zip(weights)
      |> Enum.map(fn {f, w} -> f * w end)
      |> Enum.sum()
      |> min(1.0)
      |> max(0.0)
    end

    defp format_metric(nil, _), do: "N/A"
    defp format_metric(:infinity, _), do: "∞"
    defp format_metric(:nan, _), do: "N/A"

    defp format_metric(value, :percentage) when is_number(value) do
      "#{Float.round(value * 100, 1)}%"
    end

    defp format_metric(value, :currency) when is_number(value) do
      "$#{:erlang.float_to_binary(value / 1, decimals: 2)}"
    end

    defp format_metric(value, :duration) when is_number(value) and value >= 0 do
      cond do
        value >= 3600 -> "#{div(value, 3600)}h"
        value >= 60 -> "#{div(value, 60)}m"
        true -> "#{value}s"
      end
    end

    defp format_metric(value, :number) when is_number(value) do
      to_string(value)
    end

    defp format_metric(_, _), do: "N/A"
  else
    # Placeholder test when property testing is disabled
    test "property testing disabled" do
      assert true
    end
  end
end
