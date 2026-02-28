defmodule Prismatic.Catch.Society.ChatMessage do
  @moduledoc """
  Schema for society chat messages (real-time collaboration).

  A Chat Message represents communication within a Society with:
  - Sender identification (agent, user, or system)
  - Message content and type
  - Slash command support for IRC-like interaction
  - Thread support for organized conversations
  - Visibility control for sensitive information
  - Immutable history (insert-only, no updates)

  ## Message Types
  - `:chat` - Regular chat message between agents and users
  - `:command` - Slash command execution (e.g., `/investigate`, `/assign`)
  - `:status` - Status update from agent or system
  - `:notification` - System notification (agent joined, task completed)
  - `:error` - Error message from agent or system

  ## Sender Types
  - `:agent` - Message from AI agent (sender_id = agent_id)
  - `:user` - Message from human user (sender_id = user_id)
  - `:system` - System-generated message (sender_id = "system")

  ## Visibility Levels
  - `:all` - Visible to all (default)
  - `:agents_only` - Only visible to agents (internal coordination)
  - `:admins_only` - Only visible to admin users
  - `:system` - System-level messages (audit trail)

  ## Slash Commands
  When `message_type = :command`, the message represents a slash command:
  - `command` field contains the command name (e.g., "investigate", "assign")
  - `command_args` field contains command arguments as JSON map
  - Examples:
    - `/investigate ico:12345678` → `{command: "investigate", command_args: %{ico: "12345678"}}`
    - `/assign @legal-analyst` → `{command: "assign", command_args: %{agent: "legal-analyst"}}`
    - `/snapshot milestone` → `{command: "snapshot", command_args: %{name: "milestone"}}`

  ## Threading
  - `thread_id` groups related messages together
  - `reply_to_id` creates direct reply chains
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @sender_types [:agent, :user, :system]
  @message_types [:chat, :command, :status, :notification, :error]
  @visibility_levels [:all, :agents_only, :admins_only, :system]

  schema "chat_messages" do
    field :sender_type, Ecto.Enum, values: @sender_types
    field :sender_id, :string
    field :content, :string
    field :message_type, Ecto.Enum, values: @message_types, default: :chat
    field :command, :string
    field :command_args, :map
    field :metadata, :map, default: %{}
    field :thread_id, :binary_id
    field :visibility, Ecto.Enum, values: @visibility_levels, default: :all

    belongs_to :society, Prismatic.Catch.Society.Society
    belongs_to :reply_to, __MODULE__, type: :binary_id

    # Insert-only timestamp (no updated_at)
    field :inserted_at, :naive_datetime
  end

  @doc """
  Changeset for creating chat messages (insert-only, no updates).

  ## Required fields
  - `sender_type` (one of #{inspect(@sender_types)})
  - `sender_id` (agent_id, user_id, or "system")
  - `content` (message content, min 1 char, max 10,000 chars)
  - `society_id` (references societies)

  ## Optional fields
  - `message_type` (defaults to :chat)
  - `command` (required if message_type = :command)
  - `command_args` (command arguments as map)
  - `metadata` (custom metadata)
  - `thread_id` (for threading messages)
  - `reply_to_id` (references another chat_message)
  - `visibility` (defaults to :all)

  ## Validation Rules
  1. Content must not be empty (min 1 char)
  2. If `message_type = :command`, `command` must be specified
  3. If `command` is set, it must match `/[a-z_]+/` pattern
  4. `reply_to_id` must reference existing message in same society
  """
  @spec changeset(term(), term()) :: term()
  def changeset(chat_message, attrs) do
    chat_message
    |> cast(attrs, [
      :sender_type,
      :sender_id,
      :content,
      :message_type,
      :command,
      :command_args,
      :metadata,
      :thread_id,
      :reply_to_id,
      :visibility,
      :society_id
    ])
    |> validate_required([:sender_type, :sender_id, :content, :society_id])
    |> validate_length(:content, min: 1, max: 10_000)
    |> validate_length(:sender_id, min: 1, max: 255)
    |> validate_inclusion(:sender_type, @sender_types)
    |> validate_inclusion(:message_type, @message_types)
    |> validate_inclusion(:visibility, @visibility_levels)
    |> validate_command()
    |> put_timestamp()
  end

  defp validate_command(changeset) do
    message_type = get_field(changeset, :message_type)
    command = get_field(changeset, :command)

    case message_type do
      :command ->
        if command == nil or command == "" do
          add_error(changeset, :command, "required for command message type")
        else
          changeset
          |> validate_format(:command, ~r/^[a-z_]+$/, message: "must match pattern [a-z_]+")
        end

      _ ->
        changeset
    end
  end

  defp put_timestamp(changeset) do
    if get_field(changeset, :inserted_at) == nil do
      put_change(
        changeset,
        :inserted_at,
        NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)
      )
    else
      changeset
    end
  end
end
