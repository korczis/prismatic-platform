defmodule PrismaticWeb.LLM.ChatLog.Stub do
  @moduledoc """
  Stub implementation of ChatLog behaviour for offline development and testing.

  This implementation stores messages in ETS for fast in-memory access
  without requiring database setup.

  ## Features

  - In-memory message storage with ETS
  - Pagination support (before/after)
  - Cross-channel recent message queries
  - Automatic cleanup of old messages

  ## Configuration

      config :prismatic_web, PrismaticWeb.LLM.RoomLive,
        chat_log: PrismaticWeb.LLM.ChatLog.Stub
  """

  @behaviour PrismaticWeb.LLM.Behaviours.ChatLog

  require Logger

  @table_name :llm_chat_log_stub
  @max_messages_per_channel 1000

  # ----------------------------------------------------------------------------
  # Public API
  # ----------------------------------------------------------------------------

  @doc """
  Starts the stub chat log with ETS table initialization.
  """
  @spec start_link() :: {:ok, pid()} | {:error, term()}
  def start_link do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [:named_table, :ordered_set, :public, read_concurrency: true])
        Logger.debug("[ChatLog.Stub] Initialized ETS table: #{@table_name}")
        {:ok, self()}

      _table ->
        {:ok, self()}
    end
  end

  @impl true
  @spec fetch(term(), term(), term(), term()) :: term()
  def fetch(provider, society_id, channel_id, opts \\ []) do
    limit = Keyword.get(opts, :limit, 50)
    before = Keyword.get(opts, :before)
    after_id = Keyword.get(opts, :after)

    key_prefix = {provider, society_id, channel_id}

    messages =
      @table_name
      |> :ets.tab2list()
      |> Enum.filter(fn {{p, s, c, _id}, _msg} -> {p, s, c} == key_prefix end)
      |> Enum.map(fn {_key, msg} -> msg end)
      |> apply_pagination(before, after_id)
      |> Enum.take(limit)

    {:ok, messages}
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to fetch messages: #{inspect(e)}")
      {:error, :fetch_failed}
  end

  @impl true
  @spec fetch_recent(term(), term()) :: {:ok, term()} | {:error, term()}
  def fetch_recent(provider, limit) do
    messages =
      @table_name
      |> :ets.tab2list()
      |> Enum.filter(fn {{p, _s, _c, _id}, _msg} -> p == provider end)
      |> Enum.map(fn {_key, msg} -> msg end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)
      |> Enum.reverse()

    {:ok, messages}
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to fetch recent messages: #{inspect(e)}")
      {:error, :fetch_failed}
  end

  @impl true
  @spec store(term()) :: term()
  def store(message) do
    key = {
      message.provider,
      message.society_id,
      message.channel_id,
      message.id
    }

    :ets.insert(@table_name, {key, message})

    # Cleanup old messages if over limit
    cleanup_old_messages(message.provider, message.society_id, message.channel_id)

    {:ok, message}
  rescue
    e in [ArgumentError, RuntimeError, ErlangError] ->
      Logger.error("Failed to store message: #{inspect(e)}")
      {:error, :store_failed}
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp apply_pagination(messages, nil, nil) do
    # No pagination - return as is
    messages
  end

  defp apply_pagination(messages, before_id, nil) when is_binary(before_id) do
    # Return messages before the specified ID
    messages
    |> Enum.reverse()
    |> Enum.drop_while(&(&1.id != before_id))
    |> Enum.drop(1)
    |> Enum.reverse()
  end

  defp apply_pagination(messages, nil, after_id) when is_binary(after_id) do
    # Return messages after the specified ID
    messages
    |> Enum.drop_while(&(&1.id != after_id))
    |> Enum.drop(1)
  end

  defp apply_pagination(messages, _before_id, _after_id) do
    # Both specified - invalid, return all
    Logger.warning("Both 'before' and 'after' specified in pagination - ignoring both")
    messages
  end

  defp cleanup_old_messages(provider, society_id, channel_id) do
    key_prefix = {provider, society_id, channel_id}

    messages =
      @table_name
      |> :ets.tab2list()
      |> Enum.filter(fn {{p, s, c, _id}, _msg} -> {p, s, c} == key_prefix end)

    if length(messages) > @max_messages_per_channel do
      # Keep only the newest messages
      messages_to_keep =
        messages
        |> Enum.sort_by(fn {_key, msg} -> msg.timestamp end, {:desc, DateTime})
        |> Enum.take(@max_messages_per_channel)
        |> MapSet.new(fn {key, _msg} -> key end)

      # Delete old messages
      messages
      |> Enum.reject(fn {key, _msg} -> MapSet.member?(messages_to_keep, key) end)
      |> Enum.each(fn {key, _msg} -> :ets.delete(@table_name, key) end)

      Logger.debug("[ChatLog.Stub] Cleaned up #{length(messages) - @max_messages_per_channel} old messages")
    end
  end

  # ----------------------------------------------------------------------------
  # Test Helpers
  # ----------------------------------------------------------------------------

  @doc """
  Seeds the chat log with sample messages for testing.
  """
  @spec seed_sample_messages(term(), term(), term(), term()) :: term()
  def seed_sample_messages(provider, society_id, channel_id, count \\ 20) do
    base_time = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600 * count, :second)

    messages =
      Enum.map(1..count, fn i ->
        %{
          id: "msg_#{i}",
          role: if(rem(i, 2) == 0, do: :user, else: :assistant),
          content: "Sample message #{i} - This is a sample message for testing purposes.",
          author: if(rem(i, 2) == 0, do: "User #{rem(i, 5)}", else: "AI Assistant"),
          author_id: if(rem(i, 2) == 0, do: "user_#{rem(i, 5)}", else: "ai"),
          timestamp: DateTime.add(base_time, i * 180, :second),
          provider: provider,
          society_id: society_id,
          channel_id: channel_id
        }
      end)

    Enum.each(messages, &store/1)
    {:ok, length(messages)}
  end

  @doc """
  Clears all messages from the chat log (for testing).
  """
  @spec clear_all() :: term()
  def clear_all do
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Gets the total number of messages in the chat log.
  """
  @spec count_messages() :: non_neg_integer()
  def count_messages do
    :ets.info(@table_name, :size)
  end
end
