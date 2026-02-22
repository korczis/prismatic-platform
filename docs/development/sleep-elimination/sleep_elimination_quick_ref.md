# Process.sleep Elimination - Quick Reference

**Purpose**: Fast lookup for refactoring blocking Process.sleep to non-blocking patterns

## Decision Tree

```
Found Process.sleep?
├─ In test/ directory? → KEEP (test helpers acceptable)
├─ In mock module? → KEEP (simulation acceptable)
├─ In mix task? → REVIEW (CLI tools often acceptable)
└─ In lib/ production code?
   ├─ Retry logic? → Use Pattern 1 (Retry with Backoff)
   ├─ Rate limiting? → Use Pattern 2 (Rate Limiting)
   ├─ Health checks? → Use Pattern 3 (Periodic Checks)
   └─ Stabilization? → Use Pattern 4 (Stabilization Waits)
```

## Quick Patterns

### Pattern 1: Retry with Exponential Backoff

**One-Liner**: Replace recursive sleep with scheduled retry messages

```elixir
# BAD (Blocking)
def retry(fun, n) when n > 1 do
  case fun.() do
    {:error, _} -> Process.sleep(1000); retry(fun, n-1)
    result -> result
  end
end

# GOOD (Non-Blocking)
def retry(fun, n) when n > 1 do
  case fun.() do
    {:error, reason} -> {:error, {:retry_needed, fun, n-1, reason}}
    result -> result
  end
end

def handle_info({:retry, fun, n, from}, state) do
  backoff = calculate_backoff(n)
  Process.send_after(self(), {:retry, fun, n, from}, backoff)
  {:noreply, state}
end
```

### Pattern 2: Rate Limiting

**One-Liner**: Track last request time, schedule if too soon

```elixir
# BAD (Blocking)
def request(url) do
  result = HTTP.get(url)
  Process.sleep(1000)  # Rate limit
  result
end

# GOOD (Non-Blocking)
def handle_call({:request, url}, from, %{last_request: last} = state) do
  now = System.monotonic_time(:millisecond)
  wait = max(0, 1000 - (now - (last || 0)))

  if wait == 0 do
    {:reply, HTTP.get(url), %{state | last_request: now}}
  else
    Process.send_after(self(), {:execute, url, from}, wait)
    {:noreply, state}
  end
end

def handle_info({:execute, url, from}, state) do
  GenServer.reply(from, HTTP.get(url))
  {:noreply, %{state | last_request: System.monotonic_time(:millisecond)}}
end
```

### Pattern 3: Periodic Health Checks

**One-Liner**: Schedule self-messages instead of looping with sleep

```elixir
# BAD (Blocking loop)
def monitor_loop do
  check_health()
  Process.sleep(30_000)
  monitor_loop()
end

# GOOD (Self-scheduling)
def init(_) do
  schedule_check()
  {:ok, %{}}
end

defp schedule_check, do: Process.send_after(self(), :check, 30_000)

def handle_info(:check, state) do
  check_health()
  schedule_check()
  {:noreply, state}
end
```

### Pattern 4: Stabilization Waits

**One-Liner**: Poll with scheduled checks instead of sleeping

```elixir
# BAD (Blocking wait)
def wait_for_stability do
  if not stable?() do
    Process.sleep(5000)
    wait_for_stability()
  end
  :ok
end

# GOOD (Scheduled polling)
def handle_call(:wait_stability, from, state) do
  Process.send_after(self(), {:check_stability, from, 0}, 5000)
  {:noreply, state}
end

def handle_info({:check_stability, from, count}, state) do
  if stable?() or count > 12 do
    GenServer.reply(from, if(stable?(), do: :ok, else: {:error, :timeout}))
  else
    Process.send_after(self(), {:check_stability, from, count + 1}, 5000)
  end
  {:noreply, state}
end
```

## Refactoring Checklist

### Before Refactoring
- [ ] Identify which pattern applies
- [ ] Note current sleep duration and frequency
- [ ] Check if GenServer or other OTP behavior
- [ ] Review surrounding error handling

### During Refactoring
- [ ] Replace sleep with signal/return value
- [ ] Add schedule function with backoff calculation
- [ ] Add handle_info callback for scheduled work
- [ ] Use GenServer.reply/2 for async responses
- [ ] Add telemetry events
- [ ] Handle edge cases (timeout, max attempts)

### After Refactoring
- [ ] Compile without warnings
- [ ] Run tests
- [ ] Verify non-blocking (check with :observer)
- [ ] Monitor telemetry in dev
- [ ] Update docs if needed

## Common Mistakes

### ❌ Mistake 1: Forgetting to reply
```elixir
def handle_call({:request, url}, from, state) do
  Process.send_after(self(), {:execute, url}, 1000)
  {:noreply, state}  # ❌ Caller will hang forever!
end
```

### ✅ Fix: Store `from` and reply later
```elixir
def handle_call({:request, url}, from, state) do
  Process.send_after(self(), {:execute, url, from}, 1000)
  {:noreply, state}
end

def handle_info({:execute, url, from}, state) do
  GenServer.reply(from, HTTP.get(url))  # ✅ Reply to caller
  {:noreply, state}
end
```

### ❌ Mistake 2: Blocking in handle_info
```elixir
def handle_info(:retry, state) do
  Process.sleep(1000)  # ❌ Still blocking!
  do_retry()
  {:noreply, state}
end
```

### ✅ Fix: Schedule next message
```elixir
def handle_info(:retry, state) do
  Process.send_after(self(), :execute_retry, 1000)  # ✅ Non-blocking
  {:noreply, state}
end
```

### ❌ Mistake 3: No backoff cap
```elixir
def backoff(attempt), do: :math.pow(2, attempt) * 1000  # ❌ Unbounded!
```

### ✅ Fix: Cap maximum delay
```elixir
def backoff(attempt) do
  min(:math.pow(2, attempt) * 100, 5000)  # ✅ Max 5 seconds
  |> round()
end
```

### ❌ Mistake 4: No jitter
```elixir
def backoff(attempt), do: :math.pow(2, attempt) * 1000  # ❌ Synchronized!
```

### ✅ Fix: Add jitter
```elixir
def backoff(attempt) do
  base = :math.pow(2, attempt) * 100
  jitter = :rand.uniform(div(base, 5))  # ✅ 0-20% randomness
  round(base + jitter)
end
```

## Telemetry Template

```elixir
# Before scheduling
:telemetry.execute(
  [:app, :operation, :scheduled],
  %{delay_ms: delay, attempt: attempt},
  %{module: __MODULE__, operation_id: id}
)

# After execution
:telemetry.execute(
  [:app, :operation, :completed],
  %{duration_ms: duration},
  %{module: __MODULE__, result: result}
)
```

## Verification Commands

```bash
# Check for remaining sleep calls
grep -r "Process\.sleep\|:timer\.sleep" apps/*/lib | \
  grep -v "test\|mock\|mix/tasks" | wc -l

# Compile with zero warnings
mix clean && mix compile --warnings-as-errors --force

# Run tests
mix test

# Check quality gates
mix credo --strict && mix quality.gates
```

## Performance Comparison

| Scenario | Blocking (sleep) | Non-Blocking (handle_info) | Speedup |
|----------|------------------|----------------------------|---------|
| Single retry | 1 req/sec | 1000 req/sec | 1000x |
| Rate limiting | 1 req/sec | 50 req/sec | 50x |
| Health checks | N/A (dedicated process) | 0 overhead | ∞ |
| Stabilization | Blocks caller | Async response | Instant |

## Example Files

### Completed Refactoring
- `apps/prismatic_agents/lib/prismatic_agents/coordination/task_router.ex`

### High Priority Next
1. `apps/prismatic_crawler/lib/prismatic_crawler/czech_registry_crawler.ex` (9 sleeps)
2. `apps/social_fb/lib/social_fb/client.ex` (4 sleeps)
3. `apps/prismatic_property_intelligence/lib/prismatic_property_intelligence/cuzk_client.ex` (2 sleeps)

## Key Takeaways

1. **Process.sleep blocks GenServer** - No messages processed during sleep
2. **handle_info + send_after = Non-blocking** - Process available for other work
3. **Always cap backoff** - Prevent infinite delays
4. **Add jitter** - Prevent thundering herd
5. **Use GenServer.reply/2** - Reply to caller after scheduled work
6. **Emit telemetry** - Track scheduled operations

## Quick Command

```bash
# Find sleep in file and suggest pattern
grep -n "Process\.sleep" <file> && \
  echo "Context:" && \
  grep -B5 -A5 "Process\.sleep" <file> && \
  echo "\nSuggested pattern: See quick_ref.md"
```

## Resources

- **Full Report**: `tmp/self/sleep_elimination_report.md`
- **Inventory**: `tmp/self/sleep_elimination_inventory.md`
- **Summary**: `tmp/self/sleep_elimination_summary.md`
- **This Quick Ref**: `tmp/self/sleep_elimination_quick_ref.md`

---

**Keep this doc open while refactoring for fast pattern lookup!**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
