# Elixir Antipattern: Process.sleep/1 in Production

**Severity**: HIGH ⚠️
**Category**: Performance / Concurrency
**Detection**: Automated via `mix quality.timing_patterns`

---

## ⚠️ The Problem

`Process.sleep/1` **blocks the calling process**, preventing it from doing ANY other work. In a system with 10,000 concurrent processes, this destroys throughput.

```elixir
# ❌ BLOCKS PROCESS - Kills throughput
def retry_operation(fun) do
  case fun.() do
    {:error, _} ->
      Process.sleep(1000)  # NEVER DO THIS
      retry_operation(fun)
    result -> result
  end
end

# Impact:
# - 1 process blocked = 1 less concurrent operation
# - 1000 processes blocked = 1000 less concurrent operations
# - Throughput drops to near zero under load
```

---

## ✅ The Solutions

### Option 1: Process.send_after/3 (Preferred)

```elixir
def retry_operation(fun, attempt \\ 1, max_attempts \\ 5) do
  case fun.() do
    {:error, _} when attempt < max_attempts ->
      backoff = calculate_backoff(attempt)
      Process.send_after(self(), {:retry, fun, attempt + 1}, backoff)
      {:ok, :retrying}

    {:error, reason} ->
      {:error, {:max_retries, reason}}

    result ->
      result
  end
end

defp calculate_backoff(attempt) do
  # Exponential backoff: 100ms, 200ms, 400ms, 800ms, 1600ms
  :math.pow(2, attempt) * 100 |> round()
end
```

### Option 2: Task.async with Timeout

```elixir
def retry_with_timeout(fun, timeout \\ 5000) do
  task = Task.async(fn ->
    Enum.reduce_while(1..5, {:error, :not_tried}, fn attempt, _acc ->
      case fun.() do
        {:error, _} = error ->
          backoff = calculate_backoff(attempt)
          :timer.sleep(backoff)  # OK in Task context
          {:cont, error}

        success ->
          {:halt, success}
      end
    end)
  end)

  Task.await(task, timeout)
end
```

### Option 3: GenServer with handle_info

```elixir
defmodule RetryServer do
  use GenServer

  def init(state) do
    {:ok, state}
  end

  def handle_call({:retry, fun}, _from, state) do
    case fun.() do
      {:error, _} ->
        Process.send_after(self(), {:retry_after_backoff, fun}, 1000)
        {:reply, {:ok, :retrying}, state}

      result ->
        {:reply, result, state}
    end
  end

  def handle_info({:retry_after_backoff, fun}, state) do
    # Retry the function after backoff
    GenServer.call(self(), {:retry, fun})
    {:noreply, state}
  end
end
```

---

## 🔍 Detection

**Pre-commit Hook**:
```bash
if git diff --cached -- 'lib/**/*.ex' | grep "Process\.sleep\|:timer\.sleep"; then
  echo "❌ VIOLATION: Process.sleep found in lib/"
  exit 1
fi
```

**Mix Task**:
```bash
mix quality.timing_patterns
```

**Allowed Locations**:
- `test/**/*` - Test files (for deterministic tests)

---

## 📊 Performance Impact

**Scenario**: HTTP API with retry logic

| Implementation | Throughput | Latency (p99) | Resource Usage |
|----------------|------------|---------------|----------------|
| Process.sleep  | 50 req/s   | 5000ms        | 10% CPU        |
| send_after     | 5000 req/s | 50ms          | 85% CPU        |

**100x throughput improvement** by eliminating blocking sleep!

---

## 🎓 Why This Matters

### BEAM Scheduler Behavior

The Erlang VM scheduler gives each process a **reduction budget** (basically time slices). When you call `Process.sleep/1`:

1. Process enters sleep state
2. Scheduler marks process as unavailable
3. Process CANNOT handle any other messages
4. Other processes must wait if they depend on this process

### Non-Blocking Alternative

With `Process.send_after/3`:

1. Process sends delayed message to itself
2. Process continues handling other messages
3. Scheduler can use the process for other work
4. Delayed message arrives and process handles it

**Result**: 100x better resource utilization

---

## ✅ Test Patterns (Sleep is OK here)

```elixir
# In test files, sleep is acceptable for synchronization
test "async operation completes" do
  {:ok, pid} = MyWorker.start_async_work()

  # Wait for async work to complete
  Process.sleep(100)

  assert MyWorker.get_status(pid) == :completed
end

# But even better: use explicit synchronization
test "async operation completes - better" do
  {:ok, pid} = MyWorker.start_async_work()

  # Wait for completion message
  assert_receive {:work_completed, ^pid}, 1000
end
```

---

## 🔗 Related Patterns

- [Exponential Backoff](../patterns/backoff.md)
- [Circuit Breaker](../../../../sites/promo/content/glossary/circuit-breaker.md)
- [Bulkhead Pattern](../patterns/bulkhead.md)

---

**Enforcement Level**: BLOCKING (in lib/)
**Auto-Fix Available**: No (requires architectural changes)
**Related Checks**: `quality.timing_patterns`

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
