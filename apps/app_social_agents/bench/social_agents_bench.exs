# Social Agents Benchmarks
#
# Comprehensive benchmark suite for AppSocialAgents functionality following 3NL approach:
# - L1 (Logic): Agent state management, message passing, task distribution
# - L2 (Neural): Pattern recognition, adaptive scheduling, load balancing
# - L3 (Linguistic): Content processing, NLP pipelines, entity recognition
#
# Run with: mix run apps/social_agents/bench/social_agents_bench.exs
#
# Requirements: {:benchee, "~> 1.0"} in mix.exs

# =============================================================================
# Mock/Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule SocialAgentsBench.Helpers do
  @moduledoc """
  Helper functions for generating agent-related test data.
  """

  @platforms [:twitter, :facebook, :linkedin, :instagram, :tiktok, :youtube, :github]
  @agent_types [:analyzer, :monitor, :collector, :moderator, :scheduler, :coordinator]
  @task_priorities [:low, :medium, :high, :critical]
  @task_statuses [:pending, :running, :completed, :failed, :cancelled]

  def random_string(length \\ 16) do
    :crypto.strong_rand_bytes(length) |> Base.url_encode64() |> binary_part(0, length)
  end

  def random_platform, do: Enum.random(@platforms)
  def random_agent_type, do: Enum.random(@agent_types)
  def random_priority, do: Enum.random(@task_priorities)
  def random_status, do: Enum.random(@task_statuses)

  def generate_agent_id, do: "agent_#{random_string(8)}"
  def generate_task_id, do: "task_#{random_string(12)}"

  def generate_agent_config(opts \\ []) do
    %{
      id: opts[:id] || generate_agent_id(),
      type: opts[:type] || random_agent_type(),
      platform: opts[:platform] || random_platform(),
      status: opts[:status] || :idle,
      config: %{
        rate_limit: opts[:rate_limit] || 100,
        batch_size: opts[:batch_size] || 50,
        retry_attempts: opts[:retry_attempts] || 3,
        timeout: opts[:timeout] || 30_000
      },
      metrics: %{
        tasks_completed: :rand.uniform(1000),
        tasks_failed: :rand.uniform(100),
        avg_response_time: :rand.uniform(5000),
        uptime_seconds: :rand.uniform(86400)
      },
      created_at: DateTime.utc_now() |> DateTime.add(-:rand.uniform(86400), :second),
      last_active_at: DateTime.utc_now()
    }
  end

  def generate_task(opts \\ []) do
    %{
      id: opts[:id] || generate_task_id(),
      type: opts[:type] || Enum.random([:scrape, :analyze, :monitor, :notify, :aggregate]),
      platform: opts[:platform] || random_platform(),
      priority: opts[:priority] || random_priority(),
      status: opts[:status] || :pending,
      payload: opts[:payload] || generate_task_payload(),
      assigned_agent: opts[:assigned_agent],
      created_at: DateTime.utc_now(),
      scheduled_at: opts[:scheduled_at] || DateTime.utc_now(),
      deadline: opts[:deadline] || DateTime.utc_now() |> DateTime.add(3600, :second),
      retries: opts[:retries] || 0,
      max_retries: opts[:max_retries] || 3,
      metadata: opts[:metadata] || %{}
    }
  end

  def generate_task_payload do
    %{
      target_url: "https://#{random_string(8)}.com/#{random_string(12)}",
      keywords: Enum.map(1..5, fn _ -> random_string(6) end),
      depth: :rand.uniform(3),
      options: %{
        include_comments: Enum.random([true, false]),
        max_items: :rand.uniform(100),
        since: DateTime.utc_now() |> DateTime.add(-86400, :second)
      }
    }
  end

  def generate_message(opts \\ []) do
    %{
      id: opts[:id] || "msg_#{random_string(8)}",
      from: opts[:from] || generate_agent_id(),
      to: opts[:to] || generate_agent_id(),
      type: opts[:type] || Enum.random([:request, :response, :event, :command]),
      payload: opts[:payload] || %{data: random_string(50)},
      timestamp: DateTime.utc_now(),
      correlation_id: opts[:correlation_id] || random_string(16),
      priority: opts[:priority] || random_priority()
    }
  end

  def generate_schedule_entry(opts \\ []) do
    %{
      id: opts[:id] || "sched_#{random_string(8)}",
      task_template: generate_task(),
      cron: opts[:cron] || "*/15 * * * *",
      enabled: opts[:enabled] || true,
      last_run: opts[:last_run],
      next_run: opts[:next_run] || DateTime.utc_now() |> DateTime.add(900, :second),
      run_count: opts[:run_count] || :rand.uniform(100),
      failure_count: opts[:failure_count] || :rand.uniform(10),
      metadata: opts[:metadata] || %{}
    }
  end

  def generate_agents(count), do: Enum.map(1..count, fn _ -> generate_agent_config() end)
  def generate_tasks(count), do: Enum.map(1..count, fn _ -> generate_task() end)
  def generate_messages(count), do: Enum.map(1..count, fn _ -> generate_message() end)
  def generate_schedules(count), do: Enum.map(1..count, fn _ -> generate_schedule_entry() end)
end

defmodule SocialAgentsBench.AgentState do
  @moduledoc """
  Agent state management utilities for benchmarking.
  """

  defstruct [
    :id,
    :type,
    :platform,
    :status,
    :config,
    :metrics,
    :current_task,
    :task_queue,
    :message_buffer,
    :created_at,
    :updated_at
  ]

  def new(attrs \\ %{}) do
    %__MODULE__{
      id: Map.get(attrs, :id, SocialAgentsBench.Helpers.generate_agent_id()),
      type: Map.get(attrs, :type, :analyzer),
      platform: Map.get(attrs, :platform, :twitter),
      status: Map.get(attrs, :status, :idle),
      config: Map.get(attrs, :config, %{}),
      metrics: Map.get(attrs, :metrics, %{tasks: 0, errors: 0}),
      current_task: nil,
      task_queue: :queue.new(),
      message_buffer: [],
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }
  end

  def assign_task(state, task) do
    %{state | current_task: task, status: :busy, updated_at: DateTime.utc_now()}
  end

  def complete_task(state) do
    metrics = Map.update(state.metrics, :tasks, 1, &(&1 + 1))
    %{state | current_task: nil, status: :idle, metrics: metrics, updated_at: DateTime.utc_now()}
  end

  def enqueue_task(state, task) do
    queue = :queue.in(task, state.task_queue)
    %{state | task_queue: queue, updated_at: DateTime.utc_now()}
  end

  def dequeue_task(state) do
    case :queue.out(state.task_queue) do
      {{:value, task}, new_queue} ->
        {task, %{state | task_queue: new_queue, updated_at: DateTime.utc_now()}}

      {:empty, _} ->
        {nil, state}
    end
  end

  def add_message(state, message) do
    buffer = [message | state.message_buffer] |> Enum.take(100)
    %{state | message_buffer: buffer, updated_at: DateTime.utc_now()}
  end

  def update_metrics(state, key, value) do
    metrics = Map.put(state.metrics, key, value)
    %{state | metrics: metrics, updated_at: DateTime.utc_now()}
  end

  def set_status(state, status) do
    %{state | status: status, updated_at: DateTime.utc_now()}
  end
end

defmodule SocialAgentsBench.TaskScheduler do
  @moduledoc """
  Task scheduling utilities for benchmarking.
  """

  @priority_weights %{critical: 4, high: 3, medium: 2, low: 1}

  def prioritize_tasks(tasks) do
    Enum.sort_by(tasks, fn task ->
      priority_weight = Map.get(@priority_weights, task[:priority], 1)
      deadline_weight = calculate_deadline_weight(task[:deadline])
      -(priority_weight * 10 + deadline_weight)
    end)
  end

  defp calculate_deadline_weight(nil), do: 0

  defp calculate_deadline_weight(deadline) do
    now = DateTime.utc_now()
    diff = DateTime.diff(deadline, now, :second)

    cond do
      diff < 0 -> 100
      diff < 300 -> 50
      diff < 3600 -> 20
      diff < 86400 -> 5
      true -> 1
    end
  end

  def distribute_tasks(tasks, agents) do
    available_agents = Enum.filter(agents, &(&1[:status] == :idle || &1.status == :idle))

    if Enum.empty?(available_agents) do
      {:error, :no_available_agents}
    else
      prioritized_tasks = prioritize_tasks(tasks)

      assignments =
        prioritized_tasks
        |> Enum.zip(Stream.cycle(available_agents))
        |> Enum.map(fn {task, agent} ->
          %{task_id: task[:id], agent_id: agent[:id] || agent.id}
        end)

      {:ok, assignments}
    end
  end

  def calculate_load_balance(agents) do
    total_tasks =
      agents
      |> Enum.map(&((&1[:metrics][:tasks_completed] || &1.metrics[:tasks] || 0)))
      |> Enum.sum()

    if total_tasks == 0 do
      Enum.map(agents, fn agent -> {agent[:id] || agent.id, 0.0} end)
    else
      Enum.map(agents, fn agent ->
        agent_tasks = agent[:metrics][:tasks_completed] || agent.metrics[:tasks] || 0
        {agent[:id] || agent.id, agent_tasks / total_tasks * 100}
      end)
    end
  end

  def estimate_completion_time(tasks, agents) do
    available_count = Enum.count(agents, &(&1[:status] == :idle || &1.status == :idle))
    avg_task_time = 5000

    if available_count > 0 do
      total_time = length(tasks) * avg_task_time / available_count
      {:ok, trunc(total_time)}
    else
      {:error, :no_available_agents}
    end
  end

  def find_optimal_agent(task, agents) do
    platform = task[:platform]

    agents
    |> Enum.filter(fn agent ->
      (agent[:status] == :idle || agent.status == :idle) and
        (agent[:platform] == platform || agent.platform == platform)
    end)
    |> Enum.min_by(
      fn agent ->
        queue_size = :queue.len(agent.task_queue || :queue.new())
        error_rate = (agent[:metrics][:tasks_failed] || 0) / max((agent[:metrics][:tasks_completed] || 1), 1)
        queue_size + error_rate * 10
      end,
      fn -> nil end
    )
  end
end

defmodule SocialAgentsBench.MessageRouter do
  @moduledoc """
  Message routing utilities for benchmarking.
  """

  def route_message(message, agents) do
    target = message[:to]

    case Enum.find(agents, &((&1[:id] || &1.id) == target)) do
      nil -> {:error, :agent_not_found}
      agent -> {:ok, agent}
    end
  end

  def broadcast_message(message, agents) do
    Enum.map(agents, fn agent ->
      %{message | to: agent[:id] || agent.id}
    end)
  end

  def filter_by_type(messages, type) do
    Enum.filter(messages, &(&1[:type] == type))
  end

  def filter_by_priority(messages, priority) do
    Enum.filter(messages, &(&1[:priority] == priority))
  end

  def sort_by_timestamp(messages) do
    Enum.sort_by(messages, & &1[:timestamp], {:asc, DateTime})
  end

  def sort_by_priority(messages) do
    priority_order = %{critical: 0, high: 1, medium: 2, low: 3}

    Enum.sort_by(messages, fn msg ->
      Map.get(priority_order, msg[:priority], 4)
    end)
  end

  def group_by_correlation(messages) do
    Enum.group_by(messages, & &1[:correlation_id])
  end

  def deduplicate_messages(messages) do
    messages
    |> Enum.uniq_by(& &1[:id])
  end
end

defmodule SocialAgentsBench.ContentProcessor do
  @moduledoc """
  Content processing utilities for agent pipelines.
  """

  @positive_words ~w(amazing awesome great love wonderful fantastic excellent beautiful happy excited good best)
  @negative_words ~w(terrible awful bad hate horrible worst disappointing sad angry frustrated poor worst)

  def process_content(content) when is_binary(content) do
    %{
      normalized: normalize(content),
      word_count: count_words(content),
      hashtags: extract_hashtags(content),
      mentions: extract_mentions(content),
      urls: extract_urls(content),
      sentiment: analyze_sentiment(content),
      language: detect_language(content)
    }
  end

  def process_content(_), do: %{}

  def normalize(content) do
    content
    |> String.trim()
    |> String.replace(~r/\s+/, " ")
    |> String.downcase()
  end

  def count_words(content) do
    content
    |> String.split(~r/\s+/)
    |> Enum.filter(&(String.trim(&1) != ""))
    |> length()
  end

  def extract_hashtags(content) do
    Regex.scan(~r/#\w+/, content) |> List.flatten() |> Enum.uniq()
  end

  def extract_mentions(content) do
    Regex.scan(~r/@\w+/, content) |> List.flatten() |> Enum.uniq()
  end

  def extract_urls(content) do
    Regex.scan(~r/https?:\/\/[^\s]+/, content) |> List.flatten() |> Enum.uniq()
  end

  def analyze_sentiment(content) do
    words = content |> String.downcase() |> String.split(~r/\s+/)
    positive = Enum.count(words, &(&1 in @positive_words))
    negative = Enum.count(words, &(&1 in @negative_words))

    cond do
      positive > negative -> :positive
      negative > positive -> :negative
      true -> :neutral
    end
  end

  def detect_language(content) do
    cond do
      String.match?(content, ~r/[\p{Han}]/u) -> :chinese
      String.match?(content, ~r/[\p{Hiragana}\p{Katakana}]/u) -> :japanese
      String.match?(content, ~r/[\p{Hangul}]/u) -> :korean
      String.match?(content, ~r/[\p{Cyrillic}]/u) -> :russian
      String.match?(content, ~r/[\p{Arabic}]/u) -> :arabic
      true -> :english
    end
  end

  def batch_process(contents) when is_list(contents) do
    Enum.map(contents, &process_content/1)
  end

  def parallel_process(contents) when is_list(contents) do
    contents
    |> Task.async_stream(&process_content/1, max_concurrency: System.schedulers_online())
    |> Enum.map(fn {:ok, result} -> result end)
  end
end

defmodule SocialAgentsBench.RateLimiter do
  @moduledoc """
  Rate limiting utilities for benchmarking.
  """

  defstruct [:window_start, :request_count, :limit, :window_size]

  def new(limit \\ 100, window_size \\ 60_000) do
    %__MODULE__{
      window_start: System.monotonic_time(:millisecond),
      request_count: 0,
      limit: limit,
      window_size: window_size
    }
  end

  def check_limit(limiter) do
    now = System.monotonic_time(:millisecond)

    if now - limiter.window_start >= limiter.window_size do
      {:ok, %{limiter | window_start: now, request_count: 1}}
    else
      if limiter.request_count < limiter.limit do
        {:ok, %{limiter | request_count: limiter.request_count + 1}}
      else
        remaining_time = limiter.window_size - (now - limiter.window_start)
        {:error, {:rate_limited, remaining_time}}
      end
    end
  end

  def remaining(limiter) do
    max(limiter.limit - limiter.request_count, 0)
  end

  def reset(limiter) do
    %{limiter | window_start: System.monotonic_time(:millisecond), request_count: 0}
  end

  def batch_check(limiter, count) do
    if limiter.request_count + count <= limiter.limit do
      {:ok, %{limiter | request_count: limiter.request_count + count}}
    else
      {:error, {:insufficient_capacity, remaining(limiter)}}
    end
  end
end

defmodule SocialAgentsBench.MetricsCollector do
  @moduledoc """
  Metrics collection and aggregation utilities.
  """

  def collect_agent_metrics(agents) do
    total_tasks = Enum.sum(Enum.map(agents, &((&1[:metrics][:tasks_completed] || &1.metrics[:tasks] || 0))))
    total_errors = Enum.sum(Enum.map(agents, &((&1[:metrics][:tasks_failed] || &1.metrics[:errors] || 0))))

    active_count = Enum.count(agents, &(&1[:status] == :busy || &1.status == :busy))
    idle_count = Enum.count(agents, &(&1[:status] == :idle || &1.status == :idle))

    %{
      total_agents: length(agents),
      active_agents: active_count,
      idle_agents: idle_count,
      total_tasks: total_tasks,
      total_errors: total_errors,
      error_rate: if(total_tasks > 0, do: total_errors / total_tasks * 100, else: 0.0),
      avg_tasks_per_agent: if(length(agents) > 0, do: total_tasks / length(agents), else: 0.0)
    }
  end

  def calculate_throughput(tasks, time_window_seconds) do
    completed = Enum.count(tasks, &(&1[:status] == :completed))

    if time_window_seconds > 0 do
      completed / time_window_seconds
    else
      0.0
    end
  end

  def calculate_latency_percentiles(latencies) when is_list(latencies) and length(latencies) > 0 do
    sorted = Enum.sort(latencies)
    len = length(sorted)

    %{
      p50: Enum.at(sorted, trunc(len * 0.5)),
      p90: Enum.at(sorted, trunc(len * 0.9)),
      p95: Enum.at(sorted, trunc(len * 0.95)),
      p99: Enum.at(sorted, trunc(len * 0.99)),
      min: List.first(sorted),
      max: List.last(sorted),
      avg: Enum.sum(latencies) / len
    }
  end

  def calculate_latency_percentiles(_), do: %{}

  def aggregate_by_platform(agents) do
    agents
    |> Enum.group_by(&(&1[:platform] || &1.platform))
    |> Enum.map(fn {platform, platform_agents} ->
      {platform, collect_agent_metrics(platform_agents)}
    end)
    |> Map.new()
  end

  def aggregate_by_type(agents) do
    agents
    |> Enum.group_by(&(&1[:type] || &1.type))
    |> Enum.map(fn {type, type_agents} ->
      {type, collect_agent_metrics(type_agents)}
    end)
    |> Map.new()
  end
end

defmodule SocialAgentsBench.EventProcessor do
  @moduledoc """
  Event processing and streaming utilities.
  """

  def generate_events(count) do
    Enum.map(1..count, fn i ->
      %{
        id: "evt_#{i}",
        type: Enum.random([:task_started, :task_completed, :task_failed, :agent_started, :agent_stopped]),
        agent_id: SocialAgentsBench.Helpers.generate_agent_id(),
        timestamp: DateTime.utc_now() |> DateTime.add(-:rand.uniform(3600), :second),
        data: %{random: :rand.uniform(1000)}
      }
    end)
  end

  def filter_events(events, type) do
    Enum.filter(events, &(&1[:type] == type))
  end

  def group_events_by_type(events) do
    Enum.group_by(events, & &1[:type])
  end

  def group_events_by_agent(events) do
    Enum.group_by(events, & &1[:agent_id])
  end

  def count_events_by_type(events) do
    events
    |> group_events_by_type()
    |> Enum.map(fn {type, evts} -> {type, length(evts)} end)
    |> Map.new()
  end

  def calculate_event_rate(events, window_seconds) do
    if window_seconds > 0 do
      length(events) / window_seconds
    else
      0.0
    end
  end

  def window_events(events, window_size_seconds) do
    now = DateTime.utc_now()

    Enum.filter(events, fn event ->
      diff = DateTime.diff(now, event[:timestamp], :second)
      diff <= window_size_seconds
    end)
  end
end

# =============================================================================
# Benchmark Suites
# =============================================================================

alias SocialAgentsBench.{
  Helpers,
  AgentState,
  TaskScheduler,
  MessageRouter,
  ContentProcessor,
  RateLimiter,
  MetricsCollector,
  EventProcessor
}

# Pre-generate test data
small_agents = Helpers.generate_agents(10)
medium_agents = Helpers.generate_agents(100)
large_agents = Helpers.generate_agents(1000)

small_tasks = Helpers.generate_tasks(100)
medium_tasks = Helpers.generate_tasks(1000)
large_tasks = Helpers.generate_tasks(10_000)

small_messages = Helpers.generate_messages(100)
medium_messages = Helpers.generate_messages(1000)
large_messages = Helpers.generate_messages(10_000)

small_schedules = Helpers.generate_schedules(10)
medium_schedules = Helpers.generate_schedules(100)

sample_content_short = "Hello world! Check out @elixir and #programming"
sample_content_medium = "This is a longer piece of content with multiple #hashtags and @mentions. Visit https://example.com for more info. Really amazing work here!"
sample_content_long = String.duplicate("Sample text with @mention and #hashtag and https://example.com ", 20)

sample_contents = Enum.map(1..100, fn _ ->
  "Sample #{:rand.uniform(1000)} with @user#{:rand.uniform(100)} and #tag#{:rand.uniform(50)}"
end)

sample_latencies = Enum.map(1..1000, fn _ -> :rand.uniform(10000) end)
sample_events = EventProcessor.generate_events(1000)
large_events = EventProcessor.generate_events(10_000)

agent_states = Enum.map(1..100, fn _ -> AgentState.new() end)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("SOCIAL AGENTS BENCHMARK SUITE")
IO.puts("Following 3NL Approach: Logic | Neural | Linguistic")
IO.puts(String.duplicate("=", 80) <> "\n")

# =============================================================================
# Suite 1: Agent State Management (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_agents/AgentState.new/default" => fn -> AgentState.new() end,
    "social_agents/AgentState.new/with_config" => fn ->
      AgentState.new(%{type: :analyzer, platform: :twitter})
    end,
    "social_agents/AgentState.assign_task/default" => fn ->
      state = AgentState.new()
      task = Helpers.generate_task()
      AgentState.assign_task(state, task)
    end,
    "social_agents/AgentState.complete_task/default" => fn ->
      state = AgentState.new() |> AgentState.assign_task(Helpers.generate_task())
      AgentState.complete_task(state)
    end,
    "social_agents/AgentState.queue/enqueue_dequeue_cycle" => fn ->
      state = AgentState.new()

      Enum.reduce(1..10, state, fn _, s ->
        task = Helpers.generate_task()
        AgentState.enqueue_task(s, task)
      end)
      |> then(fn s ->
        Enum.reduce(1..10, s, fn _, s -> elem(AgentState.dequeue_task(s), 1) end)
      end)
    end,
    "social_agents/AgentState.add_message/batch" => fn ->
      state = AgentState.new()
      messages = Helpers.generate_messages(50)
      Enum.reduce(messages, state, &AgentState.add_message(&2, &1))
    end,
    "social_agents/AgentState.update_metrics/batch" => fn ->
      state = AgentState.new()

      state
      |> AgentState.update_metrics(:tasks, 100)
      |> AgentState.update_metrics(:errors, 5)
      |> AgentState.update_metrics(:latency, 1500)
    end,
    "social_agents/AgentState.set_status/transitions" => fn ->
      AgentState.new()
      |> AgentState.set_status(:idle)
      |> AgentState.set_status(:busy)
      |> AgentState.set_status(:error)
      |> AgentState.set_status(:idle)
    end
  },
  title: "Suite 1: Agent State Management (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 2: Task Scheduling (L1/L2 - Logic/Neural)
# =============================================================================

Benchee.run(
  %{
    "social_agents/TaskScheduler.prioritize_tasks/100" => fn -> TaskScheduler.prioritize_tasks(small_tasks) end,
    "social_agents/TaskScheduler.prioritize_tasks/1000" => fn -> TaskScheduler.prioritize_tasks(medium_tasks) end,
    "social_agents/TaskScheduler.distribute_tasks/small" => fn -> TaskScheduler.distribute_tasks(small_tasks, small_agents) end,
    "social_agents/TaskScheduler.distribute_tasks/medium" => fn -> TaskScheduler.distribute_tasks(medium_tasks, medium_agents) end,
    "social_agents/TaskScheduler.calculate_load_balance/default" => fn -> TaskScheduler.calculate_load_balance(medium_agents) end,
    "social_agents/TaskScheduler.estimate_completion_time/default" => fn -> TaskScheduler.estimate_completion_time(medium_tasks, medium_agents) end,
    "social_agents/TaskScheduler.find_optimal_agent/single" => fn ->
      task = Helpers.generate_task(platform: :twitter)
      TaskScheduler.find_optimal_agent(task, medium_agents)
    end,
    "social_agents/TaskScheduler.find_optimal_agent/batch" => fn ->
      Enum.map(Enum.take(small_tasks, 50), fn task ->
        TaskScheduler.find_optimal_agent(task, medium_agents)
      end)
    end
  },
  title: "Suite 2: Task Scheduling (L1/L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 3: Message Routing (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_agents/MessageRouter.route_message/single" => fn ->
      message = %{to: (hd(medium_agents))[:id]}
      MessageRouter.route_message(message, medium_agents)
    end,
    "social_agents/MessageRouter.broadcast_message/default" => fn ->
      message = Helpers.generate_message()
      MessageRouter.broadcast_message(message, small_agents)
    end,
    "social_agents/MessageRouter.filter_by_type/default" => fn ->
      MessageRouter.filter_by_type(medium_messages, :request)
    end,
    "social_agents/MessageRouter.filter_by_priority/default" => fn ->
      MessageRouter.filter_by_priority(medium_messages, :high)
    end,
    "social_agents/MessageRouter.sort_by_timestamp/default" => fn ->
      MessageRouter.sort_by_timestamp(medium_messages)
    end,
    "social_agents/MessageRouter.sort_by_priority/default" => fn ->
      MessageRouter.sort_by_priority(medium_messages)
    end,
    "social_agents/MessageRouter.group_by_correlation/default" => fn ->
      MessageRouter.group_by_correlation(medium_messages)
    end,
    "social_agents/MessageRouter.deduplicate_messages/large" => fn ->
      MessageRouter.deduplicate_messages(large_messages)
    end
  },
  title: "Suite 3: Message Routing (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 4: Content Processing (L3 - Linguistic)
# =============================================================================

Benchee.run(
  %{
    "social_agents/ContentProcessor.process_content/short" => fn -> ContentProcessor.process_content(sample_content_short) end,
    "social_agents/ContentProcessor.process_content/medium" => fn -> ContentProcessor.process_content(sample_content_medium) end,
    "social_agents/ContentProcessor.process_content/long" => fn -> ContentProcessor.process_content(sample_content_long) end,
    "social_agents/ContentProcessor.extract_hashtags/default" => fn -> ContentProcessor.extract_hashtags(sample_content_medium) end,
    "social_agents/ContentProcessor.extract_mentions/default" => fn -> ContentProcessor.extract_mentions(sample_content_medium) end,
    "social_agents/ContentProcessor.analyze_sentiment/default" => fn -> ContentProcessor.analyze_sentiment(sample_content_medium) end,
    "social_agents/ContentProcessor.detect_language/default" => fn -> ContentProcessor.detect_language(sample_content_medium) end,
    "social_agents/ContentProcessor.batch_process/100" => fn -> ContentProcessor.batch_process(sample_contents) end,
    "social_agents/ContentProcessor.parallel_process/100" => fn -> ContentProcessor.parallel_process(sample_contents) end
  },
  title: "Suite 4: Content Processing (L3)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 5: Rate Limiting (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_agents/RateLimiter.new/default" => fn -> RateLimiter.new() end,
    "social_agents/RateLimiter.check_limit/single" => fn ->
      limiter = RateLimiter.new()
      RateLimiter.check_limit(limiter)
    end,
    "social_agents/RateLimiter.check_limit/burst_50" => fn ->
      limiter = RateLimiter.new(100)
      Enum.reduce(1..50, limiter, fn _, l ->
        case RateLimiter.check_limit(l) do
          {:ok, new_l} -> new_l
          {:error, _} -> l
        end
      end)
    end,
    "social_agents/RateLimiter.check_limit/burst_100" => fn ->
      limiter = RateLimiter.new(100)
      Enum.reduce(1..100, limiter, fn _, l ->
        case RateLimiter.check_limit(l) do
          {:ok, new_l} -> new_l
          {:error, _} -> l
        end
      end)
    end,
    "social_agents/RateLimiter.remaining/default" => fn ->
      limiter = RateLimiter.new(100) |> then(&elem(RateLimiter.check_limit(&1), 1))
      RateLimiter.remaining(limiter)
    end,
    "social_agents/RateLimiter.batch_check/success" => fn ->
      limiter = RateLimiter.new(100)
      RateLimiter.batch_check(limiter, 50)
    end,
    "social_agents/RateLimiter.batch_check/overflow" => fn ->
      limiter = RateLimiter.new(100)
      RateLimiter.batch_check(limiter, 150)
    end,
    "social_agents/RateLimiter.reset/default" => fn ->
      limiter = RateLimiter.new(100)
      RateLimiter.reset(limiter)
    end
  },
  title: "Suite 5: Rate Limiting (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 6: Metrics Collection (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_agents/MetricsCollector.collect_agent_metrics/10" => fn -> MetricsCollector.collect_agent_metrics(small_agents) end,
    "social_agents/MetricsCollector.collect_agent_metrics/100" => fn -> MetricsCollector.collect_agent_metrics(medium_agents) end,
    "social_agents/MetricsCollector.collect_agent_metrics/1000" => fn -> MetricsCollector.collect_agent_metrics(large_agents) end,
    "social_agents/MetricsCollector.calculate_throughput/default" => fn -> MetricsCollector.calculate_throughput(medium_tasks, 3600) end,
    "social_agents/MetricsCollector.calculate_latency_percentiles/default" => fn ->
      MetricsCollector.calculate_latency_percentiles(sample_latencies)
    end,
    "social_agents/MetricsCollector.aggregate_by_platform/default" => fn -> MetricsCollector.aggregate_by_platform(medium_agents) end,
    "social_agents/MetricsCollector.aggregate_by_type/default" => fn -> MetricsCollector.aggregate_by_type(medium_agents) end,
    "social_agents/MetricsCollector.combined_metrics/default" => fn ->
      %{
        agent_metrics: MetricsCollector.collect_agent_metrics(medium_agents),
        platform_breakdown: MetricsCollector.aggregate_by_platform(medium_agents),
        type_breakdown: MetricsCollector.aggregate_by_type(medium_agents)
      }
    end
  },
  title: "Suite 6: Metrics Collection (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 7: Event Processing (L1/L2 - Logic/Neural)
# =============================================================================

Benchee.run(
  %{
    "social_agents/EventProcessor.generate_events/100" => fn -> EventProcessor.generate_events(100) end,
    "social_agents/EventProcessor.generate_events/1000" => fn -> EventProcessor.generate_events(1000) end,
    "social_agents/EventProcessor.filter_events/by_type" => fn -> EventProcessor.filter_events(sample_events, :task_completed) end,
    "social_agents/EventProcessor.group_events_by_type/default" => fn -> EventProcessor.group_events_by_type(sample_events) end,
    "social_agents/EventProcessor.group_events_by_agent/default" => fn -> EventProcessor.group_events_by_agent(sample_events) end,
    "social_agents/EventProcessor.count_events_by_type/default" => fn -> EventProcessor.count_events_by_type(sample_events) end,
    "social_agents/EventProcessor.calculate_event_rate/default" => fn -> EventProcessor.calculate_event_rate(sample_events, 3600) end,
    "social_agents/EventProcessor.window_events/default" => fn -> EventProcessor.window_events(sample_events, 1800) end,
    "social_agents/EventProcessor.group_events_by_type/large" => fn ->
      large_events
      |> EventProcessor.group_events_by_type()
      |> Enum.map(fn {type, events} -> {type, length(events)} end)
    end
  },
  title: "Suite 7: Event Processing (L1/L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 8: Concurrent Agent Operations (L2 - Neural)
# =============================================================================

Benchee.run(
  %{
    "social_agents/AgentState.assign_task/sequential" => fn ->
      Enum.map(small_tasks, fn task ->
        state = AgentState.new()
        AgentState.assign_task(state, task)
      end)
    end,
    "social_agents/AgentState.assign_task/parallel" => fn ->
      small_tasks
      |> Task.async_stream(fn task ->
        state = AgentState.new()
        AgentState.assign_task(state, task)
      end)
      |> Enum.map(fn {:ok, result} -> result end)
    end,
    "social_agents/ContentProcessor.process_content/sequential" => fn ->
      Enum.map(sample_contents, &ContentProcessor.process_content/1)
    end,
    "social_agents/ContentProcessor.process_content/parallel" => fn ->
      sample_contents
      |> Task.async_stream(&ContentProcessor.process_content/1)
      |> Enum.map(fn {:ok, result} -> result end)
    end,
    "social_agents/AgentState.assign_task/flow" => fn ->
      small_tasks
      |> Flow.from_enumerable()
      |> Flow.map(fn task ->
        state = AgentState.new()
        AgentState.assign_task(state, task)
      end)
      |> Enum.to_list()
    end,
    "social_agents/MetricsCollector.collect_agent_metrics/parallel" => fn ->
      [small_agents, medium_agents]
      |> Task.async_stream(&MetricsCollector.collect_agent_metrics/1)
      |> Enum.map(fn {:ok, result} -> result end)
    end,
    "social_agents/Pipeline.combined/parallel" => fn ->
      task1 = Task.async(fn -> TaskScheduler.prioritize_tasks(medium_tasks) end)
      task2 = Task.async(fn -> MetricsCollector.collect_agent_metrics(medium_agents) end)
      task3 = Task.async(fn -> ContentProcessor.batch_process(sample_contents) end)

      [Task.await(task1), Task.await(task2), Task.await(task3)]
    end
  },
  title: "Suite 8: Concurrent Agent Operations (L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 9: Agent Configuration and Lifecycle (L1 - Logic)
# =============================================================================

Benchee.run(
  %{
    "social_agents/Helpers.generate_agent_config/default" => fn -> Helpers.generate_agent_config() end,
    "social_agents/Helpers.generate_agents/10" => fn -> Helpers.generate_agents(10) end,
    "social_agents/Helpers.generate_agents/100" => fn -> Helpers.generate_agents(100) end,
    "social_agents/Agent.filter/by_status" => fn ->
      Enum.filter(medium_agents, &(&1[:status] == :idle))
    end,
    "social_agents/Agent.filter/by_platform" => fn ->
      Enum.filter(medium_agents, &(&1[:platform] == :twitter))
    end,
    "social_agents/Agent.filter/by_type" => fn ->
      Enum.filter(medium_agents, &(&1[:type] == :analyzer))
    end,
    "social_agents/Agent.sort/by_tasks" => fn ->
      Enum.sort_by(medium_agents, & &1[:metrics][:tasks_completed], :desc)
    end,
    "social_agents/Agent.group/by_platform" => fn ->
      Enum.group_by(medium_agents, & &1[:platform])
    end,
    "social_agents/Agent.group/by_type" => fn ->
      Enum.group_by(medium_agents, & &1[:type])
    end
  },
  title: "Suite 9: Agent Configuration and Lifecycle (L1)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 10: Schedule Management (L1/L2 - Logic/Neural)
# =============================================================================

Benchee.run(
  %{
    "social_agents/Helpers.generate_schedule_entry/default" => fn -> Helpers.generate_schedule_entry() end,
    "social_agents/Helpers.generate_schedules/10" => fn -> Helpers.generate_schedules(10) end,
    "social_agents/Helpers.generate_schedules/100" => fn -> Helpers.generate_schedules(100) end,
    "social_agents/Schedule.filter/enabled" => fn ->
      Enum.filter(medium_schedules, & &1[:enabled])
    end,
    "social_agents/Schedule.sort/by_next_run" => fn ->
      Enum.sort_by(medium_schedules, & &1[:next_run], {:asc, DateTime})
    end,
    "social_agents/Schedule.filter/overdue" => fn ->
      now = DateTime.utc_now()
      Enum.filter(medium_schedules, fn s -> DateTime.compare(s[:next_run], now) == :lt end)
    end,
    "social_agents/Schedule.calculate_success_rates/default" => fn ->
      Enum.map(medium_schedules, fn s ->
        total = s[:run_count] + s[:failure_count]
        success_rate = if total > 0, do: s[:run_count] / total * 100, else: 0.0
        {s[:id], success_rate}
      end)
    end,
    "social_agents/Schedule.group/by_interval" => fn ->
      Enum.group_by(medium_schedules, fn s ->
        case s[:cron] do
          "*/5 *" <> _ -> :every_5_min
          "*/15 *" <> _ -> :every_15_min
          "*/30 *" <> _ -> :every_30_min
          "0 *" <> _ -> :hourly
          _ -> :other
        end
      end)
    end
  },
  title: "Suite 10: Schedule Management (L1/L2)",
  memory_time: 2,
  warmup: 1,
  time: 3
)

# =============================================================================
# Suite 11: Large Scale Agent Operations (Stress Test)
# =============================================================================

Benchee.run(
  %{
    "social_agents/TaskScheduler.prioritize_tasks/large" => fn -> TaskScheduler.prioritize_tasks(large_tasks) end,
    "social_agents/MetricsCollector.collect_agent_metrics/large" => fn -> MetricsCollector.collect_agent_metrics(large_agents) end,
    "social_agents/EventProcessor.group_events_by_type/large" => fn -> EventProcessor.group_events_by_type(large_events) end,
    "social_agents/MessageRouter.sort_by_priority/large" => fn -> MessageRouter.sort_by_priority(large_messages) end,
    "social_agents/Agent.filter/large" => fn ->
      Enum.filter(large_agents, fn agent ->
        agent[:status] == :idle and agent[:platform] == :twitter
      end)
    end,
    "social_agents/TaskScheduler.find_optimal_agent/parallel_large" => fn ->
      large_tasks
      |> Stream.take(1000)
      |> Task.async_stream(
        fn task -> TaskScheduler.find_optimal_agent(task, medium_agents) end,
        max_concurrency: System.schedulers_online()
      )
      |> Enum.to_list()
    end,
    "social_agents/Agent.aggregate/flow_large" => fn ->
      large_agents
      |> Flow.from_enumerable()
      |> Flow.partition(key: {:key, :platform})
      |> Flow.reduce(fn -> %{} end, fn agent, acc ->
        platform = agent[:platform]
        Map.update(acc, platform, 1, &(&1 + 1))
      end)
      |> Enum.to_list()
    end
  },
  title: "Suite 11: Large Scale Agent Operations (Stress Test)",
  memory_time: 2,
  warmup: 1,
  time: 5
)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("BENCHMARK SUITE COMPLETE")
IO.puts(String.duplicate("=", 80) <> "\n")
