defmodule Prismatic.WebFetch.HttpClientTest do
  @moduledoc """
  Tests for the retrying HTTP client's public surface.

  This file was a generated stub — a malformed module name
  (`Prismatic.WebFetch.HttpClienttest`), `doctest`, and a "# Add your tests here"
  placeholder. The module's `@moduledoc` carried 302 `iex>` prompt lines of
  illustrative arithmetic over literal maps. Because a blank line starts a NEW
  doctest, blocks referencing `base_delay`, `attempt`, `response_template` or
  `metrics_template` from an earlier block could not see those bindings, so the
  test module failed to compile and nothing in it ever ran — silently, because a
  file that cannot compile reports no failures rather than an error.

  Those examples are now plain illustrative blocks (they exercised nothing in this
  module), and these are the real tests. Everything here stays off the network.
  """

  use ExUnit.Case, async: false

  @moduletag :unit

  alias Prismatic.WebFetch.HttpClient

  describe "get_metrics/0" do
    test "reports every counter the moduledoc describes" do
      metrics = HttpClient.get_metrics()

      for key <- [
            :total_requests,
            :successful_requests,
            :failed_requests,
            :retries_performed,
            :circuit_breaker_trips,
            :average_response_time
          ] do
        assert Map.has_key?(metrics, key), "metrics is missing #{inspect(key)}"
      end
    end

    test "counters are non-negative numbers" do
      metrics = HttpClient.get_metrics()

      for {key, value} <- metrics do
        assert is_number(value), "#{inspect(key)} is not a number: #{inspect(value)}"
        assert value >= 0, "#{inspect(key)} is negative: #{inspect(value)}"
      end
    end

    # REGRESSION (#2110): the two tests above pass on a counter that is
    # permanently 0 — the exact symptom of #2042, where the metrics table was
    # never created and get_counter/1 read 0 forever. A request must move them.
    # POST to a closed loopback port fails at connect without leaving the host,
    # and Req does not retry a POST; max_retries: 1 disables this client's retry.
    test "a failed request increments total_requests and failed_requests" do
      before = HttpClient.get_metrics()
      url = "http://127.0.0.1:1/http-client-metrics-#{System.unique_integer([:positive])}"

      assert {:error, _reason} = HttpClient.post(url, "", max_retries: 1, circuit_breaker: false)

      after_request = HttpClient.get_metrics()
      assert after_request.total_requests >= before.total_requests + 1
      assert after_request.failed_requests >= before.failed_requests + 1
    end
  end

  describe "circuit breaker state" do
    # REGRESSION: both public breaker functions read/deleted :http_circuit_breakers
    # without calling ensure_circuit_breaker_table/0 the way the metrics path calls
    # ensure_metrics_table/0, so either one raised
    #   ** (ArgumentError) the table identifier does not refer to an existing ETS table
    # when called before any HTTP request had been made in this VM. These tests run
    # in a fresh VM and would have caught it; the file could not compile, so nothing
    # in it ever ran.
    test "an untouched host reports a state from the declared vocabulary" do
      state = HttpClient.get_circuit_breaker_state("https://circuit-breaker-test.invalid")

      assert state in [:closed, :open, :half_open],
             "unexpected circuit breaker state: #{inspect(state)}"
    end

    test "resetting a breaker is idempotent and leaves it closed" do
      url = "https://circuit-breaker-reset.invalid"

      HttpClient.reset_circuit_breaker(url)
      HttpClient.reset_circuit_breaker(url)

      assert HttpClient.get_circuit_breaker_state(url) == :closed
    end
  end

  describe "public API shape" do
    test "the documented request functions are exported with their default arities" do
      # function_exported?/3 answers false for a module that is merely compiled but
      # not yet loaded, so load it first rather than asserting on load order.
      {:module, _} = Code.ensure_loaded(HttpClient)

      for {fun, arity} <- [get: 1, get: 2, post: 2, post: 3, put: 2, put: 3, delete: 1, delete: 2] do
        assert function_exported?(HttpClient, fun, arity),
               "HttpClient.#{fun}/#{arity} is not exported"
      end
    end
  end
end
