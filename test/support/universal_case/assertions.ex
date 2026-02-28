defmodule Prismatic.UniversalCase.Assertions do
  @moduledoc """
  Common assertions for Prismatic tests.
  Eliminates need for placeholder `assert true` patterns.
  """

  import ExUnit.Assertions

  @doc """
  Assert condition eventually becomes true within timeout.
  Replaces placeholder `assert true` patterns.

  ## Examples

      assert_eventually(fn -> agent_ready?() end)
      assert_eventually(fn -> pattern_propagated?(id) end, timeout: 10_000)
  """
  def assert_eventually(fun, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    interval = Keyword.get(opts, :interval, 100)
    deadline = System.monotonic_time(:millisecond) + timeout

    do_assert_eventually(fun, interval, deadline, opts)
  end

  defp do_assert_eventually(fun, interval, deadline, opts) do
    case fun.() do
      true -> :ok
      {:ok, _} -> :ok
      false ->
        if System.monotonic_time(:millisecond) < deadline do
          Process.sleep(interval)
          do_assert_eventually(fun, interval, deadline, opts)
        else
          error_msg = Keyword.get(opts, :error, "Condition not met within timeout")
          flunk(error_msg)
        end
      {:error, reason} ->
        flunk("Condition failed: #{inspect(reason)}")
    end
  end

  @doc """
  Assert that a function raises a specific exception with message pattern.
  """
  def assert_raises_with_message(exception, message_pattern, fun) do
    error = assert_raise(exception, fun)
    assert error.message =~ message_pattern,
           "Expected message to match #{inspect(message_pattern)}, got: #{inspect(error.message)}"
    error
  end

  @doc """
  Assert map contains expected keys with matching values.
  """
  def assert_map_contains(map, expected) when is_map(map) and is_map(expected) do
    Enum.each(expected, fn {key, value} ->
      assert Map.has_key?(map, key), "Expected key #{inspect(key)} not found in #{inspect(Map.keys(map))}"

      actual_value = Map.get(map, key)
      case value do
        fun when is_function(fun, 1) ->
          assert fun.(actual_value), "Key #{inspect(key)}: assertion failed for #{inspect(actual_value)}"
        expected_val ->
          assert actual_value == expected_val,
                 "Key #{inspect(key)}: expected #{inspect(expected_val)}, got #{inspect(actual_value)}"
      end
    end)
  end

  @doc """
  Assert list contains all expected items.
  """
  def assert_list_contains(list, expected) when is_list(list) and is_list(expected) do
    missing = expected -- list
    assert missing == [], "Missing expected items: #{inspect(missing)}"
  end

  @doc """
  Assert operation completes within duration (performance test).
  """
  def assert_completes_within(duration_ms, fun) do
    start = System.monotonic_time(:millisecond)
    result = fun.()
    elapsed = System.monotonic_time(:millisecond) - start

    assert elapsed <= duration_ms,
           "Operation took #{elapsed}ms, expected <= #{duration_ms}ms"

    result
  end

  @doc """
  Assert operation completes between min and max duration.
  """
  def assert_duration_between(min_ms, max_ms, fun) do
    start = System.monotonic_time(:millisecond)
    result = fun.()
    elapsed = System.monotonic_time(:millisecond) - start

    assert elapsed >= min_ms and elapsed <= max_ms,
           "Operation took #{elapsed}ms, expected between #{min_ms}ms and #{max_ms}ms"

    result
  end

  @doc """
  Assert GenServer state matches expected pattern.
  """
  def assert_genserver_state(pid, expected_pattern) do
    state = :sys.get_state(pid)
    assert_map_contains(state, expected_pattern)
    state
  end

  @doc """
  Assert ETS table contains expected data.
  """
  def assert_ets_contains(table, key, expected_value) do
    case :ets.lookup(table, key) do
      [{^key, actual_value}] ->
        assert actual_value == expected_value,
               "ETS #{table}[#{inspect(key)}]: expected #{inspect(expected_value)}, got #{inspect(actual_value)}"
      [] ->
        flunk("ETS #{table} does not contain key #{inspect(key)}")
      other ->
        flunk("Unexpected ETS lookup result: #{inspect(other)}")
    end
  end

  @doc """
  Assert telemetry event was emitted with expected measurements.
  """
  def assert_telemetry_event(event_name, expected_measurements \\ %{}, expected_metadata \\ %{}) do
    ref = :telemetry_test.attach_event_handlers(self(), [event_name])

    receive do
      {[:telemetry, :event], ^ref, ^event_name, measurements, metadata} ->
        assert_map_contains(measurements, expected_measurements)
        assert_map_contains(metadata, expected_metadata)
        :ok
    after 5_000 ->
      flunk("Telemetry event #{inspect(event_name)} not received within 5 seconds")
    end
  end

  @doc """
  Skip test with clear reason - replaces `assert true` placeholders.

  ## Usage

      test "complex integration" do
        skip_pending("Waiting for upstream API changes")
      end
  """
  defmacro skip_pending(reason) do
    quote do
      ExUnit.Case.register_attribute(__ENV__, :tag)
      @tag :skip
      ExUnit.Callbacks.setup_all do
        {:ok, skip_reason: unquote(reason)}
      end

      # This will be skipped due to @tag :skip
      :ok
    end
  end

  @doc """
  Assert mycelial pattern was propagated successfully.
  """
  def assert_pattern_propagated(pattern_id, target_domain, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    assert_eventually(
      fn -> pattern_exists_in_domain?(pattern_id, target_domain) end,
      timeout: timeout,
      error: "Pattern #{pattern_id} was not propagated to #{target_domain}"
    )
  end

  @doc """
  Assert emergence behavior was detected.
  """
  def assert_emergence_detected(behavior_type, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)

    assert_eventually(
      fn ->
        case Prismatic.Mycelium.Commander.get_emergent_patterns() do
          {:ok, patterns} -> Enum.any?(patterns, &(&1.type == behavior_type))
          _ -> false
        end
      end,
      timeout: timeout,
      error: "Emergence behavior #{behavior_type} not detected"
    )
  end

  defp pattern_exists_in_domain?(pattern_id, domain) do
    case Prismatic.Mycelium.PatternRegistry.get(domain, pattern_id) do
      {:ok, _} -> true
      _ -> false
    end
  rescue
    _ -> false
  end
end
