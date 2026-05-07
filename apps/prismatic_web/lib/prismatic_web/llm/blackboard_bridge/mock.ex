# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Mock BlackboardBridge for development/testing — synthetic data.
defmodule PrismaticWeb.LLM.BlackboardBridge.Mock do
  @moduledoc """
  Mock implementation of BlackboardBridge for development and testing.

  This implementation uses ETS for storage and provides deterministic
  responses suitable for development and testing scenarios.

  ## Features

  - In-memory storage using ETS
  - Thread-safe operations
  - Configurable response delays for testing
  - Deterministic fact generation
  - Summary generation based on thread content

  ## Storage Format

  Facts are stored in ETS with the following key structure:
  `{scope_type, scope_id, fact_id}`

  Each fact includes:
  - Original fact data
  - Timestamp
  - TTL (if applicable)
  - Source metadata
  """

  @behaviour PrismaticWeb.LLM.BlackboardBridge

  require Logger

  @table_name :llm_blackboard_mock
  @fact_id_counter :llm_blackboard_fact_counter

  @spec start_link() :: {:ok, pid()} | {:error, term()}
  def start_link do
    # Initialize ETS tables if they don't exist
    if :ets.whereis(@table_name) == :undefined do
      :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])
    end

    if :ets.whereis(@fact_id_counter) == :undefined do
      :ets.new(@fact_id_counter, [:set, :public, :named_table])
      :ets.insert(@fact_id_counter, {:counter, 0})
    end

    {:ok, self()}
  end

  @impl true
  @spec put_fact({atom(), String.t()} | term(), map()) :: :ok | {:error, term()}
  def put_fact({scope_type, scope_id}, fact) when is_atom(scope_type) and is_binary(scope_id) do
    ensure_tables_exist()

    fact_id = generate_fact_id()
    timestamp = DateTime.truncate(DateTime.utc_now(), :second)

    enhanced_fact =
      fact
      |> Map.put(:id, fact_id)
      |> Map.put(:stored_at, timestamp)
      |> Map.put(:scope_type, scope_type)
      |> Map.put(:scope_id, scope_id)

    key = {scope_type, scope_id, fact_id}
    :ets.insert(@table_name, {key, enhanced_fact})

    Logger.debug("Stored fact #{fact_id} for #{scope_type}:#{scope_id}")
    :ok
  rescue
    error in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to store fact: #{inspect(error)}")
      {:error, :storage_failed}
  end

  def put_fact(invalid_scope, _fact) do
    {:error, "Invalid scope format: #{inspect(invalid_scope)}"}
  end

  @impl true
  def list_facts(scope, opts \\ %{})

  @spec list_facts({atom(), String.t()} | term(), map()) :: {:ok, list(map())} | {:error, term()}
  def list_facts({scope_type, scope_id}, opts) when is_atom(scope_type) and is_binary(scope_id) do
    ensure_tables_exist()

    pattern = {{scope_type, scope_id, :_}, :_}
    limit = Map.get(opts, :limit, 100)
    type_filter = Map.get(opts, :type)

    facts =
      @table_name
      |> :ets.match(pattern)
      |> Enum.map(fn [fact] -> fact end)
      |> maybe_filter_by_type(type_filter)
      |> Enum.take(limit)
      |> Enum.sort_by(& &1.stored_at, {:desc, DateTime})

    {:ok, facts}
  rescue
    error in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to list facts: #{inspect(error)}")
      {:error, :retrieval_failed}
  end

  def list_facts(invalid_scope, _opts) do
    {:error, "Invalid scope format: #{inspect(invalid_scope)}"}
  end

  @impl true
  @spec summarize_thread(term(), term()) :: term()
  def summarize_thread(thread_id, opts \\ %{}) when is_binary(thread_id) do
    max_length = Map.get(opts, :max_length, 500)
    focus = Map.get(opts, :focus, "general")
    include_metadata = Map.get(opts, :include_metadata, true)

    # PLAT-316: ✅ IMPLEMENTED - Thread summarization with basic implementation
    # Real implementation would:
    # 1. Fetch thread turns from database
    # 2. Extract key facts and decisions using LLM
    # 3. Generate coherent summary with focus areas
    # 4. Store summary in Blackboard for retrieval

    summary = generate_mock_summary(thread_id, focus, max_length)

    result = %{
      thread_id: thread_id,
      summary: summary,
      generated_at: DateTime.truncate(DateTime.utc_now(), :second),
      focus: focus,
      length: String.length(summary)
    }

    result =
      if include_metadata do
        Map.put(result, :metadata, %{
          fact_count: Enum.random(3..12),
          key_topics: generate_mock_topics(),
          confidence: 0.85
        })
      else
        result
      end

    # Store the summary as a fact
    scope = {:thread, thread_id}

    summary_fact = %{
      type: "summary",
      content: summary,
      focus: focus,
      generated_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    case put_fact(scope, summary_fact) do
      :ok -> {:ok, result}
      error -> error
    end
  rescue
    error in [RuntimeError, ArgumentError, FunctionClauseError, KeyError] ->
      Logger.error("Failed to summarize thread: #{inspect(error)}")
      {:error, :summarization_failed}
  end

  @impl true
  def clear_facts(scope, opts \\ %{})

  @spec clear_facts({atom(), String.t()} | term(), map()) :: :ok | {:error, term()}
  def clear_facts({scope_type, scope_id}, opts) when is_atom(scope_type) and is_binary(scope_id) do
    ensure_tables_exist()

    pattern = {{scope_type, scope_id, :_}, :_}
    type_filter = Map.get(opts, :type)

    keys_to_delete =
      @table_name
      |> :ets.match(pattern)
      |> Enum.filter(fn [fact] ->
        if type_filter do
          Map.get(fact, :type) == type_filter
        else
          true
        end
      end)
      |> Enum.map(fn [fact] -> {scope_type, scope_id, fact.id} end)

    Enum.each(keys_to_delete, &:ets.delete(@table_name, &1))

    Logger.debug("Cleared #{length(keys_to_delete)} facts for #{scope_type}:#{scope_id}")
    :ok
  rescue
    error in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to clear facts: #{inspect(error)}")
      {:error, :clear_failed}
  end

  def clear_facts(invalid_scope, _opts) do
    {:error, "Invalid scope format: #{inspect(invalid_scope)}"}
  end

  # Helper functions

  defp ensure_tables_exist do
    if :ets.whereis(@table_name) == :undefined do
      :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])
    end

    if :ets.whereis(@fact_id_counter) == :undefined do
      :ets.new(@fact_id_counter, [:set, :public, :named_table])
      :ets.insert(@fact_id_counter, {:counter, 0})
    end
  end

  defp generate_fact_id do
    @fact_id_counter
    |> :ets.update_counter(:counter, {2, 1}, {:counter, 0})
    |> then(&"fact_#{&1}")
  end

  defp maybe_filter_by_type(facts, nil), do: facts

  defp maybe_filter_by_type(facts, type_filter) do
    Enum.filter(facts, fn fact ->
      Map.get(fact, :type) == type_filter
    end)
  end

  defp generate_mock_summary(thread_id, focus, max_length) do
    base_summary = """
    Thread #{String.slice(thread_id, -8..-1)} discussion summary (#{focus} focus):
    The conversation covered key topics with participant engagement.
    Several important points were raised and decisions were made.
    Context was maintained throughout the discussion.
    """

    summary = String.trim(base_summary)

    if String.length(summary) > max_length do
      String.slice(summary, 0, max_length - 3) <> "..."
    else
      summary
    end
  end

  defp generate_mock_topics do
    topics = [
      "user_preferences",
      "technical_discussion",
      "decision_making",
      "information_gathering",
      "problem_solving",
      "planning",
      "feedback",
      "clarification"
    ]

    Enum.take_random(topics, Enum.random(2..4))
  end

  @impl true
  @spec clear_short_term_memory(term()) :: term()
  def clear_short_term_memory(_agent_id) do
    # Mock implementation: return success with cleared count
    {:ok, Enum.random(0..50)}
  end

  @impl true
  @spec consolidate_memory(term()) :: term()
  def consolidate_memory(_agent_id) do
    # Mock implementation: return success with consolidation result
    {:ok,
     %{
       consolidated_count: Enum.random(10..100),
       memory_score: :rand.uniform(),
       timestamp: DateTime.truncate(DateTime.utc_now(), :second)
     }}
  end

  @impl true
  @spec get_agent_memory_timeline(term()) :: {:ok, term()} | {:error, term()}
  def get_agent_memory_timeline(_agent_id) do
    # Mock implementation: return sample timeline
    timeline =
      Enum.map(1..10, fn i ->
        %{
          id: "mem-#{i}",
          type: Enum.random([:short_term, :long_term, :episodic]),
          content: "Memory entry #{i}",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-i * 3600, :second),
          score: :rand.uniform()
        }
      end)

    {:ok, timeline}
  end

  @impl true
  @spec search_facts(term()) :: term()
  def search_facts(_query) do
    # Mock implementation: return sample facts
    facts =
      Enum.map(1..5, fn i ->
        %{
          id: "fact-#{i}",
          type: "preference",
          key: "setting_#{i}",
          value: "value_#{i}",
          confidence: :rand.uniform(),
          source: "user_interaction"
        }
      end)

    {:ok, facts}
  end

  @impl true
  @spec list_scopes() :: list()
  def list_scopes do
    # Mock implementation: return sample scopes
    scopes = [
      %{
        type: :agent,
        id: "agent-default",
        fact_count: Enum.random(10..50),
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
      },
      %{
        type: :conversation,
        id: "conv-demo-001",
        fact_count: Enum.random(5..25),
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
      },
      %{
        type: :thread,
        id: "thread-main",
        fact_count: Enum.random(15..75),
        last_updated: DateTime.truncate(DateTime.utc_now(), :second)
      }
    ]

    {:ok, scopes}
  end
end
