defmodule Prismatic.System.SelfTest do
  @moduledoc """
  Self-test kernel for system health verification.

  Runs comprehensive health checks on core subsystems and provides
  deterministic verdicts for system awareness.
  """

  require Logger
  alias Prismatic.Kernel.{Blackboard, EventStore}

  @type check_result :: %{
          name: String.t(),
          ok?: boolean(),
          details: map(),
          duration_ms: non_neg_integer()
        }

  @type test_result :: %{
          checks: [check_result()],
          verdict: :green | :yellow | :red,
          duration_ms: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @doc """
  Run all health checks and return aggregated verdict.
  """
  @spec run() :: test_result()
  def run do
    start_time = System.monotonic_time(:millisecond)

    checks = [
      run_check("ecto_repo", &check_ecto_repo/0),
      run_check("pubsub_roundtrip", &check_pubsub/0),
      run_check("blackboard_write_read", &check_blackboard/0),
      run_check("openapi_reachable", &check_openapi/0)
    ]

    duration_ms = System.monotonic_time(:millisecond) - start_time
    verdict = calculate_verdict(checks)

    result = %{
      checks: checks,
      verdict: verdict,
      duration_ms: duration_ms,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :system, :self_test, :completed],
      %{duration_ms: duration_ms},
      %{verdict: verdict, checks: length(checks)}
    )

    # Store result
    store_result(result)

    result
  end

  @doc """
  Get the last self-test result.
  """
  @spec last_result() :: test_result() | nil
  def last_result do
    case Blackboard.get(:system_self_test, :last_result) do
      {:ok, result} -> result
      _ -> nil
    end
  end

  @doc """
  Get self-test history.
  """
  @spec history(limit :: non_neg_integer()) :: [test_result()]
  def history(limit \\ 10) do
    case Blackboard.get(:system_self_test, :history) do
      {:ok, history} -> Enum.take(history, limit)
      _ -> []
    end
  end

  # Private functions

  defp run_check(name, fun) do
    start = System.monotonic_time(:millisecond)

    {ok?, details} =
      try do
        case fun.() do
          :ok -> {true, %{status: "healthy"}}
          {:ok, details} -> {true, details}
          {:error, reason} -> {false, %{error: inspect(reason)}}
        end
      rescue
        e ->
          {false, %{error: Exception.message(e), type: e.__struct__}}
      end

    duration_ms = System.monotonic_time(:millisecond) - start

    # Emit telemetry for individual check
    :telemetry.execute(
      [:prismatic, :system, :self_test, :check],
      %{duration_ms: duration_ms},
      %{name: name, ok?: ok?}
    )

    %{
      name: name,
      ok?: ok?,
      details: details,
      duration_ms: duration_ms
    }
  end

  defp check_ecto_repo do
    # Check all configured repos
    repos = Application.get_env(:prismatic, :ecto_repos, [])

    results =
      Enum.map(repos, fn repo ->
        try do
          case repo.query("SELECT 1") do
            {:ok, _} -> {:ok, repo}
            error -> {:error, {repo, error}}
          end
        rescue
          e -> {:error, {repo, e}}
        end
      end)

    case Enum.filter(results, &match?({:error, _}, &1)) do
      [] ->
        {:ok, %{repos_checked: length(repos), all_healthy: true}}

      errors ->
        {:error, %{failed_repos: Enum.map(errors, fn {:error, {repo, _}} -> repo end)}}
    end
  end

  defp check_pubsub do
    pubsub = Prismatic.PubSub
    topic = "self_test:#{System.unique_integer()}"
    test_message = {:ping, self(), System.monotonic_time()}

    # Subscribe
    :ok = Phoenix.PubSub.subscribe(pubsub, topic)

    # Publish
    :ok = Phoenix.PubSub.broadcast(pubsub, topic, test_message)

    # Wait for message
    receive do
      ^test_message ->
        Phoenix.PubSub.unsubscribe(pubsub, topic)
        {:ok, %{roundtrip: "success"}}
    after
      1000 ->
        Phoenix.PubSub.unsubscribe(pubsub, topic)
        {:error, :timeout}
    end
  end

  defp check_blackboard do
    key = {:self_test, System.unique_integer()}
    value = %{test: true, timestamp: System.monotonic_time()}

    # Write
    case Blackboard.put(:system_self_test, key, value) do
      :ok ->
        # Read back
        case Blackboard.get(:system_self_test, key) do
          ^value ->
            # Cleanup
            Blackboard.delete(:system_self_test, key)
            {:ok, %{write_read: "success"}}

          nil ->
            {:error, {:read_failed, :not_found}}

          other ->
            {:error, {:value_mismatch, other}}
        end

      error ->
        {:error, {:write_failed, error}}
    end
  end

  defp check_openapi do
    # Check if OpenAPI endpoint is reachable
    base_url = Application.get_env(:prismatic_web, :openapi_url, "http://localhost:4000")
    url = "#{base_url}/api/openapi"

    case :httpc.request(:get, {String.to_charlist(url), []}, [{:timeout, 5000}], []) do
      {:ok, {{_, 200, _}, _, body}} ->
        # Try to parse as JSON to ensure it's valid OpenAPI spec
        case Jason.decode(body) do
          {:ok, %{"openapi" => version}} ->
            {:ok, %{status: "reachable", openapi_version: version}}

          _ ->
            {:ok, %{status: "reachable", note: "invalid OpenAPI format"}}
        end

      {:ok, {{_, status_code, _}, _, _}} ->
        {:error, {:http_error, status_code}}

      {:error, reason} ->
        {:error, {:connection_failed, reason}}
    end
  rescue
    _ -> {:error, :openapi_check_failed}
  end

  defp calculate_verdict(checks) do
    failed_count = Enum.count(checks, fn check -> not check.ok? end)
    total_count = length(checks)

    cond do
      failed_count == 0 -> :green
      failed_count >= div(total_count, 2) -> :red
      true -> :yellow
    end
  end

  defp store_result(result) do
    # Store last result
    Blackboard.put(:system_self_test, :last_result, result)

    # Update history (keep last 100)
    history =
      case Blackboard.get(:system_self_test, :history) do
        {:ok, hist} -> [result | hist] |> Enum.take(100)
        _ -> [result]
      end

    Blackboard.put(:system_self_test, :history, history)

    # Publish event
    EventStore.append("system.self_test", %{
      event_type: "self_test_completed",
      data: result,
      metadata: %{
        verdict: result.verdict,
        duration_ms: result.duration_ms
      }
    })
  end
end
