defmodule PropertyTest.QDPCalculationPropertyTest do
  @moduledoc """
  Property-based tests for Quality Debt Points (QDP) calculation.

  Tests QDP calculation invariants:
  - TODO point calculation accuracy
  - Credo point calculation accuracy
  - Total QDP aggregation
  - Exclusion filter correctness

  ## QDP Formula

  Total QDP = TODO Points + Credo Points

  TODO Points:
  - TODO without ticket: 2 QDP
  - TODO with ticket: 1 QDP

  Credo Points:
  - Warning: 2 QDP
  - Refactoring Opportunity: 1.5 QDP
  - Readability Issue: 1 QDP

  ## Test Coverage

  - 15+ properties validated
  - Random TODO pattern generation
  - Credo violation generation
  - Aggregation invariant verification
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # ============================================================================
  # QDP Calculator Module
  # ============================================================================

  defmodule QDPCalculator do
    @moduledoc """
    Quality Debt Points calculator implementation.
    """

    @todo_without_ticket_points 2
    @todo_with_ticket_points 1
    @credo_warning_points 2
    @credo_refactoring_points 1.5
    @credo_readability_points 1

    @type todo :: %{
      file: String.t(),
      line: integer(),
      content: String.t(),
      has_ticket: boolean()
    }

    @type credo_violation :: %{
      file: String.t(),
      line: integer(),
      category: :warning | :refactoring_opportunity | :readability,
      message: String.t()
    }

    @type qdp_report :: %{
      todo_count: integer(),
      todo_with_ticket: integer(),
      todo_without_ticket: integer(),
      todo_points: float(),
      credo_warnings: integer(),
      credo_refactoring: integer(),
      credo_readability: integer(),
      credo_points: float(),
      total_qdp: float()
    }

    @doc """
    Calculates TODO points from a list of TODOs.
    """
    @spec calculate_todo_points([todo()]) :: float()
    def calculate_todo_points(todos) when is_list(todos) do
      todos
      |> Enum.reduce(0, fn todo, acc ->
        if todo.has_ticket do
          acc + @todo_with_ticket_points
        else
          acc + @todo_without_ticket_points
        end
      end)
      |> Kernel.*(1.0)
    end

    @doc """
    Calculates Credo points from a list of violations.
    """
    @spec calculate_credo_points([credo_violation()]) :: float()
    def calculate_credo_points(violations) when is_list(violations) do
      violations
      |> Enum.reduce(0.0, fn violation, acc ->
        case violation.category do
          :warning -> acc + @credo_warning_points
          :refactoring_opportunity -> acc + @credo_refactoring_points
          :readability -> acc + @credo_readability_points
        end
      end)
    end

    @doc """
    Calculates total QDP from TODOs and Credo violations.
    """
    @spec calculate_total_qdp([todo()], [credo_violation()]) :: float()
    def calculate_total_qdp(todos, violations) do
      calculate_todo_points(todos) + calculate_credo_points(violations)
    end

    @doc """
    Generates a complete QDP report.
    """
    @spec generate_report([todo()], [credo_violation()]) :: qdp_report()
    def generate_report(todos, violations) do
      todo_with_ticket = Enum.count(todos, & &1.has_ticket)
      todo_without_ticket = length(todos) - todo_with_ticket

      credo_warnings = Enum.count(violations, &(&1.category == :warning))
      credo_refactoring = Enum.count(violations, &(&1.category == :refactoring_opportunity))
      credo_readability = Enum.count(violations, &(&1.category == :readability))

      todo_points = calculate_todo_points(todos)
      credo_points = calculate_credo_points(violations)

      %{
        todo_count: length(todos),
        todo_with_ticket: todo_with_ticket,
        todo_without_ticket: todo_without_ticket,
        todo_points: todo_points,
        credo_warnings: credo_warnings,
        credo_refactoring: credo_refactoring,
        credo_readability: credo_readability,
        credo_points: credo_points,
        total_qdp: todo_points + credo_points
      }
    end

    @doc """
    Parses a TODO comment and determines if it has a ticket reference.
    """
    @spec parse_todo(String.t()) :: %{has_ticket: boolean(), ticket: String.t() | nil}
    def parse_todo(content) when is_binary(content) do
      ticket_pattern = ~r/TODO\(([A-Z]+-\d+)\)/

      case Regex.run(ticket_pattern, content) do
        [_, ticket] -> %{has_ticket: true, ticket: ticket}
        nil -> %{has_ticket: false, ticket: nil}
      end
    end

    @doc """
    Filters TODOs that should be excluded from QDP calculation.
    """
    @spec filter_exclusions([todo()], [String.t()]) :: [todo()]
    def filter_exclusions(todos, excluded_patterns) do
      Enum.reject(todos, fn todo ->
        Enum.any?(excluded_patterns, fn pattern ->
          String.contains?(todo.file, pattern)
        end)
      end)
    end
  end

  # ============================================================================
  # Generators
  # ============================================================================

  defp todo_generator do
    gen all(
      file <- string(:alphanumeric, min_length: 5, max_length: 30),
      line <- integer(1..1000),
      has_ticket <- boolean(),
      ticket_num <- integer(1..9999)
    ) do
      content = if has_ticket do
        "# TODO(PLAT-#{ticket_num}): Fix this issue"
      else
        "# TODO: Fix this issue"
      end

      %{
        file: "apps/prismatic/lib/#{file}.ex",
        line: line,
        content: content,
        has_ticket: has_ticket
      }
    end
  end

  defp credo_violation_generator do
    gen all(
      file <- string(:alphanumeric, min_length: 5, max_length: 30),
      line <- integer(1..1000),
      category <- member_of([:warning, :refactoring_opportunity, :readability]),
      message_suffix <- string(:alphanumeric, min_length: 5, max_length: 20)
    ) do
      message = case category do
        :warning -> "Unused variable: #{message_suffix}"
        :refactoring_opportunity -> "Consider extracting function: #{message_suffix}"
        :readability -> "Line too long: #{message_suffix}"
      end

      %{
        file: "apps/prismatic/lib/#{file}.ex",
        line: line,
        category: category,
        message: message
      }
    end
  end

  defp todo_content_generator do
    one_of([
      # With ticket reference
      gen all(
        prefix <- member_of(["PLAT", "OSINT", "IR", "PVM"]),
        num <- integer(1..9999)
      ) do
        "# TODO(#{prefix}-#{num}): Implementation needed"
      end,
      # Without ticket reference
      constant("# TODO: Fix this later"),
      constant("# TODO: Refactor this function"),
      constant("# TODO: Add error handling"),
      constant("# TODO - implement feature"),
      constant("// TODO: JavaScript style")
    ])
  end

  defp exclusion_pattern_generator do
    one_of([
      constant("test/"),
      constant("_build/"),
      constant("deps/"),
      constant("priv/"),
      constant(".git/"),
      constant("vendor/")
    ])
  end

  # ============================================================================
  # TODO Point Properties
  # ============================================================================

  describe "TODO point calculation properties" do
    property "TODO points are non-negative" do
      check all(todos <- list_of(todo_generator(), max_length: 100)) do
        points = QDPCalculator.calculate_todo_points(todos)

        assert points >= 0
      end
    end

    property "empty TODO list produces zero points" do
      points = QDPCalculator.calculate_todo_points([])

      assert points == 0.0
    end

    property "TODO points scale linearly with count" do
      check all(
        todo <- todo_generator(),
        count <- integer(1..20)
      ) do
        todos = List.duplicate(todo, count)
        points = QDPCalculator.calculate_todo_points(todos)

        expected_per_todo = if todo.has_ticket, do: 1, else: 2
        expected_total = expected_per_todo * count * 1.0

        assert points == expected_total
      end
    end

    property "TODOs with tickets have fewer points than without" do
      check all(count <- integer(1..50)) do
        with_ticket = Enum.map(1..count, fn i ->
          %{file: "test#{i}.ex", line: i, content: "TODO(PLAT-#{i})", has_ticket: true}
        end)

        without_ticket = Enum.map(1..count, fn i ->
          %{file: "test#{i}.ex", line: i, content: "TODO", has_ticket: false}
        end)

        points_with = QDPCalculator.calculate_todo_points(with_ticket)
        points_without = QDPCalculator.calculate_todo_points(without_ticket)

        assert points_with < points_without
        assert points_with == count * 1.0
        assert points_without == count * 2.0
      end
    end

    property "mixed TODO list has correct aggregate points" do
      check all(
        with_ticket_count <- integer(0..20),
        without_ticket_count <- integer(0..20)
      ) do
        todos_with = Enum.map(1..with_ticket_count, fn i ->
          %{file: "test#{i}.ex", line: i, content: "TODO(PLAT-#{i})", has_ticket: true}
        end)

        todos_without = Enum.map(1..without_ticket_count, fn i ->
          %{file: "test_#{i}.ex", line: i, content: "TODO", has_ticket: false}
        end)

        points = QDPCalculator.calculate_todo_points(todos_with ++ todos_without)

        expected = (with_ticket_count * 1) + (without_ticket_count * 2)
        assert points == expected * 1.0
      end
    end
  end

  # ============================================================================
  # Credo Point Properties
  # ============================================================================

  describe "Credo point calculation properties" do
    property "Credo points are non-negative" do
      check all(violations <- list_of(credo_violation_generator(), max_length: 100)) do
        points = QDPCalculator.calculate_credo_points(violations)

        assert points >= 0
      end
    end

    property "empty violations list produces zero points" do
      points = QDPCalculator.calculate_credo_points([])

      assert points == 0.0
    end

    property "warning violations have highest points" do
      check all(count <- integer(1..20)) do
        warnings = Enum.map(1..count, fn i ->
          %{file: "test#{i}.ex", line: i, category: :warning, message: "Warning #{i}"}
        end)

        refactoring = Enum.map(1..count, fn i ->
          %{file: "test#{i}.ex", line: i, category: :refactoring_opportunity, message: "Refactor #{i}"}
        end)

        readability = Enum.map(1..count, fn i ->
          %{file: "test#{i}.ex", line: i, category: :readability, message: "Readability #{i}"}
        end)

        warning_points = QDPCalculator.calculate_credo_points(warnings)
        refactoring_points = QDPCalculator.calculate_credo_points(refactoring)
        readability_points = QDPCalculator.calculate_credo_points(readability)

        assert warning_points > refactoring_points
        assert refactoring_points > readability_points
      end
    end

    property "Credo points match expected formula" do
      check all(
        warnings <- integer(0..10),
        refactoring <- integer(0..10),
        readability <- integer(0..10)
      ) do
        violations =
          Enum.map(1..warnings, fn i ->
            %{file: "w#{i}.ex", line: i, category: :warning, message: "W"}
          end) ++
          Enum.map(1..refactoring, fn i ->
            %{file: "r#{i}.ex", line: i, category: :refactoring_opportunity, message: "R"}
          end) ++
          Enum.map(1..readability, fn i ->
            %{file: "rd#{i}.ex", line: i, category: :readability, message: "RD"}
          end)

        points = QDPCalculator.calculate_credo_points(violations)

        expected = (warnings * 2) + (refactoring * 1.5) + (readability * 1)
        assert_in_delta points, expected, 0.001
      end
    end
  end

  # ============================================================================
  # Total QDP Properties
  # ============================================================================

  describe "total QDP calculation properties" do
    property "total QDP is sum of TODO and Credo points" do
      check all(
        todos <- list_of(todo_generator(), max_length: 50),
        violations <- list_of(credo_violation_generator(), max_length: 50)
      ) do
        total = QDPCalculator.calculate_total_qdp(todos, violations)
        todo_points = QDPCalculator.calculate_todo_points(todos)
        credo_points = QDPCalculator.calculate_credo_points(violations)

        assert_in_delta total, todo_points + credo_points, 0.001
      end
    end

    property "total QDP is zero when both inputs are empty" do
      total = QDPCalculator.calculate_total_qdp([], [])

      assert total == 0.0
    end

    property "total QDP is commutative with concatenation" do
      check all(
        todos1 <- list_of(todo_generator(), max_length: 20),
        todos2 <- list_of(todo_generator(), max_length: 20),
        violations <- list_of(credo_violation_generator(), max_length: 20)
      ) do
        total_separate = QDPCalculator.calculate_total_qdp(todos1, violations) +
                         QDPCalculator.calculate_todo_points(todos2)

        total_combined = QDPCalculator.calculate_total_qdp(todos1 ++ todos2, violations)

        assert_in_delta total_separate, total_combined, 0.001
      end
    end
  end

  # ============================================================================
  # Report Generation Properties
  # ============================================================================

  describe "report generation properties" do
    property "report counts are consistent with input" do
      check all(
        todos <- list_of(todo_generator(), max_length: 50),
        violations <- list_of(credo_violation_generator(), max_length: 50)
      ) do
        report = QDPCalculator.generate_report(todos, violations)

        # TODO counts
        assert report.todo_count == length(todos)
        assert report.todo_with_ticket + report.todo_without_ticket == report.todo_count

        # Credo counts
        total_credo = report.credo_warnings + report.credo_refactoring + report.credo_readability
        assert total_credo == length(violations)

        # Total QDP
        assert_in_delta report.total_qdp, report.todo_points + report.credo_points, 0.001
      end
    end

    property "report total matches direct calculation" do
      check all(
        todos <- list_of(todo_generator(), max_length: 50),
        violations <- list_of(credo_violation_generator(), max_length: 50)
      ) do
        report = QDPCalculator.generate_report(todos, violations)
        direct_total = QDPCalculator.calculate_total_qdp(todos, violations)

        assert_in_delta report.total_qdp, direct_total, 0.001
      end
    end
  end

  # ============================================================================
  # TODO Parsing Properties
  # ============================================================================

  describe "TODO parsing properties" do
    property "TODO with ticket pattern is detected" do
      check all(
        prefix <- member_of(["PLAT", "OSINT", "IR", "PVM", "TEST"]),
        num <- integer(1..9999)
      ) do
        content = "# TODO(#{prefix}-#{num}): Some description"
        result = QDPCalculator.parse_todo(content)

        assert result.has_ticket == true
        assert result.ticket == "#{prefix}-#{num}"
      end
    end

    property "TODO without ticket pattern is detected" do
      check all(
        description <- string(:alphanumeric, min_length: 5, max_length: 30)
      ) do
        content = "# TODO: #{description}"
        result = QDPCalculator.parse_todo(content)

        assert result.has_ticket == false
        assert result.ticket == nil
      end
    end

    property "parsing is pure (deterministic)" do
      check all(content <- todo_content_generator()) do
        result1 = QDPCalculator.parse_todo(content)
        result2 = QDPCalculator.parse_todo(content)

        assert result1 == result2
      end
    end
  end

  # ============================================================================
  # Exclusion Filter Properties
  # ============================================================================

  describe "exclusion filter properties" do
    property "empty exclusion list returns all TODOs" do
      check all(todos <- list_of(todo_generator(), max_length: 50)) do
        filtered = QDPCalculator.filter_exclusions(todos, [])

        assert filtered == todos
      end
    end

    property "exclusion never increases TODO count" do
      check all(
        todos <- list_of(todo_generator(), max_length: 50),
        patterns <- list_of(exclusion_pattern_generator(), max_length: 5)
      ) do
        filtered = QDPCalculator.filter_exclusions(todos, patterns)

        assert length(filtered) <= length(todos)
      end
    end

    property "excluded files are not in filtered result" do
      check all(
        pattern <- exclusion_pattern_generator(),
        base_count <- integer(1..10)
      ) do
        # Create TODOs that should be excluded
        excluded_todos = Enum.map(1..base_count, fn i ->
          %{
            file: "#{pattern}test_file#{i}.ex",
            line: i,
            content: "# TODO: test",
            has_ticket: false
          }
        end)

        # Create TODOs that should NOT be excluded
        included_todos = Enum.map(1..base_count, fn i ->
          %{
            file: "apps/prismatic/lib/module#{i}.ex",
            line: i,
            content: "# TODO: test",
            has_ticket: false
          }
        end)

        all_todos = excluded_todos ++ included_todos
        filtered = QDPCalculator.filter_exclusions(all_todos, [pattern])

        # Excluded TODOs should not be in result
        Enum.each(excluded_todos, fn todo ->
          refute todo in filtered
        end)
      end
    end
  end

  # ============================================================================
  # Edge Case Properties
  # ============================================================================

  describe "edge case properties" do
    property "calculation handles very large numbers" do
      check all(
        count <- integer(1000..5000)
      ) do
        todos = Enum.map(1..count, fn i ->
          %{file: "test#{i}.ex", line: i, content: "TODO", has_ticket: false}
        end)

        points = QDPCalculator.calculate_todo_points(todos)

        # Should handle large counts without overflow
        assert points == count * 2.0
        assert is_float(points)
      end
    end

    property "report handles mixed empty inputs" do
      # Empty TODOs, some violations
      check all(violations <- list_of(credo_violation_generator(), min_length: 1, max_length: 10)) do
        report = QDPCalculator.generate_report([], violations)

        assert report.todo_count == 0
        assert report.todo_points == 0.0
        assert report.credo_points > 0
      end

      # Some TODOs, empty violations
      check all(todos <- list_of(todo_generator(), min_length: 1, max_length: 10)) do
        report = QDPCalculator.generate_report(todos, [])

        assert report.todo_count > 0
        assert report.todo_points > 0
        assert report.credo_points == 0.0
      end
    end
  end
end
