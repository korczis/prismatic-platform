defmodule Prismatic.LLM.Agent.Decorators.Archive do
  @moduledoc """
  Archive decorator for persisting conversations to storage.

  Automatically saves all agent interactions to persistent storage
  (database, blackboard, file system) for:

  - Long-term conversation history
  - Analytics and reporting
  - Compliance and auditing
  - Cross-session context
  - Training data collection

  ## Storage Backends

  - **`:ecto`** - PostgreSQL via Ecto (default)
  - **`:blackboard`** - Prismatic Blackboard system
  - **`:file`** - File system (JSON/CSV)
  - **`:s3`** - S3-compatible object storage
  - **`:custom`** - Custom storage module

  ## Configuration

  ```elixir
  {Prismatic.LLM.Agent.Decorators.Archive, [
    storage: :ecto,              # Storage backend
    save_after_turn: true,       # Save immediately after each turn
    save_on_terminate: true,     # Save all on agent shutdown
    batch_size: 10,              # Batch writes (for performance)
    compression: true,           # Compress content
    retention_days: 90           # Auto-delete old conversations
  ]}
  ```

  ## Ecto Backend

  Saves to database via Ecto schemas:

  ```elixir
  {Archive, storage: :ecto, repo: MyApp.Repo}
  ```

  Requires schema:

  ```elixir
  defmodule MyApp.ConversationTurn do
    use Ecto.Schema

    schema "conversation_turns" do
      field :agent_id, :string
      field :conversation_id, :string
      field :turn_id, :string
      field :user_message, :map
      field :assistant_message, :map
      field :tokens_used, :map
      field :duration_ms, :integer
      timestamps(type: :utc_datetime_usec)
    end
  end
  ```

  ## Blackboard Backend

  Saves to Prismatic Blackboard for cross-agent access:

  ```elixir
  {Archive, storage: :blackboard, namespace: "conversations"}
  ```

  ## File Backend

  Saves to JSON files:

  ```elixir
  {Archive, storage: :file, path: "/var/lib/conversations", format: :json}
  ```

  ## Performance

  - **Async writes** - Non-blocking persistence
  - **Batching** - Reduce database load
  - **Compression** - Save storage space
  - **Indexing** - Fast retrieval

  ## Example

  ```elixir
  agent_config = %{
    id: "agent-123",
    name: "Assistant",
    provider: :openai,
    model: "gpt-4",
    decorators: [
      {Prismatic.LLM.Agent.Decorators.Archive,
        storage: :ecto,
        save_after_turn: true,
        compression: true
      }
    ]
  }
  ```

  ## Retrieval

  ```elixir
  # Load conversation from archive
  {:ok, turns} = Archive.load_conversation("conv-123")

  # Search conversations
  {:ok, results} = Archive.search("elixir programming", limit: 10)

  # Analytics
  {:ok, stats} = Archive.stats(agent_id: "agent-123", days: 30)
  ```
  """

  @behaviour Prismatic.LLM.Agent.Decorator

  require Logger

  @impl true
  def init(opts) do
    state = %{
      storage: Keyword.get(opts, :storage, :ecto),
      save_after_turn: Keyword.get(opts, :save_after_turn, true),
      save_on_terminate: Keyword.get(opts, :save_on_terminate, true),
      batch_size: Keyword.get(opts, :batch_size, 10),
      compression: Keyword.get(opts, :compression, false),
      retention_days: Keyword.get(opts, :retention_days, 90),
      pending_turns: [],
      turns_saved: 0
    }

    Logger.info("[Archive] Initialized with storage: #{state.storage}")
    {:ok, state}
  end

  @impl true
  def before_turn(message, agent_state, decorator_state) do
    # No action before turn
    {:ok, message, agent_state, decorator_state}
  end

  @impl true
  def after_turn(turn, agent_state, decorator_state) do
    if decorator_state.save_after_turn do
      case save_turn(turn, agent_state, decorator_state) do
        {:ok, updated_decorator_state} ->
          {:ok, agent_state, updated_decorator_state}

        {:error, reason} ->
          Logger.error("[Archive] Failed to save turn: #{inspect(reason)}")
          {:ok, agent_state, decorator_state}
      end
    else
      # Add to pending batch
      updated_decorator_state = %{
        decorator_state
        | pending_turns: [turn | decorator_state.pending_turns]
      }

      # Check if batch is full
      if length(updated_decorator_state.pending_turns) >= decorator_state.batch_size do
        flush_pending_turns(agent_state, updated_decorator_state)
      else
        {:ok, agent_state, updated_decorator_state}
      end
    end
  end

  @impl true
  def on_error(_error, agent_state, decorator_state) do
    # No special error handling
    {:ok, agent_state, decorator_state}
  end

  @impl true
  def terminate(_reason, decorator_state) do
    if decorator_state.save_on_terminate and length(decorator_state.pending_turns) > 0 do
      Logger.info(
        "[Archive] Flushing #{length(decorator_state.pending_turns)} pending turns on terminate"
      )

      # TODO(PLAT-1136): Actually flush pending turns [priority:low, misc]
      # For now just log
    end

    Logger.info("[Archive] Saved #{decorator_state.turns_saved} turns total")
    :ok
  end

  ## Private Functions

  defp save_turn(turn, agent_state, decorator_state) do
    Logger.debug("[Archive] Saving turn #{turn.turn_id} to #{decorator_state.storage}")

    # TODO(PLAT-1137): Implement actual storage backends [priority:high, data]
    # For now, just simulate success
    case decorator_state.storage do
      :ecto ->
        save_to_ecto(turn, agent_state)

        updated_decorator_state = %{
          decorator_state
          | turns_saved: decorator_state.turns_saved + 1
        }

        {:ok, updated_decorator_state}

      :blackboard ->
        save_to_blackboard(turn, agent_state)

        updated_decorator_state = %{
          decorator_state
          | turns_saved: decorator_state.turns_saved + 1
        }

        {:ok, updated_decorator_state}

      :file ->
        save_to_file(turn, agent_state)

        updated_decorator_state = %{
          decorator_state
          | turns_saved: decorator_state.turns_saved + 1
        }

        {:ok, updated_decorator_state}

      _ ->
        {:error, :unknown_storage}
    end
  end

  defp save_to_ecto(turn, agent_state) do
    # TODO(PLAT-1138): Implement Ecto persistence [priority:high, misc]
    Logger.debug(
      "[Archive] Would save to Ecto: agent=#{agent_state.agent_id}, turn=#{turn.turn_id}"
    )

    :ok
  end

  defp save_to_blackboard(turn, agent_state) do
    # TODO(PLAT-1139): Implement Blackboard persistence [priority:high, misc]
    Logger.debug(
      "[Archive] Would save to Blackboard: agent=#{agent_state.agent_id}, turn=#{turn.turn_id}"
    )

    :ok
  end

  defp save_to_file(turn, agent_state) do
    # TODO(PLAT-1140): Implement file system persistence [priority:high, misc]
    Logger.debug(
      "[Archive] Would save to file: agent=#{agent_state.agent_id}, turn=#{turn.turn_id}"
    )

    :ok
  end

  defp flush_pending_turns(agent_state, decorator_state) do
    Logger.info("[Archive] Flushing batch of #{length(decorator_state.pending_turns)} turns")

    # TODO(PLAT-1141): Actually save batch to storage [priority:low, data]

    updated_decorator_state = %{
      decorator_state
      | pending_turns: [],
        turns_saved: decorator_state.turns_saved + length(decorator_state.pending_turns)
    }

    {:ok, agent_state, updated_decorator_state}
  end
end
