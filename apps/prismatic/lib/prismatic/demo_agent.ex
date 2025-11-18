defmodule Prismatic.DemoAgent.Fast do
  @moduledoc """
  Fast demo agent for testing the orchestration system.
  Responds quickly with success to test basic functionality.
  """

  @spec call(term(), term()) :: term()
  def call(input, opts \\ []) do
    # Simulate quick processing
    Process.sleep(Enum.random(20..100))

    # Extract agent configuration if provided
    agent_id = Keyword.get(opts, :agent_id, "fast-default")

    response = %{
      "status" => "success",
      "agent_id" => agent_id,
      "input_received" => input,
      "processing_time_ms" => Enum.random(20..100),
      "response" => "Fast processing completed successfully"
    }

    {:ok, response}
  end
end

defmodule Prismatic.DemoAgent.Slow do
  @moduledoc """
  Slow demo agent for testing timeout and retry mechanisms.
  Sometimes succeeds after longer processing, sometimes fails.
  """

  @spec call(term(), term()) :: term()
  def call(input, opts \\ []) do
    # Simulate slow processing with variability
    processing_time = Enum.random(200..800)
    Process.sleep(processing_time)

    agent_id = Keyword.get(opts, :agent_id, "slow-default")

    # 20% chance of failure to test retry logic
    if :rand.uniform(100) <= 20 do
      {:error,
       %{
         reason: "simulated_failure",
         agent_id: agent_id,
         processing_time_ms: processing_time,
         message: "Random failure for testing retry mechanisms"
       }}
    else
      response = %{
        "status" => "success",
        "agent_id" => agent_id,
        "input_received" => input,
        "processing_time_ms" => processing_time,
        "response" => "Slow processing completed after #{processing_time}ms",
        "complexity_score" => :rand.uniform(100)
      }

      {:ok, response}
    end
  end
end

defmodule Prismatic.DemoAgent.Timeout do
  @moduledoc """
  Agent designed to test timeout mechanisms.
  Takes longer than typical timeout values.
  """

  @spec call(term(), term()) :: term()
  def call(input, opts \\ []) do
    ttl_ms = Keyword.get(opts, :ttl_ms, 30_000)
    agent_id = Keyword.get(opts, :agent_id, "timeout-default")

    # Sleep for longer than typical timeout
    timeout_sleep = round(ttl_ms * 1.5)
    Process.sleep(timeout_sleep)

    # This should never execute if timeout works correctly
    response = %{
      "status" => "unexpected_success",
      "agent_id" => agent_id,
      "input_received" => input,
      "processing_time_ms" => timeout_sleep,
      "response" => "This should not happen - timeout mechanism failed"
    }

    {:ok, response}
  end
end

defmodule Prismatic.DemoAgent.Variable do
  @moduledoc """
  Agent with variable behavior based on input.
  Used to test different performance characteristics.
  """

  @spec call(term(), term()) :: term()
  def call(input, opts \\ []) do
    agent_id = Keyword.get(opts, :agent_id, "variable-default")

    # Behavior based on input
    case input do
      %{"mode" => "fast"} ->
        Process.sleep(50)
        {:ok, %{"result" => "fast_mode", "latency" => 50}}

      %{"mode" => "slow"} ->
        Process.sleep(500)
        {:ok, %{"result" => "slow_mode", "latency" => 500}}

      %{"mode" => "error"} ->
        {:error, %{reason: "intentional_error", input: input}}

      %{"mode" => "random"} ->
        latency = Enum.random(50..1000)
        Process.sleep(latency)

        if latency > 800 do
          {:error, %{reason: "high_latency_failure", latency: latency}}
        else
          {:ok, %{"result" => "random_success", "latency" => latency}}
        end

      _ ->
        # Default behavior
        Process.sleep(100)
        {:ok, %{"result" => "default", "input" => input, "agent_id" => agent_id}}
    end
  end
end
