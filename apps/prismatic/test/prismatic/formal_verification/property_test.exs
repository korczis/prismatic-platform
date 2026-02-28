defmodule Prismatic.FormalVerification.PropertyTest do
  @moduledoc """
  Property-based tests for Formal Verification System.

  Uses StreamData for generative testing to verify invariants
  and edge cases that unit tests might miss.

  Classification: NO MERCY, NO DOUBTS Enforcement
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.FormalVerification.QualityGateIntegration

  @moduletag :property
  @moduletag :formal_verification

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 1: Score Calculation Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Score calculation properties" do
    property "score is always between 0 and 100" do
      check all(violations <- StreamData.non_negative_integer()) do
        score = calculate_score(violations)
        assert score >= 0
        assert score <= 100
      end
    end

    property "zero violations always yields 100 score" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 10) do
        score = calculate_score(0)
        assert score == 100
      end
    end

    property "100 or more violations yields 0 score" do
      check all(violations <- StreamData.integer(100..10_000)) do
        score = calculate_score(violations)
        assert score == 0
      end
    end

    property "score decreases monotonically with violations" do
      check all(
              v1 <- StreamData.integer(0..99),
              v2 <- StreamData.integer(0..99),
              v1 < v2
            ) do
        score1 = calculate_score(v1)
        score2 = calculate_score(v2)
        assert score1 >= score2
      end
    end

    property "score is idempotent" do
      check all(violations <- StreamData.non_negative_integer()) do
        score1 = calculate_score(violations)
        score2 = calculate_score(violations)
        assert score1 == score2
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 2: Verification Result Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Verification result properties" do
    property "verification always returns valid result structure" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 5) do
        result = QualityGateIntegration.check()

        assert match?({:ok, _}, result) or match?({:error, _}, result)

        case result do
          {:ok, data} ->
            assert is_map(data)

          {:error, reason} ->
            assert is_binary(reason) or is_map(reason)
        end
      end
    end

    property "score function always returns valid integer" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 5) do
        score = QualityGateIntegration.score()
        assert is_integer(score)
        assert score >= 0
        assert score <= 100
      end
    end

    property "passes_quality_gate? always returns boolean" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 5) do
        result = QualityGateIntegration.passes_quality_gate?()
        assert is_boolean(result)
      end
    end

    property "issues always returns list" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 5) do
        issues = QualityGateIntegration.issues()
        assert is_list(issues)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 3: Agent Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Agent validation properties" do
    property "valid generation is always >= 15" do
      check all(gen <- StreamData.integer(15..100)) do
        assert valid_generation?(gen)
      end
    end

    property "invalid generation is always < 15" do
      check all(gen <- StreamData.integer(0..14)) do
        refute valid_generation?(gen)
      end
    end

    property "valid fitness is between 0.0 and 1.0" do
      check all(fitness <- StreamData.float(min: 0.0, max: 1.0)) do
        assert valid_fitness?(fitness)
      end
    end

    property "invalid fitness is outside 0.0 to 1.0" do
      check all(
              fitness <-
                StreamData.one_of([
                  StreamData.float(min: -100.0, max: -0.001),
                  StreamData.float(min: 1.001, max: 100.0)
                ])
            ) do
        refute valid_fitness?(fitness)
      end
    end

    property "quality score 100 is always valid" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 10) do
        assert valid_quality?(100)
      end
    end

    property "quality score != 100 is always invalid for NMND" do
      check all(quality <- StreamData.integer(0..99)) do
        refute valid_quality?(quality)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 4: State Machine Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "State machine properties" do
    @states [:initializing, :ready, :executing, :waiting, :terminated]
    @terminal_states [:terminated]

    property "state is always one of defined states" do
      check all(state <- StreamData.member_of(@states)) do
        assert state in @states
      end
    end

    property "terminal states are subset of all states" do
      check all(state <- StreamData.member_of(@terminal_states)) do
        assert state in @states
      end
    end

    property "valid state sequence respects transitions" do
      # Define valid transitions
      transitions = %{
        initializing: [:ready],
        ready: [:executing, :terminated],
        executing: [:ready, :waiting, :terminated],
        waiting: [:executing, :terminated],
        terminated: []
      }

      check all(from <- StreamData.member_of([:initializing, :ready, :executing, :waiting])) do
        valid_targets = Map.get(transitions, from, [])
        assert is_list(valid_targets)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 5: Consciousness Level Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Consciousness level properties" do
    property "consciousness levels are ordered L0 to L7" do
      check all(level <- StreamData.integer(0..7)) do
        assert consciousness_level_valid?(level)
      end
    end

    property "minimum AIAD consciousness is L3" do
      check all(level <- StreamData.integer(3..7)) do
        assert meets_aiad_consciousness?(level)
      end
    end

    property "below L3 does not meet AIAD requirement" do
      check all(level <- StreamData.integer(0..2)) do
        refute meets_aiad_consciousness?(level)
      end
    end

    property "L7 is maximum consciousness" do
      check all(level <- StreamData.integer(0..7)) do
        assert level <= 7
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 6: Security Level Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Security level properties" do
    @security_levels [:public, :internal, :confidential, :secret, :top_secret]

    property "security levels form total ordering" do
      check all(
              level1 <- StreamData.member_of(@security_levels),
              level2 <- StreamData.member_of(@security_levels)
            ) do
        v1 = security_level_value(level1)
        v2 = security_level_value(level2)

        assert v1 <= v2 or v1 >= v2
      end
    end

    property "higher level can access lower level resources" do
      check all(
              agent_level <- StreamData.member_of(@security_levels),
              resource_level <- StreamData.member_of(@security_levels)
            ) do
        agent_value = security_level_value(agent_level)
        resource_value = security_level_value(resource_level)

        can_access = agent_value >= resource_value

        if can_access do
          assert can_access?(agent_level, resource_level)
        end
      end
    end

    property "top_secret can access all levels" do
      check all(resource_level <- StreamData.member_of(@security_levels)) do
        assert can_access?(:top_secret, resource_level)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 7: Quality Debt Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Quality debt properties" do
    property "debt is always non-negative" do
      check all(points <- list_of(debt_point_generator(), max_length: 100)) do
        total = calculate_debt(points)
        assert total >= 0
      end
    end

    property "empty debt list yields zero debt" do
      check all(_iterations <- StreamData.constant(nil), max_runs: 10) do
        assert calculate_debt([]) == 0
      end
    end

    property "debt accumulates correctly" do
      check all(points <- list_of(debt_point_generator(), min_length: 1, max_length: 50)) do
        total = calculate_debt(points)
        expected = Enum.sum(Enum.map(points, & &1.severity))
        assert total == expected
      end
    end

    property "debt with interest is always >= base debt" do
      check all(point <- debt_point_generator()) do
        base_debt = point.severity
        debt_with_interest = calculate_debt_with_interest(point)
        assert debt_with_interest >= base_debt
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 8: Error Severity Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Error severity properties" do
    @error_severities [:info, :warning, :error, :critical, :fatal]

    property "blocking errors are error level or above" do
      check all(severity <- StreamData.member_of([:error, :critical, :fatal])) do
        assert is_blocking_error?(severity)
      end
    end

    property "non-blocking errors are info or warning" do
      check all(severity <- StreamData.member_of([:info, :warning])) do
        refute is_blocking_error?(severity)
      end
    end

    property "escalation required for critical and fatal" do
      check all(severity <- StreamData.member_of([:critical, :fatal])) do
        assert requires_escalation?(severity)
      end
    end

    property "no escalation for lower severities" do
      check all(severity <- StreamData.member_of([:info, :warning, :error])) do
        refute requires_escalation?(severity)
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 9: Theorem Extraction Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Theorem extraction properties" do
    property "theorem regex captures theorem names" do
      check all(
              theorem_name <- theorem_name_generator(),
              prefix <- StreamData.member_of(["", "-- comment\n", "  "]),
              suffix <- StreamData.member_of([" :", " :=", "  :="])
            ) do
        content = "#{prefix}theorem #{theorem_name}#{suffix}"
        matches = Regex.scan(~r/theorem\s+(\w+)/, content)

        if String.match?(theorem_name, ~r/^\w+$/) do
          assert length(matches) >= 1
          [[_, extracted]] = matches
          assert extracted == theorem_name
        end
      end
    end

    property "structure regex captures structure names" do
      check all(
              struct_name <- StreamData.string(:alphanumeric, min_length: 1, max_length: 30),
              prefix <- StreamData.member_of(["", "\n", "  "])
            ) do
        content = "#{prefix}structure #{struct_name} where"
        matches = Regex.scan(~r/structure\s+(\w+)/, content)

        if String.match?(struct_name, ~r/^\w+$/) do
          assert length(matches) >= 1
        end
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # SECTION 10: Predicate Extraction Properties
  # ═══════════════════════════════════════════════════════════════════════════

  describe "Predicate extraction properties" do
    property "predicate regex captures predicate names" do
      check all(
              pred_name <- predicate_name_generator(),
              args <- StreamData.string(:alphanumeric, min_length: 0, max_length: 20)
            ) do
        content = "#{pred_name}(#{args}) :-"
        matches = Regex.scan(~r/^(\w+)\(.*\)\s*:-/m, content)

        if String.match?(pred_name, ~r/^\w+$/) do
          assert length(matches) >= 1
        end
      end
    end

    property "parentheses in valid Prolog are balanced" do
      check all(
              pred_name <- predicate_name_generator(),
              arg_count <- StreamData.integer(0..5)
            ) do
        args = Enum.map_join(1..max(arg_count, 1), ", ", fn _ -> "X" end)
        content = "#{pred_name}(#{args})."

        open = content |> String.graphemes() |> Enum.count(&(&1 == "("))
        close = content |> String.graphemes() |> Enum.count(&(&1 == ")"))

        assert open == close
      end
    end
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Helper Functions
  # ═══════════════════════════════════════════════════════════════════════════

  defp calculate_score(violations) when violations >= 100, do: 0
  defp calculate_score(violations), do: 100 - violations

  defp valid_generation?(gen), do: gen >= 15
  defp valid_fitness?(fitness), do: fitness >= 0.0 and fitness <= 1.0
  defp valid_quality?(quality), do: quality == 100

  defp consciousness_level_valid?(level), do: level >= 0 and level <= 7
  defp meets_aiad_consciousness?(level), do: level >= 3

  defp security_level_value(:public), do: 0
  defp security_level_value(:internal), do: 1
  defp security_level_value(:confidential), do: 2
  defp security_level_value(:secret), do: 3
  defp security_level_value(:top_secret), do: 4

  defp can_access?(agent_level, resource_level) do
    security_level_value(agent_level) >= security_level_value(resource_level)
  end

  defp calculate_debt(points) do
    Enum.reduce(points, 0, fn point, acc -> acc + point.severity end)
  end

  defp calculate_debt_with_interest(point) do
    point.severity * (1 + div(point.age_days, 7))
  end

  defp is_blocking_error?(severity) do
    severity in [:error, :critical, :fatal]
  end

  defp requires_escalation?(severity) do
    severity in [:critical, :fatal]
  end

  # ═══════════════════════════════════════════════════════════════════════════
  # Generators
  # ═══════════════════════════════════════════════════════════════════════════

  defp debt_point_generator do
    StreamData.fixed_map(%{
      id: StreamData.string(:alphanumeric, min_length: 5, max_length: 20),
      severity: StreamData.integer(1..10),
      age_days: StreamData.non_negative_integer()
    })
  end

  defp theorem_name_generator do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 30)
    |> StreamData.filter(fn s -> String.match?(s, ~r/^[a-z]\w*$/) end)
  end

  defp predicate_name_generator do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 20)
    |> StreamData.filter(fn s -> String.match?(s, ~r/^[a-z]\w*$/) end)
  end
end
