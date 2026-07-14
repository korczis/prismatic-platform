defmodule Prismatic.PromptLibrary.Evaluation.AssertionsTest do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.PromptLibrary.Evaluation.Assertions

  # Build an `actual` map. Callers override the fields they care about.
  defp actual(overrides \\ %{}) do
    Map.merge(
      %{output: nil, raw_text: "", latency_ms: 0, usage: %{}, valid?: true},
      Map.new(overrides)
    )
  end

  describe "response_not_empty" do
    test "pass" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{raw_text: "hi"}), %{
                 "type" => "response_not_empty"
               })
    end

    test "fail on blank" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "   \n "}), %{
                 "type" => "response_not_empty"
               })
    end
  end

  describe "valid_json" do
    test "pass" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{raw_text: ~s({"a":1})}), %{
                 "type" => "valid_json"
               })
    end

    test "fail" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "not json"}), %{"type" => "valid_json"})
    end
  end

  describe "matches_json_schema" do
    @schema %{
      "type" => "object",
      "properties" => %{"n" => %{"type" => "integer"}},
      "required" => ["n"]
    }

    test "pass" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"n":5})}),
                 %{"type" => "matches_json_schema", "schema" => @schema}
               )
    end

    test "fail on schema violation" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"n":"oops"})}),
                 %{"type" => "matches_json_schema", "schema" => @schema}
               )
    end

    test "fail on missing schema param without raising" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "{}"}), %{
                 "type" => "matches_json_schema"
               })
    end
  end

  describe "contains / not_contains" do
    test "contains pass" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{raw_text: "hello world"}), %{
                 "type" => "contains",
                 "substring" => "world"
               })
    end

    test "contains fail" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "hello"}), %{
                 "type" => "contains",
                 "substring" => "world"
               })
    end

    test "not_contains pass" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{raw_text: "hello"}), %{
                 "type" => "not_contains",
                 "substring" => "world"
               })
    end

    test "not_contains fail" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "hello world"}), %{
                 "type" => "not_contains",
                 "substring" => "world"
               })
    end
  end

  describe "regex" do
    test "pass" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{raw_text: "abc123"}), %{
                 "type" => "regex",
                 "pattern" => "\\d+"
               })
    end

    test "fail on no match" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "abc"}), %{
                 "type" => "regex",
                 "pattern" => "\\d+"
               })
    end

    test "invalid pattern does not crash" do
      assert {:fail, reason} =
               Assertions.run_assertion(actual(%{raw_text: "abc"}), %{
                 "type" => "regex",
                 "pattern" => "("
               })

      assert reason =~ "invalid regex pattern"
    end
  end

  describe "exact_match" do
    test "pass on raw_text" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{raw_text: "yes"}), %{
                 "type" => "exact_match",
                 "expected" => "yes"
               })
    end

    test "prefers validated output when present" do
      assert {:pass, _} =
               Assertions.run_assertion(actual(%{output: %{"a" => 1}, raw_text: "irrelevant"}), %{
                 "type" => "exact_match",
                 "expected" => %{"a" => 1}
               })
    end

    test "fail" do
      assert {:fail, _} =
               Assertions.run_assertion(actual(%{raw_text: "no"}), %{
                 "type" => "exact_match",
                 "expected" => "yes"
               })
    end
  end

  describe "field_equals" do
    test "pass navigating decoded json" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"user":{"name":"Ada"}})}),
                 %{"type" => "field_equals", "path" => ["user", "name"], "expected" => "Ada"}
               )
    end

    test "pass navigating list index" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"items" => ["a", "b", "c"]}}),
                 %{"type" => "field_equals", "path" => ["items", 1], "expected" => "b"}
               )
    end

    test "fail on wrong value" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"name":"Bob"})}),
                 %{"type" => "field_equals", "path" => ["name"], "expected" => "Ada"}
               )
    end

    test "fail (not crash) on missing path" do
      assert {:fail, reason} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"name":"Bob"})}),
                 %{"type" => "field_equals", "path" => ["missing", "deep"], "expected" => 1}
               )

      assert reason =~ "field not found"
    end
  end

  describe "field_present" do
    test "pass" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"name":"Bob"})}),
                 %{"type" => "field_present", "path" => ["name"]}
               )
    end

    test "fail on missing" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"name":"Bob"})}),
                 %{"type" => "field_present", "path" => ["age"]}
               )
    end

    test "fail (not crash) on wrong-shaped path into scalar" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{raw_text: ~s({"name":"Bob"})}),
                 %{"type" => "field_present", "path" => ["name", "deeper"]}
               )
    end
  end

  describe "list_min_length" do
    test "pass" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"xs" => [1, 2, 3]}}),
                 %{"type" => "list_min_length", "path" => ["xs"], "min" => 2}
               )
    end

    test "fail when too short" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"xs" => [1]}}),
                 %{"type" => "list_min_length", "path" => ["xs"], "min" => 2}
               )
    end

    test "fail (not crash) when path is not a list" do
      assert {:fail, reason} =
               Assertions.run_assertion(
                 actual(%{output: %{"xs" => "nope"}}),
                 %{"type" => "list_min_length", "path" => ["xs"], "min" => 1}
               )

      assert reason =~ "not a list"
    end

    test "fail (not crash) on missing path" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{output: %{}}),
                 %{"type" => "list_min_length", "path" => ["xs"], "min" => 1}
               )
    end
  end

  describe "numeric_range" do
    test "pass within bounds" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"score" => 0.7}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0, "max" => 1}
               )
    end

    test "pass with unbounded upper" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"score" => 999}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0}
               )
    end

    test "pass with numeric string value" do
      assert {:pass, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"score" => "42"}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0, "max" => 100}
               )
    end

    test "fail below min" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"score" => -1}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0, "max" => 1}
               )
    end

    test "fail above max" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"score" => 5}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0, "max" => 1}
               )
    end

    test "fail (not crash) on non-numeric value" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{output: %{"score" => "abc"}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0}
               )
    end

    test "fail (not crash) on missing path" do
      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(%{output: %{}}),
                 %{"type" => "numeric_range", "path" => ["score"], "min" => 0}
               )
    end
  end

  describe "custom" do
    test "pass via registry" do
      registry = %{"always_pass" => fn _actual -> {:pass, :ok} end}

      assert {:pass, :ok} =
               Assertions.run_assertion(
                 actual(),
                 %{"type" => "custom", "evaluator" => "always_pass"},
                 registry
               )
    end

    test "fail via registry" do
      registry = %{"always_fail" => fn _actual -> {:fail, "nope"} end}

      assert {:fail, "nope"} =
               Assertions.run_assertion(
                 actual(),
                 %{"type" => "custom", "evaluator" => "always_fail"},
                 registry
               )
    end

    test "unknown evaluator name" do
      assert {:fail, reason} =
               Assertions.run_assertion(
                 actual(),
                 %{"type" => "custom", "evaluator" => "missing"},
                 %{}
               )

      assert reason =~ "unknown custom evaluator"
    end

    test "evaluator returning bad shape is a clean fail" do
      registry = %{"bad" => fn _actual -> :whatever end}

      assert {:fail, _} =
               Assertions.run_assertion(
                 actual(),
                 %{"type" => "custom", "evaluator" => "bad"},
                 registry
               )
    end

    test "evaluator that raises is caught as a fail" do
      registry = %{"boom" => fn _actual -> raise "kaboom" end}

      assert {:fail, reason} =
               Assertions.run_assertion(
                 actual(),
                 %{"type" => "custom", "evaluator" => "boom"},
                 registry
               )

      assert reason =~ "assertion raised"
    end
  end

  describe "dispatcher robustness" do
    test "unknown assertion type is a clean fail" do
      assert {:fail, reason} = Assertions.run_assertion(actual(), %{"type" => "does_not_exist"})
      assert reason =~ "unknown assertion type"
    end

    test "missing type key is a clean fail" do
      assert {:fail, _} = Assertions.run_assertion(actual(), %{"substring" => "x"})
    end

    test "malformed param (missing required) never raises" do
      assert {:fail, _} = Assertions.run_assertion(actual(), %{"type" => "contains"})

      assert {:fail, _} =
               Assertions.run_assertion(actual(), %{
                 "type" => "field_equals",
                 "path" => "not-a-list"
               })

      assert {:fail, _} = Assertions.run_assertion(actual(), %{"type" => "numeric_range"})
    end

    test "non-map assertion is a clean fail" do
      assert {:fail, _} = Assertions.run_assertion(actual(), "not a map")
      assert {:fail, _} = Assertions.run_assertion(actual(), 123)
    end

    test "atom-keyed spec is tolerated" do
      spec = %{"substring" => "hell"} |> Map.put(:type, "contains")

      assert {:pass, _} = Assertions.run_assertion(actual(%{raw_text: "hello"}), spec)
    end
  end

  describe "property: run_assertion/3 never raises" do
    property "arbitrary assertion maps degrade gracefully" do
      type_gen =
        StreamData.member_of([
          "response_not_empty",
          "valid_json",
          "matches_json_schema",
          "contains",
          "not_contains",
          "regex",
          "exact_match",
          "field_equals",
          "field_present",
          "list_min_length",
          "numeric_range",
          "custom",
          "totally_unknown"
        ])

      value_gen =
        StreamData.one_of([
          StreamData.integer(),
          StreamData.boolean(),
          StreamData.string(:printable),
          StreamData.list_of(StreamData.integer(), max_length: 3),
          StreamData.constant(nil),
          StreamData.constant(%{"nested" => [1, 2]})
        ])

      param_key_gen =
        StreamData.member_of([
          "substring",
          "pattern",
          "expected",
          "path",
          "min",
          "max",
          "schema",
          "evaluator",
          "junk"
        ])

      assertion_gen =
        StreamData.bind(type_gen, fn type ->
          StreamData.map(
            StreamData.map_of(param_key_gen, value_gen, max_length: 4),
            fn params -> Map.put(params, "type", type) end
          )
        end)

      actual_gen =
        StreamData.fixed_map(%{
          output: value_gen,
          raw_text: StreamData.string(:printable),
          latency_ms: StreamData.integer(0..1000),
          usage: StreamData.constant(%{}),
          valid?: StreamData.boolean()
        })

      check all(
              assertion <- assertion_gen,
              actual <- actual_gen,
              max_runs: 500
            ) do
        result = Assertions.run_assertion(actual, assertion, %{})

        assert match?({:pass, _}, result) or
                 match?({:fail, reason} when is_binary(reason), result)
      end
    end
  end
end
