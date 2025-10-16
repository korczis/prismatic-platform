# Test custom retry logic
defmodule CustomRetry do
  alias Retry.DelayStreams
  
  def retry_op(fun, opts \\ []) do
    max_attempts = Keyword.get(opts, :max_attempts, 5)
    base_delay = Keyword.get(opts, :base_delay_ms, 100)
    max_delay = Keyword.get(opts, :max_delay_ms, 5000)
    
    retryable_errors = [:timeout, :connection_refused, :econnrefused]
    
    delays = DelayStreams.exponential_backoff(base_delay)
      |> DelayStreams.randomize()
      |> DelayStreams.cap(max_delay)
      |> Enum.take(max_attempts - 1)
    
    do_retry(fun, retryable_errors, [0 | delays], 1, max_attempts)
  end
  
  defp do_retry(fun, retryable_errors, [delay | rest], attempt, max_attempts) do
    if delay > 0, do: Process.sleep(delay)
    
    case fun.() do
      {:ok, _} = success ->
        success
        
      {:error, reason} ->
        if Enum.member?(retryable_errors, reason) and rest != [] do
          do_retry(fun, retryable_errors, rest, attempt + 1, max_attempts)
        else
          if Enum.member?(retryable_errors, reason) do
            {:error, :max_retries_exceeded}
          else
            {:error, reason}
          end
        end
        
      other ->
        other
    end
  end
  
  defp do_retry(_fun, _retryable_errors, [], _attempt, _max_attempts) do
    {:error, :max_retries_exceeded}
  end
end

# Test it
counter = :counters.new(1, [])

result = CustomRetry.retry_op(fn ->
  :counters.add(counter, 1, 1)
  count = :counters.get(counter, 1)
  IO.puts("Attempt #{count}")
  
  if count < 3 do
    {:error, :timeout}
  else
    {:ok, "success after #{count} attempts"}
  end
end, max_attempts: 5, base_delay_ms: 10)

IO.puts("Result: #{inspect(result)}")
IO.puts("Counter: #{:counters.get(counter, 1)}")
