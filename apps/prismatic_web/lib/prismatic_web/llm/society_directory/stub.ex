defmodule PrismaticWeb.LLM.SocietyDirectory.Stub do
  @moduledoc """
  Stub implementation of SocietyDirectory behaviour for offline development and testing.

  This implementation provides a predefined set of societies and channels
  without requiring database setup.

  ## Features

  - Predefined societies and channels
  - In-memory CRUD operations
  - Realistic sample data
  - Cross-provider support

  ## Configuration

      config :prismatic_web, PrismaticWeb.LLM.HubLive,
        society_directory: PrismaticWeb.LLM.SocietyDirectory.Stub
  """

  @behaviour PrismaticWeb.LLM.Behaviours.SocietyDirectory

  require Logger

  @table_name :llm_society_directory_stub

  # ----------------------------------------------------------------------------
  # Public API
  # ----------------------------------------------------------------------------

  @doc """
  Starts the stub directory with ETS table initialization and seeds sample data.
  """
  @spec start_link() :: {:ok, pid()} | {:error, term()}
  def start_link do
    case :ets.whereis(@table_name) do
      :undefined ->
        :ets.new(@table_name, [:named_table, :set, :public, read_concurrency: true])
        seed_default_data()
        Logger.debug("[SocietyDirectory.Stub] Initialized with default data")
        {:ok, self()}

      _table ->
        {:ok, self()}
    end
  end

  @impl true
  @spec list_societies(term()) :: list()
  def list_societies(provider) do
    societies =
      @table_name
      |> :ets.match({{provider, :society, :"$1"}, :"$2"})
      |> Enum.map(fn [_id, society] -> society end)
      |> Enum.sort_by(& &1.created_at, {:asc, DateTime})

    {:ok, societies}
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.error("Failed to list societies: #{inspect(e)}")
      {:error, :list_failed}
  end

  @impl true
  @spec list_channels(term(), term()) :: list()
  def list_channels(provider, society_id) do
    channels =
      @table_name
      |> :ets.match({{provider, :channel, society_id, :"$1"}, :"$2"})
      |> Enum.map(fn [_id, channel] -> channel end)
      |> Enum.sort_by(& &1.created_at, {:asc, DateTime})

    {:ok, channels}
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.error("Failed to list channels: #{inspect(e)}")
      {:error, :list_failed}
  end

  @impl true
  @spec create_society(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_society(provider, name, description) do
    society = %{
      id: generate_society_id(name),
      name: name,
      description: description,
      icon: nil,
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    key = {provider, :society, society.id}
    :ets.insert(@table_name, {key, society})

    # Broadcast society creation
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "llm:societies",
      {:society_created, society}
    )

    {:ok, society}
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.error("Failed to create society: #{inspect(e)}")
      {:error, :create_failed}
  end

  @impl true
  @spec create_channel(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def create_channel(provider, society_id, name) do
    channel = %{
      id: generate_channel_id(name),
      society_id: society_id,
      name: name,
      description: nil,
      unread_count: 0,
      created_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    key = {provider, :channel, society_id, channel.id}
    :ets.insert(@table_name, {key, channel})

    # Broadcast channel creation
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "llm:societies",
      {:channel_created, channel}
    )

    {:ok, channel}
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.error("Failed to create channel: #{inspect(e)}")
      {:error, :create_failed}
  end

  @impl true
  @spec delete_society(term(), term()) :: :ok | {:error, term()}
  def delete_society(provider, society_id) do
    # Delete society
    :ets.delete(@table_name, {provider, :society, society_id})

    # Delete all channels in society
    @table_name
    |> :ets.match({{provider, :channel, society_id, :"$1"}, :_})
    |> Enum.each(fn [channel_id] ->
      :ets.delete(@table_name, {provider, :channel, society_id, channel_id})
    end)

    :ok
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.error("Failed to delete society: #{inspect(e)}")
      {:error, :delete_failed}
  end

  @impl true
  @spec delete_channel(term(), term(), term()) :: :ok | {:error, term()}
  def delete_channel(provider, society_id, channel_id) do
    :ets.delete(@table_name, {provider, :channel, society_id, channel_id})
    :ok
  rescue
    e in [ArgumentError, ErlangError] ->
      Logger.error("Failed to delete channel: #{inspect(e)}")
      {:error, :delete_failed}
  end

  # ----------------------------------------------------------------------------
  # Private Helpers
  # ----------------------------------------------------------------------------

  defp seed_default_data do
    providers = [:openai, :anthropic, :ollama, :lmstudio]

    Enum.each(providers, fn provider ->
      # Create default societies
      societies = [
        {
          "general",
          "General",
          "General discussion and Q&A",
          ["general", "random", "announcements"]
        },
        {
          "development",
          "Development",
          "Software development and engineering",
          ["code-review", "architecture", "debugging"]
        },
        {
          "research",
          "Research",
          "Research and experimentation",
          ["papers", "experiments", "data-analysis"]
        }
      ]

      Enum.each(societies, fn {id, name, desc, channels} ->
        society = %{
          id: id,
          name: name,
          description: desc,
          icon: nil,
          created_at: DateTime.truncate(DateTime.utc_now(), :second)
        }

        key = {provider, :society, society.id}
        :ets.insert(@table_name, {key, society})

        # Create channels for society
        Enum.each(channels, fn channel_name ->
          channel = %{
            id: channel_name,
            society_id: id,
            name: channel_name,
            description: nil,
            unread_count: Enum.random(0..5),
            created_at: DateTime.truncate(DateTime.utc_now(), :second)
          }

          channel_key = {provider, :channel, society.id, channel.id}
          :ets.insert(@table_name, {channel_key, channel})
        end)
      end)
    end)
  end

  defp generate_society_id(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "_")
    |> String.trim("_")
  end

  defp generate_channel_id(name) do
    name
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9]+/, "_")
    |> String.trim("_")
  end

  # ----------------------------------------------------------------------------
  # Test Helpers
  # ----------------------------------------------------------------------------

  @doc """
  Clears all data from the directory (for testing).
  """
  @spec clear_all() :: term()
  def clear_all do
    :ets.delete_all_objects(@table_name)
    :ok
  end

  @doc """
  Gets the total number of societies.
  """
  @spec count_societies() :: non_neg_integer()
  def count_societies do
    @table_name
    |> :ets.match({{:_, :society, :_}, :_})
    |> length()
  end

  @doc """
  Gets the total number of channels.
  """
  @spec count_channels() :: non_neg_integer()
  def count_channels do
    @table_name
    |> :ets.match({{:_, :channel, :_, :_}, :_})
    |> length()
  end
end
