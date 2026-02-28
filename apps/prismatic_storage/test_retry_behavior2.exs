# Test Retry library behavior with error tuples
import Retry
alias Retry.DelayStreams

IO.puts("Test 2: Returning error tuples")
counter = :counters.new(1, [])

result = retry with: 
  DelayStreams.exponential_backoff(10)
  |> Stream.take(2),
  rescue_only: [RuntimeError] do
  :counters.add(counter, 1, 1)
  count = :counters.get(counter, 1)
  IO.puts("Attempt #{count}")
  
  if count < 3 do
    raise RuntimeError, "test error"
  else
    {:ok, "success"}
  end
after
  result -> 
    IO.puts("After clause: #{inspect(result)}")
    result
else
  error ->
    IO.puts("Else clause: #{inspect(error)}")
    {:error, :failed}
end

IO.puts("Result: #{inspect(result)}")
IO.puts("Counter: #{:counters.get(counter, 1)}")
