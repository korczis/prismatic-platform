# Test with atoms - need to catch the throw first
import Retry
alias Retry.DelayStreams

IO.puts("Test 3: Using atoms with catch")
counter = :counters.new(1, [])

result = try do
  retry with: 
    DelayStreams.exponential_backoff(10)
    |> Stream.take(2),
    atoms: [:timeout] do
    :counters.add(counter, 1, 1)
    count = :counters.get(counter, 1)
    IO.puts("Attempt #{count}")
    
    if count < 3 do
      throw(:timeout)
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
catch
  :throw, atom ->
    IO.puts("Caught throw: #{inspect(atom)}")
    {:error, :max_retries}
end

IO.puts("Result: #{inspect(result)}")
IO.puts("Counter: #{:counters.get(counter, 1)}")
