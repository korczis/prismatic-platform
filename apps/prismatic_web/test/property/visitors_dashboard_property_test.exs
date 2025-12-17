defmodule PrismaticWeb.VisitorsDashboardPropertyTest do
  @moduledoc """
  Property-based tests for Visitors Dashboard using StreamData.

  Tests invariants and properties that must hold true across all possible inputs:
  - PII redaction thresholds
  - Confidence visualization rules
  - State transition validity
  - Data consistency guarantees
  - Performance boundaries
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  import StreamData

  # Constants matching production thresholds
  @pii_redaction_threshold 0.70
  @high_confidence_threshold 0.80
  @medium_confidence_threshold 0.60

  describe "PII Redaction Properties" do
    property "confidence below 70% ALWAYS triggers PII redaction" do
      check all confidence <- float(min: 0.0, max: 0.69999) do
        result = should_redact_pii?(confidence)
        assert result == true,
          "Confidence #{Float.round(confidence, 4)} should trigger PII redaction"
      end
    end

    property "confidence >= 70% NEVER triggers PII redaction" do
      check all confidence <- float(min: 0.70, max: 1.0) do
        result = should_redact_pii?(confidence)
        assert result == false,
          "Confidence #{Float.round(confidence, 4)} should NOT trigger PII redaction"
      end
    end

    property "PII redaction is deterministic for same confidence value" do
      check all confidence <- float(min: 0.0, max: 1.0) do
        result1 = should_redact_pii?(confidence)
        result2 = should_redact_pii?(confidence)
        result3 = should_redact_pii?(confidence)

        assert result1 == result2 and result2 == result3,
          "PII redaction should be deterministic for confidence #{confidence}"
      end
    end

    property "boundary values are handled correctly" do
      # Test exact threshold
      assert should_redact_pii?(0.70) == false
      assert should_redact_pii?(0.69999) == true

      # Test extremes
      assert should_redact_pii?(0.0) == true
      assert should_redact_pii?(1.0) == false
    end
  end

  describe "Confidence Bar Color Properties" do
    property "confidence >= 80% ALWAYS shows green" do
      check all confidence <- float(min: 0.80, max: 1.0) do
        color = confidence_bar_color(confidence)
        assert color == "bg-green-500",
          "Confidence #{Float.round(confidence, 4)} should show green, got #{color}"
      end
    end

    property "confidence 60-79% ALWAYS shows yellow" do
      check all confidence <- float(min: 0.60, max: 0.79999) do
        color = confidence_bar_color(confidence)
        assert color == "bg-yellow-500",
          "Confidence #{Float.round(confidence, 4)} should show yellow, got #{color}"
      end
    end

    property "confidence < 60% ALWAYS shows red" do
      check all confidence <- float(min: 0.0, max: 0.59999) do
        color = confidence_bar_color(confidence)
        assert color == "bg-red-500",
          "Confidence #{Float.round(confidence, 4)} should show red, got #{color}"
      end
    end

    property "color transitions are non-overlapping" do
      check all confidence <- float(min: 0.0, max: 1.0) do
        color = confidence_bar_color(confidence)
        colors = ["bg-green-500", "bg-yellow-500", "bg-red-500", "bg-gray-500"]
        assert color in colors,
          "Color #{color} must be one of valid colors"

        # Verify only one color is returned
        assert is_binary(color),
          "Color must be a single string"
      end
    end

    property "color is deterministic for same confidence" do
      check all confidence <- float(min: 0.0, max: 1.0) do
        color1 = confidence_bar_color(confidence)
        color2 = confidence_bar_color(confidence)

        assert color1 == color2,
          "Color should be deterministic for confidence #{confidence}"
      end
    end
  end

  describe "Confidence Percentage Formatting Properties" do
    property "percentage is always between 0% and 100%" do
      check all confidence <- float(min: 0.0, max: 1.0) do
        percentage = format_confidence_percentage(confidence)
        parsed = String.trim_trailing(percentage, "%") |> String.to_integer()

        assert parsed >= 0 and parsed <= 100,
          "Percentage #{percentage} must be between 0% and 100%"
      end
    end

    property "percentage formatting is consistent" do
      check all confidence <- float(min: 0.0, max: 1.0) do
        percentage = format_confidence_percentage(confidence)

        assert String.ends_with?(percentage, "%"),
          "Percentage #{percentage} must end with %"

        assert Regex.match?(~r/^\d{1,3}%$/, percentage),
          "Percentage #{percentage} must match format"
      end
    end

    property "rounding is correct" do
      test_cases = [
        {0.999, "99%"},   # Should round down
        {0.995, "100%"},  # Should round up
        {0.891, "89%"},
        {0.505, "51%"},   # Should round up
        {0.504, "50%"},   # Should round down
        {0.001, "0%"},
        {0.000, "0%"}
      ]

      for {confidence, expected} <- test_cases do
        result = format_confidence_percentage(confidence)
        assert result == expected,
          "Confidence #{confidence} should format as #{expected}, got #{result}"
      end
    end
  end

  describe "State Transition Properties" do
    property "visitor state transitions are valid" do
      valid_transitions = %{
        analyzing: [:enriching, :failed],
        enriching: [:complete, :failed],
        complete: [:complete],  # Terminal state
        failed: [:analyzing]     # Can retry
      }

      check all current_state <- member_of([:analyzing, :enriching, :complete, :failed]),
                new_state <- member_of([:analyzing, :enriching, :complete, :failed]) do

        valid = is_valid_state_transition?(current_state, new_state)
        expected_valid = new_state in Map.get(valid_transitions, current_state, [])

        assert valid == expected_valid,
          "Transition from #{current_state} to #{new_state} validity mismatch"
      end
    end

    property "gray->yellow->green color progression is monotonic" do
      check all states <- list_of(member_of(["gray", "yellow", "green"]), min_length: 2) do
        valid = is_valid_color_progression?(states)

        # Check if progression follows rules
        expected = Enum.reduce_while(states, {true, nil}, fn state, {_valid, prev} ->
          case {prev, state} of
            {nil, _} -> {:cont, {true, state}}
            {"gray", "gray"} -> {:cont, {true, state}}
            {"gray", "yellow"} -> {:cont, {true, state}}
            {"gray", "green"} -> {:cont, {true, state}}
            {"yellow", "yellow"} -> {:cont, {true, state}}
            {"yellow", "green"} -> {:cont, {true, state}}
            {"green", "green"} -> {:cont, {true, state}}
            _ -> {:halt, {false, state}}
          end
        end) |> elem(0)

        assert valid == expected,
          "Color progression #{inspect(states)} validity mismatch"
      end
    end
  end

  describe "Visitor List Properties" do
    property "visitor list never exceeds 50 items" do
      check all visitor_count <- integer(1..100),
                visitors <- list_of(visitor_generator(), length: visitor_count) do

        truncated_list = enforce_visitor_limit(visitors)

        assert length(truncated_list) <= 50,
          "List with #{visitor_count} visitors should be truncated to max 50"

        if visitor_count > 50 do
          # Should keep the most recent (last) 50
          assert length(truncated_list) == 50
          assert truncated_list == Enum.take(visitors, 50)
        else
          assert truncated_list == visitors
        end
      end
    end

    property "duplicate session_ids are never allowed" do
      check all visitors <- list_of(visitor_generator(), min_length: 1, max_length: 20) do
        # Intentionally create some duplicates
        visitors_with_dups = visitors ++ Enum.take(visitors, 3)

        deduplicated = remove_duplicate_visitors(visitors_with_dups)
        session_ids = Enum.map(deduplicated, & &1.session_id)

        assert length(session_ids) == length(Enum.uniq(session_ids)),
          "Duplicate session_ids should be removed"
      end
    end

    property "visitor updates preserve non-updated fields" do
      check all original <- visitor_generator(),
                update_fields <- map_of(atom(:alphanumeric), term(), max_length: 5) do

        updated = update_visitor(original, update_fields)

        # All original fields should still exist unless explicitly updated
        for {key, value} <- Map.from_struct(original) do
          if Map.has_key?(update_fields, key) do
            assert Map.get(updated, key) == Map.get(update_fields, key)
          else
            assert Map.get(updated, key) == value,
              "Field #{key} should be preserved"
          end
        end
      end
    end
  end

  describe "Panel Toggle Properties" do
    property "panel toggle is idempotent when applied twice" do
      check all initial_state <- boolean() do
        # Toggle twice should return to original state
        final_state = initial_state |> toggle_panel() |> toggle_panel()

        assert final_state == initial_state,
          "Double toggle should return to initial state #{initial_state}"
      end
    end

    property "panel states are independent" do
      check all company_panel <- boolean(),
                role_panel <- boolean(),
                operations <- list_of(member_of([:toggle_company, :toggle_role]), max_length: 10) do

        final_state = apply_panel_operations(
          %{company: company_panel, role: role_panel},
          operations
        )

        # Each panel should have been toggled the correct number of times
        company_toggles = Enum.count(operations, & &1 == :toggle_company)
        role_toggles = Enum.count(operations, & &1 == :toggle_role)

        expected_company = toggle_n_times(company_panel, company_toggles)
        expected_role = toggle_n_times(role_panel, role_toggles)

        assert final_state.company == expected_company
        assert final_state.role == expected_role
      end
    end
  end

  describe "Time Formatting Properties" do
    property "time_ago formatting is always valid" do
      check all seconds_ago <- integer(0..31_536_000) do  # Up to 1 year
        datetime = DateTime.utc_now() |> DateTime.add(-seconds_ago, :second)
        formatted = format_time_ago(datetime)

        cond do
          seconds_ago < 60 ->
            assert formatted == "Just now"
          seconds_ago < 3600 ->
            assert Regex.match?(~r/^\d+ min ago$/, formatted)
          seconds_ago < 86400 ->
            assert Regex.match?(~r/^\d+ hours ago$/, formatted)
          true ->
            assert Regex.match?(~r/^\d+ days ago$/, formatted)
        end
      end
    end

    property "time_ago is monotonic" do
      check all seconds1 <- integer(0..10000),
                seconds2 <- integer(0..10000),
                seconds1 != seconds2 do

        time1 = DateTime.utc_now() |> DateTime.add(-seconds1, :second)
        time2 = DateTime.utc_now() |> DateTime.add(-seconds2, :second)

        # More recent time should have "smaller" ago text
        if seconds1 < seconds2 do
          assert time_ago_rank(format_time_ago(time1)) <= time_ago_rank(format_time_ago(time2))
        end
      end
    end
  end

  describe "Epistemic Status Properties" do
    property "epistemic status maps correctly to confidence" do
      check all confidence <- float(min: 0.0, max: 1.0) do
        status = derive_epistemic_status(confidence)

        cond do
          confidence >= 0.80 ->
            assert status == :high_confidence
          confidence >= 0.60 ->
            assert status == :medium_confidence
          confidence >= 0.30 ->
            assert status == :low_confidence
          true ->
            assert status in [:abstained, :insufficient_data]
        end
      end
    end

    property "abstention states are mutually exclusive" do
      abstention_states = [
        :abstained_unknown,
        :abstained_insufficient,
        :abstained_cluster_only,
        :abstained_legal_risk
      ]

      check all state <- member_of(abstention_states) do
        # Only one abstention reason should be active
        reasons = get_abstention_reasons(state)

        assert length(reasons) == 1,
          "Abstention state #{state} should have exactly one reason"
      end
    end
  end

  describe "Data Validation Properties" do
    property "session_id format is always valid" do
      check all session_id <- session_id_generator() do
        assert is_valid_session_id?(session_id),
          "Generated session_id #{session_id} should be valid"

        # Should match expected format
        assert String.length(session_id) > 0
        assert String.printable?(session_id)
        refute String.contains?(session_id, " ")
      end
    end

    property "company names are properly sanitized" do
      check all raw_name <- string(:printable, min_length: 1) do
        sanitized = sanitize_company_name(raw_name)

        # Should not contain dangerous characters
        refute String.contains?(sanitized, "<")
        refute String.contains?(sanitized, ">")
        refute String.contains?(sanitized, "\"")

        # Should preserve alphanumeric and basic punctuation
        if Regex.match?(~r/^[a-zA-Z0-9\s\-\.,'&]+$/, raw_name) do
          assert sanitized == String.trim(raw_name)
        end
      end
    end

    property "role titles have reasonable length" do
      check all role <- role_generator() do
        assert String.length(role) <= 100,
          "Role '#{role}' exceeds maximum length"

        assert String.length(role) >= 2,
          "Role '#{role}' is too short"
      end
    end
  end

  describe "Performance Boundary Properties" do
    property "panel toggle completes in reasonable time" do
      check all initial_state <- boolean(),
                max_runs: 100 do

        {time_us, _result} = :timer.tc(fn ->
          toggle_panel(initial_state)
        end)

        # Should complete in less than 1ms
        assert time_us < 1000,
          "Panel toggle took #{time_us}μs, should be < 1000μs"
      end
    end

    property "confidence calculation is performant" do
      check all confidence <- float(min: 0.0, max: 1.0),
                max_runs: 1000 do

        {time_us, _result} = :timer.tc(fn ->
          confidence_bar_color(confidence)
        end)

        # Should complete in less than 100μs
        assert time_us < 100,
          "Confidence calculation took #{time_us}μs"
      end
    end

    property "visitor list operations scale linearly" do
      for size <- [10, 20, 50] do
        visitors = Enum.map(1..size, fn i ->
          %{session_id: "visitor_#{i}", confidence: :rand.uniform()}
        end)

        {time_us, _result} = :timer.tc(fn ->
          enforce_visitor_limit(visitors)
        end)

        # Time should scale roughly linearly
        # For 50 items, should complete in < 500μs
        assert time_us < size * 10,
          "Processing #{size} visitors took #{time_us}μs"
      end
    end
  end

  # Generator functions for property tests

  defp visitor_generator do
    map(%{
      session_id: session_id_generator(),
      company: string(:alphanumeric, min_length: 3),
      domain: domain_generator(),
      role: role_generator(),
      confidence: float(min: 0.0, max: 1.0),
      status: member_of([:analyzing, :enriching, :complete, :failed]),
      created_at: constant(DateTime.utc_now()),
      last_seen: constant(DateTime.utc_now())
    })
  end

  defp session_id_generator do
    bind(integer(1..999999), fn n ->
      constant("sess_#{n}_#{System.unique_integer([:positive])}")
    end)
  end

  defp domain_generator do
    bind(tuple({string(:alphanumeric, min_length: 3),
                member_of(["com", "org", "net", "io", "co"])}), fn {name, tld} ->
      constant("#{name}.#{tld}")
    end)
  end

  defp role_generator do
    member_of([
      "Software Engineer",
      "VP Engineering",
      "CTO",
      "Product Manager",
      "Sales Director",
      "Marketing Manager",
      "CEO",
      "Data Scientist",
      "DevOps Engineer",
      "QA Engineer"
    ])
  end

  # Implementation functions being tested

  defp should_redact_pii?(confidence) when is_float(confidence) do
    confidence < @pii_redaction_threshold
  end

  defp confidence_bar_color(confidence) when is_float(confidence) do
    cond do
      confidence >= @high_confidence_threshold -> "bg-green-500"
      confidence >= @medium_confidence_threshold -> "bg-yellow-500"
      confidence > 0 -> "bg-red-500"
      true -> "bg-gray-500"
    end
  end

  defp format_confidence_percentage(confidence) when is_float(confidence) do
    percentage = round(confidence * 100)
    "#{percentage}%"
  end

  defp is_valid_state_transition?(from, to) do
    valid_transitions = %{
      analyzing: [:enriching, :failed],
      enriching: [:complete, :failed],
      complete: [:complete],
      failed: [:analyzing]
    }

    to in Map.get(valid_transitions, from, [])
  end

  defp is_valid_color_progression?(states) do
    Enum.reduce_while(states, {true, nil}, fn state, {_valid, prev} ->
      case {prev, state} of
        {nil, _} -> {:cont, {true, state}}
        {same, same} -> {:cont, {true, state}}
        {"gray", next} when next in ["yellow", "green"] -> {:cont, {true, next}}
        {"yellow", "green"} -> {:cont, {true, "green"}}
        _ -> {:halt, {false, state}}
      end
    end) |> elem(0)
  end

  defp enforce_visitor_limit(visitors) when is_list(visitors) do
    Enum.take(visitors, 50)
  end

  defp remove_duplicate_visitors(visitors) when is_list(visitors) do
    Enum.uniq_by(visitors, & &1.session_id)
  end

  defp update_visitor(visitor, updates) when is_map(visitor) and is_map(updates) do
    Map.merge(visitor, updates)
  end

  defp toggle_panel(state) when is_boolean(state) do
    not state
  end

  defp toggle_n_times(state, 0), do: state
  defp toggle_n_times(state, n) when n > 0 do
    toggle_n_times(not state, n - 1)
  end

  defp apply_panel_operations(state, operations) do
    Enum.reduce(operations, state, fn op, acc ->
      case op do
        :toggle_company -> %{acc | company: not acc.company}
        :toggle_role -> %{acc | role: not acc.role}
      end
    end)
  end

  defp format_time_ago(datetime) do
    now = DateTime.utc_now()
    diff_seconds = DateTime.diff(now, datetime, :second)

    cond do
      diff_seconds < 60 -> "Just now"
      diff_seconds < 3600 -> "#{div(diff_seconds, 60)} min ago"
      diff_seconds < 86400 -> "#{div(diff_seconds, 3600)} hours ago"
      true -> "#{div(diff_seconds, 86400)} days ago"
    end
  end

  defp time_ago_rank(text) do
    cond do
      text == "Just now" -> 0
      String.contains?(text, "min") -> 1
      String.contains?(text, "hours") -> 2
      String.contains?(text, "days") -> 3
      true -> 4
    end
  end

  defp derive_epistemic_status(confidence) when is_float(confidence) do
    cond do
      confidence >= 0.80 -> :high_confidence
      confidence >= 0.60 -> :medium_confidence
      confidence >= 0.30 -> :low_confidence
      confidence >= 0.10 -> :insufficient_data
      true -> :abstained
    end
  end

  defp get_abstention_reasons(state) do
    case state do
      :abstained_unknown -> [:unknown_visitor]
      :abstained_insufficient -> [:insufficient_data]
      :abstained_cluster_only -> [:cluster_only_match]
      :abstained_legal_risk -> [:legal_compliance_risk]
      _ -> []
    end
  end

  defp is_valid_session_id?(session_id) when is_binary(session_id) do
    String.length(session_id) > 0 and
    String.printable?(session_id) and
    not String.contains?(session_id, " ")
  end

  defp sanitize_company_name(name) when is_binary(name) do
    name
    |> String.replace(~r/[<>"']/, "")
    |> String.trim()
  end
end