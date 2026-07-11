defmodule Prismatic.PromptLibrary.Evaluation.RunTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Evaluation.Case
  alias Prismatic.PromptLibrary.Evaluation.Run
  alias Prismatic.PromptLibrary.Evaluation.Run.{CaseResult, Summary}

  defp build_case(id, assertions, variables \\ %{}) do
    {:ok, c} = Case.new(%{"id" => id, "variables" => variables, "assertions" => assertions})
    c
  end

  defp actual(raw_text, opts \\ []) do
    %{
      output: Keyword.get(opts, :output),
      raw_text: raw_text,
      latency_ms: Keyword.get(opts, :latency_ms, 0),
      usage: Keyword.get(opts, :usage, %{}),
      valid?: true
    }
  end

  describe "run/3 outcomes" do
    test "all-pass summary" do
      cases = [
        build_case("a", [%{"type" => "contains", "substring" => "x"}]),
        build_case("b", [%{"type" => "response_not_empty"}])
      ]

      execute_fn = fn _vars -> {:ok, actual("xyz")} end

      summary = Run.run(cases, execute_fn)

      assert %Summary{total: 2, passed: 2, failed: 0, errored: 0, pass_rate: 1.0} = summary
      assert Enum.all?(summary.case_results, &(&1.outcome == :pass))
    end

    test "mixed pass/fail/error summary with correct counts and pass_rate" do
      cases = [
        build_case("pass", [%{"type" => "contains", "substring" => "ok"}]),
        build_case("fail", [%{"type" => "contains", "substring" => "missing"}]),
        build_case("err", [%{"type" => "response_not_empty"}])
      ]

      execute_fn = fn vars ->
        case vars do
          %{"kind" => "err"} -> {:error, :boom}
          _ -> {:ok, actual("ok text")}
        end
      end

      # Attach the kind through variables so execute_fn can differentiate.
      cases =
        Enum.map(cases, fn c ->
          %{c | variables: Map.put(c.variables, "kind", c.id)}
        end)

      summary = Run.run(cases, execute_fn)

      assert summary.total == 3
      assert summary.passed == 1
      assert summary.failed == 1
      assert summary.errored == 1
      assert_in_delta summary.pass_rate, 1 / 3, 0.0001

      by_id = Map.new(summary.case_results, &{&1.case_id, &1})
      assert %CaseResult{outcome: :pass} = by_id["pass"]
      assert %CaseResult{outcome: :fail} = by_id["fail"]
      assert %CaseResult{outcome: :error, error: :boom} = by_id["err"]
    end

    test "pass_rate is 0.0 for empty case list (no divide by zero)" do
      assert %Summary{total: 0, pass_rate: pass_rate, latency_p50_ms: nil} =
               Run.run([], fn _ -> {:ok, actual("x")} end)

      assert pass_rate == 0.0
    end

    test "failed case records individual assertion results" do
      c =
        build_case("multi", [
          %{"type" => "contains", "substring" => "yes"},
          %{"type" => "contains", "substring" => "no"}
        ])

      summary = Run.run([c], fn _ -> {:ok, actual("yes only")} end)
      [result] = summary.case_results

      assert result.outcome == :fail
      assert length(result.assertion_results) == 2
      assert Enum.any?(result.assertion_results, &match?(%{result: {:pass, _}}, &1))
      assert Enum.any?(result.assertion_results, &match?(%{result: {:fail, _}}, &1))
    end
  end

  describe "latency percentiles" do
    test "computed on a known synthetic distribution" do
      # latencies 10,20,...,100 across 10 passing cases
      cases =
        for i <- 1..10 do
          build_case("c#{i}", [%{"type" => "response_not_empty"}], %{"i" => i})
        end

      execute_fn = fn %{"i" => i} -> {:ok, actual("x", latency_ms: i * 10)} end

      summary = Run.run(cases, execute_fn, max_concurrency: 10)

      # nearest-rank: p50 -> ceil(0.5*10)=5 -> 5th value (50); p95 -> ceil(0.95*10)=10 -> 100
      assert summary.latency_p50_ms == 50
      assert summary.latency_p95_ms == 100
    end

    test "errored cases are excluded from latency percentiles" do
      cases = [
        build_case("ok", [%{"type" => "response_not_empty"}], %{"kind" => "ok"}),
        build_case("bad", [%{"type" => "response_not_empty"}], %{"kind" => "bad"})
      ]

      execute_fn = fn
        %{"kind" => "bad"} -> {:error, :nope}
        _ -> {:ok, actual("x", latency_ms: 42)}
      end

      summary = Run.run(cases, execute_fn)
      assert summary.latency_p50_ms == 42
    end
  end

  describe "usage aggregation" do
    test "sums input/output/total tokens across cases with usage" do
      cases =
        for i <- 1..3 do
          build_case("c#{i}", [%{"type" => "response_not_empty"}], %{"i" => i})
        end

      execute_fn = fn %{"i" => i} ->
        {:ok, actual("x", usage: %{input_tokens: i, output_tokens: i * 2, total_tokens: i * 3})}
      end

      summary = Run.run(cases, execute_fn, max_concurrency: 3)

      assert summary.total_usage == %{input_tokens: 6, output_tokens: 12, total_tokens: 18}
    end
  end

  describe "timeouts" do
    test "a hung execute_fn is recorded as :error without hanging the whole run" do
      cases = [
        build_case("fast", [%{"type" => "response_not_empty"}], %{"kind" => "fast"}),
        build_case("hung", [%{"type" => "response_not_empty"}], %{"kind" => "hung"})
      ]

      execute_fn = fn
        %{"kind" => "hung"} ->
          Process.sleep(:infinity)
          {:ok, actual("never")}

        _ ->
          {:ok, actual("quick")}
      end

      summary = Run.run(cases, execute_fn, case_timeout_ms: 100, max_concurrency: 2)

      by_id = Map.new(summary.case_results, &{&1.case_id, &1})
      assert %CaseResult{outcome: :pass} = by_id["fast"]
      assert %CaseResult{outcome: :error, error: {:timeout, 100}} = by_id["hung"]
    end
  end

  describe "bounded concurrency" do
    test "never exceeds max_concurrency concurrent execute_fn calls" do
      {:ok, counter} = Agent.start_link(fn -> %{current: 0, max: 0} end)

      execute_fn = fn _vars ->
        Agent.update(counter, fn %{current: c, max: m} ->
          nc = c + 1
          %{current: nc, max: max(m, nc)}
        end)

        Process.sleep(20)
        Agent.update(counter, fn %{current: c} = s -> %{s | current: c - 1} end)
        {:ok, actual("x")}
      end

      cases =
        for i <- 1..12 do
          build_case("c#{i}", [%{"type" => "response_not_empty"}], %{"i" => i})
        end

      Run.run(cases, execute_fn, max_concurrency: 3)

      assert Agent.get(counter, & &1.max) <= 3
      Agent.stop(counter)
    end
  end

  describe "custom evaluator registry" do
    test "is honored end-to-end" do
      c = build_case("custom", [%{"type" => "custom", "evaluator" => "len_gt_2"}])

      registry = %{
        "len_gt_2" => fn actual ->
          if String.length(actual.raw_text) > 2, do: {:pass, :ok}, else: {:fail, "too short"}
        end
      }

      pass_summary =
        Run.run([c], fn _ -> {:ok, actual("hello")} end, custom_registry: registry)

      fail_summary =
        Run.run([c], fn _ -> {:ok, actual("hi")} end, custom_registry: registry)

      assert [%CaseResult{outcome: :pass}] = pass_summary.case_results
      assert [%CaseResult{outcome: :fail}] = fail_summary.case_results
    end
  end

  describe "telemetry" do
    test "emits start and stop events" do
      ref = make_ref()
      parent = self()

      :telemetry.attach_many(
        "run-test-#{inspect(ref)}",
        [
          [:prismatic, :prompt_library, :evaluation, :start],
          [:prismatic, :prompt_library, :evaluation, :stop]
        ],
        fn event, measurements, _meta, _cfg ->
          send(parent, {ref, event, measurements})
        end,
        nil
      )

      Run.run([build_case("a", [%{"type" => "response_not_empty"}])], fn _ ->
        {:ok, actual("x")}
      end)

      assert_receive {^ref, [:prismatic, :prompt_library, :evaluation, :start], %{case_count: 1}}

      assert_receive {^ref, [:prismatic, :prompt_library, :evaluation, :stop],
                      %{total: 1, pass_rate: 1.0, duration: _}}

      :telemetry.detach("run-test-#{inspect(ref)}")
    end
  end
end
