defmodule PrismaticTestVersioning.TestCase do
  @moduledoc """
  ExUnit test case helper for versioned fixtures.

  Provides macros and helpers for easily using versioned fixtures in tests.

  ## Usage

      defmodule MyTest do
        use PrismaticTestVersioning.TestCase, version: "v1"

        @tag fixture: "osint-ares-001"
        test "ARES company lookup", %{fixture: fixture} do
          assert fixture["id"] == "osint-ares-001"
          # Test implementation using fixture input/expected
        end
      end

  ## Features

  - Automatic fixture loading on setup
  - Fixture injection via test context
  - Automatic result recording
  - Support for tags-based fixture selection
  """

  use ExUnit.CaseTemplate

  alias PrismaticTestVersioning.{Enforcement, Loader}

  using opts do
    version = Keyword.get(opts, :version, "v1")

    quote do
      import PrismaticTestVersioning.TestCase

      @version unquote(version)

      setup context do
        # Load version if not already loaded
        {:ok, _} = Loader.load_version(@version)

        # Clear enforcement for fresh test run
        if Map.get(context, :clear_enforcement) != false do
          Enforcement.clear()
        end

        # Load specific fixture if tagged
        fixture =
          case Map.get(context, :fixture) do
            nil ->
              nil

            fixture_id when is_binary(fixture_id) ->
              {:ok, f} = PrismaticTestVersioning.get_fixture(@version, :queries, fixture_id)
              f

            {type, fixture_id} ->
              {:ok, f} = PrismaticTestVersioning.get_fixture(@version, type, fixture_id)
              f
          end

        {:ok, fixture: fixture, version: @version}
      end

      # Record result after each test
      setup context do
        on_exit(fn ->
          if Map.get(context, :fixture) do
            fixture_id =
              case Map.get(context, :fixture) do
                id when is_binary(id) -> id
                {_type, id} -> id
              end

            # Determine pass/fail from test result
            # This is a simplified approach - actual implementation would hook into ExUnit
            :ok
          end
        end)

        :ok
      end
    end
  end

  @doc """
  Macro for defining fixture-based tests with automatic result recording.

  ## Example

      fixture_test "osint-ares-001", "tests ARES lookup" do
        assert fixture["input"]["ico"] == "12345678"
      end
  """
  defmacro fixture_test(fixture_id, description, _opts \\ [], do: block) do
    quote do
      @tag fixture: unquote(fixture_id)
      test unquote(description), context do
        var!(fixture) = context.fixture
        start_time = System.monotonic_time(:millisecond)

        try do
          unquote(block)

          # Record pass
          duration = System.monotonic_time(:millisecond) - start_time

          PrismaticTestVersioning.record_result(unquote(fixture_id), :pass, %{
            duration_ms: duration,
            description: unquote(description)
          })
        rescue
          e ->
            # Record fail
            duration = System.monotonic_time(:millisecond) - start_time

            PrismaticTestVersioning.record_result(unquote(fixture_id), :fail, %{
              duration_ms: duration,
              description: unquote(description),
              error: Exception.message(e),
              error_type: e.__struct__
            })

            reraise e, __STACKTRACE__
        end
      end
    end
  end

  @doc """
  Runs a scenario fixture step by step.

  ## Example

      test "due diligence workflow" do
        {:ok, scenario} = get_scenario("scenario-due-diligence-001")
        {:ok, results} = run_scenario(scenario, &execute_step/2)
        assert results.all_passed?
      end
  """
  @spec run_scenario(map(), (map(), map() -> {:ok, map()} | {:error, term()})) ::
          {:ok, map()} | {:error, term()}
  def run_scenario(scenario, step_executor) when is_map(scenario) and is_function(step_executor, 2) do
    steps = scenario["steps"] || []

    initial_state = %{
      scenario_id: scenario["id"],
      step_results: [],
      saved_data: %{},
      all_passed: true
    }

    result =
      Enum.reduce_while(steps, initial_state, fn step, state ->
        # Replace references to saved data in input
        input = resolve_references(step["input"] || %{}, state.saved_data)

        case step_executor.(step, input) do
          {:ok, output} ->
            # Save output if requested
            new_saved =
              if save_as = step["save_as"] do
                Map.put(state.saved_data, save_as, output)
              else
                state.saved_data
              end

            step_result = %{
              action: step["action"],
              status: :pass,
              output: output
            }

            {:cont, %{state | step_results: [step_result | state.step_results], saved_data: new_saved}}

          {:error, reason} ->
            if step["allow_failure"] do
              step_result = %{
                action: step["action"],
                status: :allowed_failure,
                error: reason
              }

              {:cont, %{state | step_results: [step_result | state.step_results]}}
            else
              step_result = %{
                action: step["action"],
                status: :fail,
                error: reason
              }

              {:halt, %{state | step_results: [step_result | state.step_results], all_passed: false}}
            end
        end
      end)

    {:ok, %{result | step_results: Enum.reverse(result.step_results)}}
  end

  @doc """
  Gets a scenario fixture by ID.
  """
  @spec get_scenario(String.t(), String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_scenario(scenario_id, version \\ "v1") do
    PrismaticTestVersioning.get_fixture(version, :scenarios, scenario_id)
  end

  @doc """
  Validates actual output against expected output from fixture.
  """
  @spec validate_output(map(), map()) :: :ok | {:error, list()}
  def validate_output(actual, expected) do
    errors = do_validate_output(actual, expected, [])

    if Enum.empty?(errors) do
      :ok
    else
      {:error, errors}
    end
  end

  # Private helpers

  defp resolve_references(input, saved_data) when is_map(input) do
    Enum.reduce(input, %{}, fn {key, value}, acc ->
      resolved = resolve_value(value, saved_data)
      Map.put(acc, key, resolved)
    end)
  end

  defp resolve_references(input, _saved_data), do: input

  defp resolve_value(value, saved_data) when is_binary(value) do
    # Check if value is a reference like "company_data.ico"
    if String.contains?(value, ".") do
      [ref | path] = String.split(value, ".")

      case Map.get(saved_data, ref) do
        nil -> value
        data -> get_in_path(data, path) || value
      end
    else
      Map.get(saved_data, value, value)
    end
  end

  defp resolve_value(value, saved_data) when is_map(value) do
    resolve_references(value, saved_data)
  end

  defp resolve_value(value, saved_data) when is_list(value) do
    Enum.map(value, &resolve_value(&1, saved_data))
  end

  defp resolve_value(value, _saved_data), do: value

  defp get_in_path(data, []), do: data

  defp get_in_path(data, [key | rest]) when is_map(data) do
    atom_key =
      try do
        String.to_existing_atom(key)
      rescue
        ArgumentError -> nil
      end

    case Map.get(data, key) || (atom_key && Map.get(data, atom_key)) do
      nil -> nil
      value -> get_in_path(value, rest)
    end
  end

  defp get_in_path(_, _), do: nil

  defp do_validate_output(_actual, nil, errors), do: errors
  defp do_validate_output(nil, _expected, errors), do: [{:missing_value, "actual is nil"} | errors]

  defp do_validate_output(actual, expected, errors) when is_map(actual) and is_map(expected) do
    Enum.reduce(expected, errors, fn {key, expected_value}, acc ->
      atom_key =
        try do
          String.to_existing_atom(key)
        rescue
          ArgumentError -> nil
        end

      actual_value = Map.get(actual, key) || (atom_key && Map.get(actual, atom_key))
      do_validate_field(key, actual_value, expected_value, acc)
    end)
  end

  defp do_validate_output(actual, expected, errors) when actual == expected, do: errors

  defp do_validate_output(actual, expected, errors) do
    [{:mismatch, "expected #{inspect(expected)}, got #{inspect(actual)}"} | errors]
  end

  defp do_validate_field(key, actual, expected, errors) when is_map(expected) do
    if Map.has_key?(expected, "rule") do
      validate_rule(key, actual, expected, errors)
    else
      do_validate_output(actual, expected, errors)
    end
  end

  defp do_validate_field(key, actual, expected, errors) do
    if actual == expected do
      errors
    else
      [{:field_mismatch, key, "expected #{inspect(expected)}, got #{inspect(actual)}"} | errors]
    end
  end

  defp validate_rule(key, actual, %{"rule" => "exact_match", "value" => value}, errors) do
    if actual == value do
      errors
    else
      [{:rule_failed, key, "exact_match", "expected #{inspect(value)}, got #{inspect(actual)}"} | errors]
    end
  end

  defp validate_rule(key, actual, %{"rule" => "one_of", "values" => values}, errors) do
    if actual in values do
      errors
    else
      [{:rule_failed, key, "one_of", "#{inspect(actual)} not in #{inspect(values)}"} | errors]
    end
  end

  defp validate_rule(key, actual, %{"rule" => "greater_than", "value" => value}, errors) do
    if is_number(actual) and actual > value do
      errors
    else
      [{:rule_failed, key, "greater_than", "#{inspect(actual)} not > #{inspect(value)}"} | errors]
    end
  end

  defp validate_rule(key, actual, %{"rule" => "is_array"} = rule, errors) do
    min_length = Map.get(rule, "min_length", 0)

    if is_list(actual) and length(actual) >= min_length do
      errors
    else
      [{:rule_failed, key, "is_array", "expected array with min #{min_length} items"} | errors]
    end
  end

  defp validate_rule(key, actual, %{"rule" => "is_present"}, errors) do
    if actual != nil do
      errors
    else
      [{:rule_failed, key, "is_present", "value is nil"} | errors]
    end
  end

  defp validate_rule(_key, _actual, _rule, errors), do: errors
end
