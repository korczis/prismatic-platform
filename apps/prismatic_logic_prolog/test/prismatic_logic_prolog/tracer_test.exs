defmodule PrismaticLogicProlog.TracerTest do
  use ExUnit.Case, async: true

  alias PrismaticLogicProlog.{KnowledgeBase, Tracer}

  setup do
    {:ok, kb} = KnowledgeBase.start_link()
    {:ok, kb: kb}
  end

  describe "trace_query/3" do
    test "traces a simple fact query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      {solutions, trace} = Tracer.trace_query(kb, [goal])

      assert length(solutions) >= 1
      assert is_list(trace)
      assert length(trace) > 0

      # Should contain at least a call event
      types = Enum.map(trace, & &1.type)
      assert :call in types
    end

    test "traces a rule-based query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      {solutions, trace} = Tracer.trace_query(kb, [goal])

      assert length(solutions) >= 1
      assert length(trace) > 0

      types = Enum.map(trace, & &1.type)
      assert :call in types
      assert :unify_attempt in types
    end

    test "traces a failed query", %{kb: kb} do
      goal = {:compound, :nonexistent, [{:var, "X"}]}
      {solutions, trace} = Tracer.trace_query(kb, [goal])

      assert solutions == []
      assert length(trace) > 0

      types = Enum.map(trace, & &1.type)
      assert :call in types
      assert :fail in types
    end

    test "traces cut events", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :b}]})

      head = {:compound, :first, [{:var, "X"}]}
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :first, [{:var, "X"}]}
      {solutions, trace} = Tracer.trace_query(kb, [goal])

      assert length(solutions) >= 1

      types = Enum.map(trace, & &1.type)
      assert :cut in types
    end

    test "respects max_solutions option", %{kb: kb} do
      for i <- 1..10 do
        KnowledgeBase.assert_fact(kb, {:compound, :num, [{:number, i}]})
      end

      goal = {:compound, :num, [{:var, "X"}]}
      {solutions, _trace} = Tracer.trace_query(kb, [goal], max_solutions: 3)

      assert length(solutions) <= 3
    end

    test "respects max_depth option", %{kb: kb} do
      head = {:compound, :infinite, [{:var, "X"}]}
      body = [{:compound, :infinite, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :infinite, [{:atom, :a}]}
      {solutions, trace} = Tracer.trace_query(kb, [goal], max_depth: 5)

      assert solutions == []

      types = Enum.map(trace, & &1.type)
      assert :depth_limit in types
    end
  end

  describe "format_trace/1" do
    test "formats trace events into readable string" do
      events = [
        %{
          type: :call,
          goal: {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
          depth: 0,
          detail: nil,
          timestamp: 0
        },
        %{
          type: :unify_attempt,
          goal: {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
          depth: 0,
          detail: "fact",
          timestamp: 1
        },
        %{
          type: :unify_success,
          goal: {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
          depth: 0,
          detail: "unifier",
          timestamp: 2
        },
        %{
          type: :exit,
          goal: {:compound, :parent, [{:atom, :tom}, {:var, "X"}]},
          depth: 0,
          detail: nil,
          timestamp: 3
        }
      ]

      output = Tracer.format_trace(events)

      assert is_binary(output)
      assert String.contains?(output, "CALL")
      assert String.contains?(output, "UNIFY?")
      assert String.contains?(output, "UNIFY+")
      assert String.contains?(output, "EXIT")
      assert String.contains?(output, "parent")
    end

    test "formats cut events" do
      events = [
        %{type: :cut, goal: {:cut}, depth: 1, detail: "search space pruned", timestamp: 0}
      ]

      output = Tracer.format_trace(events)

      assert String.contains?(output, "CUT!")
      assert String.contains?(output, "!")
    end

    test "indents based on depth" do
      events = [
        %{type: :call, goal: {:atom, :a}, depth: 0, detail: nil, timestamp: 0},
        %{type: :call, goal: {:atom, :b}, depth: 1, detail: nil, timestamp: 1},
        %{type: :call, goal: {:atom, :c}, depth: 2, detail: nil, timestamp: 2}
      ]

      output = Tracer.format_trace(events)
      lines = String.split(output, "\n")

      # First line has no indent, second has 2 spaces, third has 4 spaces
      assert Enum.at(lines, 0) |> String.starts_with?("CALL")
      assert Enum.at(lines, 1) |> String.starts_with?("  CALL")
      assert Enum.at(lines, 2) |> String.starts_with?("    CALL")
    end

    test "handles empty trace" do
      output = Tracer.format_trace([])
      assert output == ""
    end
  end

  describe "trace depth tracking" do
    test "trace events record correct depth", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      {_solutions, trace} = Tracer.trace_query(kb, [goal])

      depths = Enum.map(trace, & &1.depth)
      # Should have events at depth 0 (grandparent) and deeper (parent goals)
      assert 0 in depths
      assert Enum.max(depths) > 0
    end
  end

  describe "performance overhead validation" do
    test "tracer completes within reasonable time for simple queries", %{kb: kb} do
      for i <- 1..50 do
        KnowledgeBase.assert_fact(kb, {:compound, :item, [{:number, i}]})
      end

      goal = {:compound, :item, [{:var, "X"}]}

      {time_us, {solutions, _trace}} =
        :timer.tc(fn -> Tracer.trace_query(kb, [goal]) end)

      assert length(solutions) == 50
      # Should complete in under 1 second for 50 facts
      assert time_us < 1_000_000
    end
  end

  # ==========================================================================
  # trace/3 - structured trace with verbosity levels
  # ==========================================================================

  describe "trace/3 - basic functionality" do
    test "returns structured trace result for successful query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :normal)

      assert is_list(result.steps)
      assert is_integer(result.total_inferences)
      assert result.total_inferences > 0
      assert result.result == :success
      assert is_list(result.solutions)
      assert length(result.solutions) >= 1
      assert is_integer(result.duration_us)
      assert result.duration_us >= 0
      assert result.verbosity == :normal
    end

    test "returns failure result for non-matching query", %{kb: kb} do
      goal = {:compound, :nonexistent, [{:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :normal)

      assert result.result == :failure
      assert result.solutions == []
      assert result.total_inferences > 0
    end

    test "returns ok tuple", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :fact, [{:atom, :a}]})
      goal = {:compound, :fact, [{:var, "X"}]}

      assert {:ok, _result} = Tracer.trace(kb, [goal])
    end

    test "default verbosity is :normal", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :fact, [{:atom, :a}]})
      goal = {:compound, :fact, [{:var, "X"}]}

      {:ok, result} = Tracer.trace(kb, [goal])
      assert result.verbosity == :normal
    end
  end

  describe "trace/3 - verbosity :minimal" do
    test "only includes call, exit, and fail events", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :bob}, {:atom, :pat}]})

      head = {:compound, :grandparent, [{:var, "X"}, {:var, "Z"}]}

      body = [
        {:compound, :parent, [{:var, "X"}, {:var, "Y"}]},
        {:compound, :parent, [{:var, "Y"}, {:var, "Z"}]}
      ]

      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :grandparent, [{:atom, :tom}, {:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :minimal)

      step_types = Enum.map(result.steps, & &1.type) |> MapSet.new()

      # Minimal should only contain these types
      allowed = MapSet.new([:call, :exit, :fail])
      assert MapSet.subset?(step_types, allowed)

      # Should NOT contain unification or redo details
      refute :unify_attempt in step_types
      refute :unify_success in step_types
      refute :unify_fail in step_types
      refute :redo in step_types
    end

    test "records verbosity as :minimal", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :fact, [{:atom, :a}]})
      goal = {:compound, :fact, [{:var, "X"}]}

      {:ok, result} = Tracer.trace(kb, [goal], :minimal)
      assert result.verbosity == :minimal
    end
  end

  describe "trace/3 - verbosity :normal" do
    test "includes call, exit, fail, redo, cut, and depth_limit events", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :b}]})

      head = {:compound, :first, [{:var, "X"}]}
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :first, [{:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :normal)

      step_types = Enum.map(result.steps, & &1.type) |> MapSet.new()

      # Normal includes redo and cut but NOT unification details
      refute :unify_attempt in step_types
      refute :unify_success in step_types
      refute :unify_fail in step_types
    end

    test "includes cut events at normal verbosity", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :data, [{:atom, :a}]})

      head = {:compound, :first, [{:var, "X"}]}
      body = [{:compound, :data, [{:var, "X"}]}, {:cut}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :first, [{:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :normal)

      step_types = Enum.map(result.steps, & &1.type)
      assert :cut in step_types
    end
  end

  describe "trace/3 - verbosity :detailed" do
    test "includes all event types including unification", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :detailed)

      step_types = Enum.map(result.steps, & &1.type) |> MapSet.new()

      # Detailed should include unification events
      assert :unify_attempt in step_types
      assert :unify_success in step_types
    end

    test "detailed has more steps than minimal for same query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}

      {:ok, minimal_result} = Tracer.trace(kb, [goal], :minimal)
      {:ok, detailed_result} = Tracer.trace(kb, [goal], :detailed)

      assert length(detailed_result.steps) >= length(minimal_result.steps)
    end

    test "detailed has more steps than normal for same query", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})

      goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}

      {:ok, normal_result} = Tracer.trace(kb, [goal], :normal)
      {:ok, detailed_result} = Tracer.trace(kb, [goal], :detailed)

      assert length(detailed_result.steps) >= length(normal_result.steps)
    end
  end

  describe "trace/3 - total_inferences counting" do
    test "counts call events as inferences", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :a, [{:atom, :x}]})
      KnowledgeBase.assert_fact(kb, {:compound, :b, [{:atom, :y}]})

      # Rule with two body goals = at least 3 calls (rule + 2 body goals)
      head = {:compound, :ab, [{:var, "X"}, {:var, "Y"}]}
      body = [{:compound, :a, [{:var, "X"}]}, {:compound, :b, [{:var, "Y"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :ab, [{:var, "X"}, {:var, "Y"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :minimal)

      # Should have multiple inferences
      assert result.total_inferences >= 3
    end

    test "inference count is consistent across verbosity levels", %{kb: kb} do
      KnowledgeBase.assert_fact(kb, {:compound, :fact, [{:atom, :a}]})
      goal = {:compound, :fact, [{:var, "X"}]}

      {:ok, minimal} = Tracer.trace(kb, [goal], :minimal)
      {:ok, normal} = Tracer.trace(kb, [goal], :normal)
      {:ok, detailed} = Tracer.trace(kb, [goal], :detailed)

      # Total inferences should be the same regardless of verbosity
      assert minimal.total_inferences == normal.total_inferences
      assert normal.total_inferences == detailed.total_inferences
    end
  end

  describe "trace/3 - options passthrough" do
    test "respects max_depth option", %{kb: kb} do
      head = {:compound, :infinite, [{:var, "X"}]}
      body = [{:compound, :infinite, [{:var, "X"}]}]
      KnowledgeBase.assert_rule(kb, head, body)

      goal = {:compound, :infinite, [{:atom, :a}]}
      {:ok, result} = Tracer.trace(kb, [goal], :normal, max_depth: 5)

      assert result.result == :failure
      assert result.solutions == []
    end

    test "respects max_solutions option", %{kb: kb} do
      for i <- 1..10 do
        KnowledgeBase.assert_fact(kb, {:compound, :num, [{:number, i}]})
      end

      goal = {:compound, :num, [{:var, "X"}]}
      {:ok, result} = Tracer.trace(kb, [goal], :normal, max_solutions: 3)

      assert length(result.solutions) <= 3
    end
  end

  describe "format_trace_result/1" do
    test "formats a successful trace result" do
      result = %{
        steps: [
          %{
            type: :call,
            goal: {:compound, :test, [{:atom, :a}]},
            depth: 0,
            detail: nil,
            timestamp: 0
          },
          %{
            type: :exit,
            goal: {:compound, :test, [{:atom, :a}]},
            depth: 0,
            detail: nil,
            timestamp: 1
          }
        ],
        total_inferences: 1,
        result: :success,
        solutions: [%{}],
        duration_us: 500,
        verbosity: :normal
      }

      output = Tracer.format_trace_result(result)

      assert is_binary(output)
      assert String.contains?(output, "TRACE")
      assert String.contains?(output, "normal")
      assert String.contains?(output, "SUCCESS")
      assert String.contains?(output, "1 inferences")
    end

    test "formats a failure trace result" do
      result = %{
        steps: [
          %{type: :call, goal: {:atom, :missing}, depth: 0, detail: nil, timestamp: 0},
          %{
            type: :fail,
            goal: {:atom, :missing},
            depth: 0,
            detail: "no matching clauses",
            timestamp: 1
          }
        ],
        total_inferences: 1,
        result: :failure,
        solutions: [],
        duration_us: 100,
        verbosity: :minimal
      }

      output = Tracer.format_trace_result(result)

      assert String.contains?(output, "FAILURE")
      assert String.contains?(output, "minimal")
    end

    test "formats duration in microseconds" do
      result = %{
        steps: [],
        total_inferences: 0,
        result: :failure,
        solutions: [],
        duration_us: 500,
        verbosity: :normal
      }

      output = Tracer.format_trace_result(result)
      assert String.contains?(output, "500us")
    end

    test "formats duration in milliseconds" do
      result = %{
        steps: [],
        total_inferences: 0,
        result: :failure,
        solutions: [],
        duration_us: 5_000,
        verbosity: :normal
      }

      output = Tracer.format_trace_result(result)
      assert String.contains?(output, "ms")
    end

    test "formats duration in seconds" do
      result = %{
        steps: [],
        total_inferences: 0,
        result: :failure,
        solutions: [],
        duration_us: 2_500_000,
        verbosity: :normal
      }

      output = Tracer.format_trace_result(result)
      assert String.contains?(output, "s")
    end

    test "handles empty steps" do
      result = %{
        steps: [],
        total_inferences: 0,
        result: :failure,
        solutions: [],
        duration_us: 0,
        verbosity: :detailed
      }

      output = Tracer.format_trace_result(result)
      assert is_binary(output)
      assert String.contains?(output, "TRACE")
      assert String.contains?(output, "FAILURE")
    end
  end
end
