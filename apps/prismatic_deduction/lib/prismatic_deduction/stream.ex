defmodule PrismaticDeduction.Stream do
  @moduledoc """
  Streaming rule evaluation for Prismatic Deduction.

  Enables incremental claim addition with real-time rule firing
  for live updates. Supports continuous deduction over evolving
  knowledge bases.

  ## Features

  - **Incremental Claims**: Add claims one at a time with immediate evaluation
  - **Real-time Rule Firing**: Rules evaluate as claims arrive
  - **Event-driven Updates**: Subscribe to finding events
  - **Windowed Processing**: Time-windowed analysis for efficiency

  ## Processing Modes

  - `:immediate` - Evaluate rules after each claim
  - `:batched` - Collect claims and evaluate in batches
  - `:windowed` - Time-windowed evaluation

  ## Usage

      # Create a streaming context
      {:ok, ctx} = Stream.new_context()

      # Add claims incrementally
      {:ok, ctx, findings} = Stream.add_claim(ctx, claim)

      # Subscribe to findings
      :ok = Stream.subscribe(ctx, self())

      # Process a stream of claims
      {:ok, final_ctx} = Stream.process_stream(ctx, claim_stream)

  """

  alias PrismaticDeduction.{Graph, Claim, Relation, Rules, Findings}

  @type stream_context :: %{
          graph: Graph.t(),
          findings: Findings.t(),
          subscribers: [pid()],
          mode: :immediate | :batched | :windowed,
          buffer: [Claim.t()],
          batch_size: non_neg_integer(),
          window_ms: non_neg_integer(),
          rule_opts: keyword(),
          stats: map(),
          created_at: DateTime.t()
        }

  @type stream_opts :: [
          mode: :immediate | :batched | :windowed,
          batch_size: non_neg_integer(),
          window_ms: non_neg_integer(),
          rule_opts: keyword(),
          initial_graph: Graph.t() | nil
        ]

  @type finding_event :: %{
          type: :contradiction | :missing_requirement | :implied_missing,
          finding: map(),
          trigger_claim: Claim.t(),
          timestamp: DateTime.t()
        }

  @default_batch_size 10
  @default_window_ms 1000

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Creates a new streaming context.

  ## Options

  - `:mode` - Processing mode (:immediate, :batched, :windowed) (default: :immediate)
  - `:batch_size` - Batch size for batched mode (default: 10)
  - `:window_ms` - Window size in ms for windowed mode (default: 1000)
  - `:rule_opts` - Options to pass to rule evaluation
  - `:initial_graph` - Pre-populated graph (default: empty)

  ## Returns

  - `{:ok, stream_context}` on success

  ## Examples

      iex> {:ok, ctx} = Stream.new_context()
      iex> is_map(ctx)
      true

      iex> {:ok, ctx} = Stream.new_context(mode: :batched, batch_size: 5)
      iex> ctx.mode
      :batched

  """
  @spec new_context(stream_opts()) :: {:ok, stream_context()}
  def new_context(opts \\ []) do
    mode = Keyword.get(opts, :mode, :immediate)
    batch_size = Keyword.get(opts, :batch_size, @default_batch_size)
    window_ms = Keyword.get(opts, :window_ms, @default_window_ms)
    rule_opts = Keyword.get(opts, :rule_opts, [])
    initial_graph = Keyword.get(opts, :initial_graph, Graph.new())

    ctx = %{
      graph: initial_graph,
      findings: Findings.empty(),
      subscribers: [],
      mode: mode,
      buffer: [],
      batch_size: batch_size,
      window_ms: window_ms,
      rule_opts: rule_opts,
      stats: %{
        claims_processed: 0,
        relations_added: 0,
        findings_generated: 0,
        batches_processed: 0
      },
      created_at: DateTime.utc_now()
    }

    {:ok, ctx}
  end

  @doc """
  Adds a claim to the streaming context with rule evaluation.

  For `:immediate` mode, evaluates rules immediately.
  For `:batched` mode, buffers until batch size reached.
  For `:windowed` mode, uses time-based windowing.

  ## Parameters

  - `ctx` - Streaming context
  - `claim` - Claim to add

  ## Returns

  - `{:ok, updated_ctx, new_findings}` with updated context and any new findings

  ## Examples

      iex> {:ok, ctx} = Stream.new_context()
      iex> {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :is, object: :valid})
      iex> {:ok, updated_ctx, findings} = Stream.add_claim(ctx, claim)
      iex> updated_ctx.stats.claims_processed
      1

  """
  @spec add_claim(stream_context(), Claim.t()) ::
          {:ok, stream_context(), Findings.t()} | {:error, term()}
  def add_claim(%{mode: :immediate} = ctx, %Claim{} = claim) do
    # Add claim to graph
    updated_graph = Graph.put_claim(ctx.graph, claim)

    # Evaluate rules incrementally
    {new_findings, notified_ctx} = evaluate_incremental(ctx, updated_graph, claim)

    # Update stats
    updated_ctx = %{
      notified_ctx
      | graph: updated_graph,
        stats: %{ctx.stats | claims_processed: ctx.stats.claims_processed + 1}
    }

    {:ok, updated_ctx, new_findings}
  end

  def add_claim(%{mode: :batched} = ctx, %Claim{} = claim) do
    new_buffer = [claim | ctx.buffer]

    if length(new_buffer) >= ctx.batch_size do
      # Process batch
      process_batch(%{ctx | buffer: new_buffer})
    else
      # Buffer claim
      updated_ctx = %{ctx | buffer: new_buffer}
      {:ok, updated_ctx, Findings.empty()}
    end
  end

  def add_claim(%{mode: :windowed} = ctx, %Claim{} = claim) do
    # Add to buffer (window processing happens via timer)
    updated_ctx = %{ctx | buffer: [claim | ctx.buffer]}
    {:ok, updated_ctx, Findings.empty()}
  end

  @doc """
  Adds a relation to the streaming context with rule evaluation.

  ## Parameters

  - `ctx` - Streaming context
  - `relation` - Relation to add

  ## Returns

  - `{:ok, updated_ctx, new_findings}` with updated context
  - `{:error, reason}` if relation references non-existent claims

  ## Examples

      iex> {:ok, ctx} = Stream.new_context()
      iex> # Add claims first, then relation
      iex> is_map(ctx)
      true

  """
  @spec add_relation(stream_context(), Relation.t()) ::
          {:ok, stream_context(), Findings.t()} | {:error, term()}
  def add_relation(ctx, %Relation{} = relation) do
    case Graph.put_relation(ctx.graph, relation) do
      {:ok, updated_graph} ->
        # Evaluate rules on updated graph
        {new_findings, notified_ctx} = evaluate_after_relation(ctx, updated_graph, relation)

        updated_ctx = %{
          notified_ctx
          | graph: updated_graph,
            stats: %{ctx.stats | relations_added: ctx.stats.relations_added + 1}
        }

        {:ok, updated_ctx, new_findings}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Subscribes a process to finding events.

  Subscriber will receive messages in the form:
  `{:deduction_finding, finding_event}`

  ## Parameters

  - `ctx` - Streaming context
  - `subscriber_pid` - PID to receive notifications

  ## Returns

  - `{:ok, updated_ctx}` with subscriber added

  ## Examples

      iex> {:ok, ctx} = Stream.new_context()
      iex> {:ok, ctx} = Stream.subscribe(ctx, self())
      iex> self() in ctx.subscribers
      true

  """
  @spec subscribe(stream_context(), pid()) :: {:ok, stream_context()}
  def subscribe(ctx, subscriber_pid) when is_pid(subscriber_pid) do
    if subscriber_pid in ctx.subscribers do
      {:ok, ctx}
    else
      {:ok, %{ctx | subscribers: [subscriber_pid | ctx.subscribers]}}
    end
  end

  @doc """
  Unsubscribes a process from finding events.

  ## Parameters

  - `ctx` - Streaming context
  - `subscriber_pid` - PID to remove

  ## Returns

  - `{:ok, updated_ctx}` with subscriber removed

  """
  @spec unsubscribe(stream_context(), pid()) :: {:ok, stream_context()}
  def unsubscribe(ctx, subscriber_pid) do
    {:ok, %{ctx | subscribers: List.delete(ctx.subscribers, subscriber_pid)}}
  end

  @doc """
  Processes a stream of claims.

  Takes an enumerable of claims and processes each through the
  streaming context.

  ## Parameters

  - `ctx` - Initial streaming context
  - `claim_stream` - Enumerable of claims

  ## Returns

  - `{:ok, final_ctx, all_findings}` with final context and accumulated findings

  ## Examples

      iex> {:ok, ctx} = Stream.new_context()
      iex> claims = []
      iex> {:ok, final_ctx, _findings} = Stream.process_stream(ctx, claims)
      iex> is_map(final_ctx)
      true

  """
  @spec process_stream(stream_context(), Enumerable.t()) ::
          {:ok, stream_context(), Findings.t()}
  def process_stream(ctx, claim_stream) do
    {final_ctx, accumulated_findings} =
      Enum.reduce(claim_stream, {ctx, Findings.empty()}, fn claim, {current_ctx, acc_findings} ->
        case add_claim(current_ctx, claim) do
          {:ok, updated_ctx, new_findings} ->
            merged_findings = Findings.merge(acc_findings, new_findings)
            {updated_ctx, merged_findings}

          # Note: add_claim/2 always returns {:ok, ...}, this clause is defensive
          _error ->
            {current_ctx, acc_findings}
        end
      end)

    # Flush any remaining buffer
    {:ok, flushed_ctx, flush_findings} = flush_buffer(final_ctx)
    final_findings = Findings.merge(accumulated_findings, flush_findings)

    {:ok, flushed_ctx, final_findings}
  end

  @doc """
  Flushes the buffer and processes remaining claims.

  Used for batched and windowed modes to process remaining items.

  ## Parameters

  - `ctx` - Streaming context

  ## Returns

  - `{:ok, updated_ctx, findings}` with flushed context and findings

  """
  @spec flush_buffer(stream_context()) :: {:ok, stream_context(), Findings.t()}
  def flush_buffer(%{buffer: []} = ctx) do
    {:ok, ctx, Findings.empty()}
  end

  def flush_buffer(%{buffer: buffer} = ctx) when length(buffer) > 0 do
    process_batch(%{ctx | buffer: buffer})
  end

  @doc """
  Gets the current graph from the context.

  ## Parameters

  - `ctx` - Streaming context

  ## Returns

  - Current graph

  """
  @spec get_graph(stream_context()) :: Graph.t()
  def get_graph(%{graph: graph}), do: graph

  @doc """
  Gets accumulated findings from the context.

  ## Parameters

  - `ctx` - Streaming context

  ## Returns

  - Accumulated findings

  """
  @spec get_findings(stream_context()) :: Findings.t()
  def get_findings(%{findings: findings}), do: findings

  @doc """
  Gets processing statistics.

  ## Parameters

  - `ctx` - Streaming context

  ## Returns

  - Statistics map

  """
  @spec get_stats(stream_context()) :: map()
  def get_stats(%{stats: stats}), do: stats

  @doc """
  Resets the streaming context to initial state.

  Keeps configuration but clears graph, findings, and stats.

  ## Parameters

  - `ctx` - Streaming context

  ## Returns

  - `{:ok, reset_ctx}` with reset context

  """
  @spec reset(stream_context()) :: {:ok, stream_context()}
  def reset(ctx) do
    {:ok,
     %{
       ctx
       | graph: Graph.new(),
         findings: Findings.empty(),
         buffer: [],
         stats: %{
           claims_processed: 0,
           relations_added: 0,
           findings_generated: 0,
           batches_processed: 0
         }
     }}
  end

  # ===========================================================================
  # Private: Evaluation
  # ===========================================================================

  @spec evaluate_incremental(stream_context(), Graph.t(), Claim.t()) ::
          {Findings.t(), stream_context()}
  defp evaluate_incremental(ctx, updated_graph, trigger_claim) do
    # Run rules on the updated graph
    new_findings = Rules.run(updated_graph, ctx.rule_opts)

    # Find new findings compared to previous
    delta_findings = find_new_findings(ctx.findings, new_findings)

    # Notify subscribers of new findings
    notify_findings(ctx, delta_findings, trigger_claim)

    # Merge findings into accumulated
    merged_findings = Findings.merge(ctx.findings, delta_findings)

    updated_ctx = %{
      ctx
      | findings: merged_findings,
        stats: %{
          ctx.stats
          | findings_generated:
              ctx.stats.findings_generated + Findings.total_count(delta_findings)
        }
    }

    {delta_findings, updated_ctx}
  end

  @spec evaluate_after_relation(stream_context(), Graph.t(), Relation.t()) ::
          {Findings.t(), stream_context()}
  defp evaluate_after_relation(ctx, updated_graph, _relation) do
    # Run rules on the updated graph
    new_findings = Rules.run(updated_graph, ctx.rule_opts)

    # Find new findings
    delta_findings = find_new_findings(ctx.findings, new_findings)

    # Merge findings
    merged_findings = Findings.merge(ctx.findings, delta_findings)

    updated_ctx = %{
      ctx
      | findings: merged_findings,
        stats: %{
          ctx.stats
          | findings_generated:
              ctx.stats.findings_generated + Findings.total_count(delta_findings)
        }
    }

    {delta_findings, updated_ctx}
  end

  @spec process_batch(stream_context()) :: {:ok, stream_context(), Findings.t()}
  defp process_batch(%{buffer: buffer} = ctx) do
    # Add all buffered claims to graph
    updated_graph =
      Enum.reduce(buffer, ctx.graph, fn claim, graph ->
        Graph.put_claim(graph, claim)
      end)

    # Run rules once on the batch
    new_findings = Rules.run(updated_graph, ctx.rule_opts)

    # Find new findings
    delta_findings = find_new_findings(ctx.findings, new_findings)

    # Notify subscribers
    if length(buffer) > 0 do
      trigger_claim = hd(buffer)
      notify_findings(ctx, delta_findings, trigger_claim)
    end

    # Update context
    merged_findings = Findings.merge(ctx.findings, delta_findings)

    updated_ctx = %{
      ctx
      | graph: updated_graph,
        findings: merged_findings,
        buffer: [],
        stats: %{
          ctx.stats
          | claims_processed: ctx.stats.claims_processed + length(buffer),
            batches_processed: ctx.stats.batches_processed + 1,
            findings_generated:
              ctx.stats.findings_generated + Findings.total_count(delta_findings)
        }
    }

    {:ok, updated_ctx, delta_findings}
  end

  # ===========================================================================
  # Private: Finding Comparison
  # ===========================================================================

  @spec find_new_findings(Findings.t(), Findings.t()) :: Findings.t()
  defp find_new_findings(old_findings, new_findings) do
    # Find contradictions not in old
    new_contradictions =
      Enum.reject(new_findings.contradictions, fn new_c ->
        Enum.any?(old_findings.contradictions, fn old_c ->
          same_contradiction?(new_c, old_c)
        end)
      end)

    # Find missing requirements not in old
    new_missing =
      Enum.reject(new_findings.missing_requirements, fn new_m ->
        Enum.any?(old_findings.missing_requirements, fn old_m ->
          same_missing?(new_m, old_m)
        end)
      end)

    # Find implied missing not in old
    new_implied =
      Enum.reject(new_findings.implied_missing, fn new_i ->
        Enum.any?(old_findings.implied_missing, fn old_i ->
          same_missing?(new_i, old_i)
        end)
      end)

    %Findings{
      contradictions: new_contradictions,
      missing_requirements: new_missing,
      implied_missing: new_implied,
      notes: [],
      meta: %{delta: true, detected_at: DateTime.utc_now()}
    }
  end

  @spec same_contradiction?(map(), map()) :: boolean()
  defp same_contradiction?(c1, c2) do
    c1.source_id == c2.source_id and
      c1.target_id == c2.target_id and
      c1.rule == c2.rule
  end

  @spec same_missing?(map(), map()) :: boolean()
  defp same_missing?(m1, m2) do
    m1.source_id == m2.source_id and
      m1.missing_id == m2.missing_id and
      m1.rule == m2.rule
  end

  # ===========================================================================
  # Private: Notification
  # ===========================================================================

  @spec notify_findings(stream_context(), Findings.t(), Claim.t()) :: :ok
  defp notify_findings(ctx, %Findings{} = findings, trigger_claim) do
    if Findings.total_count(findings) > 0 do
      timestamp = DateTime.utc_now()

      # Notify for each contradiction
      for contradiction <- findings.contradictions do
        event = %{
          type: :contradiction,
          finding: contradiction,
          trigger_claim: trigger_claim,
          timestamp: timestamp
        }

        notify_subscribers(ctx.subscribers, event)
      end

      # Notify for each missing requirement
      for missing <- findings.missing_requirements do
        event = %{
          type: :missing_requirement,
          finding: missing,
          trigger_claim: trigger_claim,
          timestamp: timestamp
        }

        notify_subscribers(ctx.subscribers, event)
      end

      # Notify for implied missing
      for implied <- findings.implied_missing do
        event = %{
          type: :implied_missing,
          finding: implied,
          trigger_claim: trigger_claim,
          timestamp: timestamp
        }

        notify_subscribers(ctx.subscribers, event)
      end
    end

    :ok
  end

  @spec notify_subscribers([pid()], finding_event()) :: :ok
  defp notify_subscribers(subscribers, event) do
    for pid <- subscribers, Process.alive?(pid) do
      send(pid, {:deduction_finding, event})
    end

    :ok
  end
end
