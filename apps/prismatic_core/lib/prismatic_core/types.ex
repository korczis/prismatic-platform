defmodule PrismaticCore.Types do
  @moduledoc """
  Core type definitions shared across the Prismatic Platform.

  This module defines common types used throughout the platform to ensure
  consistency and type safety across different applications and modules.

  ## Common Types

  ### Basic Types
  - `uuid/0` - UUID string
  - `timestamp/0` - UTC datetime
  - `reason/0` - Error reason

  ### Storage Types
  - `storage_key/0` - Storage key type
  - `storage_value/0` - Storage value type
  - `storage_adapter/0` - Storage adapter reference

  ### LLM Types
  - `llm_provider/0` - LLM provider identifier
  - `llm_message/0` - Chat message
  - `llm_response/0` - LLM response

  ### Agent Types
  - `agent_id/0` - Agent identifier
  - `task_id/0` - Task identifier
  - `capability/0` - Agent capability

  ## Usage

      import PrismaticCore.Types

      @spec process_data(storage_key(), storage_value()) :: {:ok, term()} | {:error, reason()}
      def process_data(key, value) do
        # Implementation
      end

  """

  # UUID and Identifier Types

  @typedoc "UUID string in standard format"
  @type uuid :: String.t()

  @typedoc "Unique identifier (usually UUID)"
  @type id :: uuid()

  @typedoc "Named identifier (human-readable)"
  @type name :: String.t()

  @typedoc "Slug identifier (URL-friendly)"
  @type slug :: String.t()

  # Time and Duration Types

  @typedoc "UTC datetime"
  @type timestamp :: DateTime.t()

  @typedoc "Naive datetime"
  @type naive_timestamp :: NaiveDateTime.t()

  @typedoc "Duration in milliseconds"
  @type duration_ms :: non_neg_integer()

  @typedoc "Duration in microseconds"
  @type duration_us :: non_neg_integer()

  # Result and Error Types

  @typedoc "Generic error reason"
  @type reason :: atom() | String.t() | map()

  @typedoc "Standard result tuple"
  @type result(success) :: {:ok, success} | {:error, reason()}

  @typedoc "Standard result with value"
  @type result :: result(term())

  @typedoc "Status indicator"
  @type status :: :active | :inactive | :pending | :processing | :completed | :failed | :error

  # Configuration Types

  @typedoc "Configuration map"
  @type config :: map()

  @typedoc "Options keyword list"
  @type options :: keyword()

  @typedoc "Metadata map"
  @type metadata :: map()

  # Storage Types

  @typedoc "Storage key (string, atom, or integer)"
  @type storage_key :: String.t() | atom() | integer()

  @typedoc "Storage value (any serializable term)"
  @type storage_value :: term()

  @typedoc "Storage adapter reference"
  @type storage_adapter :: term()

  @typedoc "Storage adapter type"
  @type storage_adapter_type :: :ets | :ecto | :meilisearch | :kuzudb | :redis | :s3

  @typedoc "Storage operation type"
  @type storage_operation :: :get | :put | :delete | :exists | :query | :stream

  @typedoc "Storage batch items"
  @type storage_batch :: [{storage_key(), storage_value()}] | %{storage_key() => storage_value()}

  # LLM Types

  @typedoc "LLM provider identifier"
  @type llm_provider :: :openai | :anthropic | :ollama | :lmstudio

  @typedoc "LLM model identifier"
  @type llm_model :: String.t()

  @typedoc "LLM message role"
  @type llm_role :: :system | :user | :assistant

  @typedoc "LLM chat message"
  @type llm_message :: %{
    role: llm_role(),
    content: String.t(),
    metadata: metadata()
  }

  @typedoc "LLM chat messages list"
  @type llm_messages :: [llm_message()]

  @typedoc "LLM response"
  @type llm_response :: %{
    content: String.t(),
    model: llm_model(),
    usage: %{
      prompt_tokens: non_neg_integer(),
      completion_tokens: non_neg_integer(),
      total_tokens: non_neg_integer()
    },
    metadata: metadata()
  }

  @typedoc "LLM embedding vector"
  @type llm_embedding :: [float()]

  @typedoc "LLM memory type"
  @type llm_memory_type :: :short | :long | :vector | :episodic

  # Agent Types

  @typedoc "Agent identifier"
  @type agent_id :: id()

  @typedoc "Agent type/role"
  @type agent_type :: String.t()

  @typedoc "Agent capability"
  @type capability :: String.t()

  @typedoc "Agent capabilities list"
  @type capabilities :: [capability()]

  @typedoc "Agent status"
  @type agent_status :: :idle | :busy | :error | :stopped

  @typedoc "Task identifier"
  @type task_id :: id()

  @typedoc "Task type"
  @type task_type :: String.t()

  @typedoc "Task priority"
  @type task_priority :: :low | :normal | :high | :critical

  @typedoc "Task execution status"
  @type task_status :: :pending | :running | :completed | :failed | :cancelled | :timeout

  @typedoc "Agent task"
  @type agent_task :: %{
    id: task_id(),
    type: task_type(),
    input: map(),
    priority: task_priority(),
    timeout: duration_ms(),
    metadata: metadata()
  }

  @typedoc "Agent task response"
  @type agent_task_response :: %{
    task_id: task_id(),
    status: task_status(),
    output: map(),
    duration_ms: duration_ms(),
    metadata: metadata()
  }

  # OSINT Types

  @typedoc "OSINT source type"
  @type osint_source_type :: String.t()

  @typedoc "OSINT investigation type"
  @type osint_investigation_type :: String.t()

  @typedoc "OSINT data classification"
  @type osint_classification :: :public | :restricted | :confidential | :secret

  # Network Types

  @typedoc "Node identifier"
  @type node_id :: atom()

  @typedoc "Process identifier"
  @type process_id :: pid()

  @typedoc "Registry key"
  @type registry_key :: term()

  # Telemetry Types

  @typedoc "Telemetry event name"
  @type telemetry_event :: [atom()]

  @typedoc "Telemetry measurements"
  @type telemetry_measurements :: map()

  @typedoc "Telemetry metadata"
  @type telemetry_metadata :: map()

  # Health Types

  @typedoc "Health status"
  @type health_status :: :healthy | :degraded | :unhealthy | :unknown

  @typedoc "Health check result"
  @type health_result :: :ok | {:ok, map()} | {:error, reason()}

  # Version Types

  @typedoc "Version number"
  @type version :: non_neg_integer()

  @typedoc "Semantic version string"
  @type version_string :: String.t()

  # Performance Types

  @typedoc "Performance metrics"
  @type performance_metrics :: %{
    duration_ms: duration_ms(),
    memory_usage: non_neg_integer(),
    cpu_usage: float(),
    operations_count: non_neg_integer()
  }

  # Pagination Types

  @typedoc "Page number (1-based)"
  @type page :: pos_integer()

  @typedoc "Page size"
  @type page_size :: pos_integer()

  @typedoc "Pagination offset"
  @type offset :: non_neg_integer()

  @typedoc "Pagination limit"
  @type limit :: pos_integer()

  @typedoc "Pagination parameters"
  @type pagination :: %{
    page: page(),
    page_size: page_size(),
    offset: offset(),
    limit: limit(),
    total: non_neg_integer()
  }

  # Query Types

  @typedoc "Query filter"
  @type query_filter :: map()

  @typedoc "Query sort order"
  @type sort_order :: :asc | :desc

  @typedoc "Query sort field"
  @type sort_field :: atom() | String.t()

  @typedoc "Query sorting"
  @type query_sort :: [{sort_field(), sort_order()}]

  @typedoc "Generic query structure"
  @type query :: %{
    filters: query_filter(),
    sort: query_sort(),
    pagination: pagination(),
    options: options()
  }

  # Validation Types

  @typedoc "Validation error"
  @type validation_error :: {atom(), String.t()}

  @typedoc "Validation errors list"
  @type validation_errors :: [validation_error()]

  @typedoc "Validation result"
  @type validation_result :: :ok | {:error, validation_errors()}

  # Serialization Types

  @typedoc "JSON-encodable value"
  @type json_value :: String.t() | number() | boolean() | nil | json_object() | json_array()

  @typedoc "JSON object"
  @type json_object :: %{String.t() => json_value()}

  @typedoc "JSON array"
  @type json_array :: [json_value()]

  # Security Types

  @typedoc "API key"
  @type api_key :: String.t()

  @typedoc "Authentication token"
  @type auth_token :: String.t()

  @typedoc "Permission"
  @type permission :: atom()

  @typedoc "Role"
  @type role :: atom()

  @typedoc "Security context"
  @type security_context :: %{
    user_id: id(),
    roles: [role()],
    permissions: [permission()],
    metadata: metadata()
  }

  # File Types

  @typedoc "File path"
  @type file_path :: String.t()

  @typedoc "File extension"
  @type file_extension :: String.t()

  @typedoc "MIME type"
  @type mime_type :: String.t()

  @typedoc "File size in bytes"
  @type file_size :: non_neg_integer()

  # Communication Types

  @typedoc "Message type"
  @type message_type :: atom()

  @typedoc "Message payload"
  @type message_payload :: term()

  @typedoc "Inter-process message"
  @type message :: %{
    type: message_type(),
    payload: message_payload(),
    metadata: metadata()
  }

  # Environment Types

  @typedoc "Environment name"
  @type environment :: :dev | :test | :prod

  @typedoc "Log level"
  @type log_level :: :debug | :info | :warn | :error

  # Utility Functions

  @doc """
  Checks if a value is a valid UUID.

  ## Examples

      iex> PrismaticCore.Types.uuid?("550e8400-e29b-41d4-a716-446655440000")
      true

      iex> PrismaticCore.Types.uuid?("not-a-uuid")
      false

  """
  @spec uuid?(term()) :: boolean()
  def uuid?(value) when is_binary(value) do
    PrismaticCore.Utils.UUID.valid_uuid?(value)
  end

  def uuid?(_), do: false

  @doc """
  Converts a value to a string representation.

  ## Examples

      iex> PrismaticCore.Types.to_string_safe(:atom)
      "atom"

      iex> PrismaticCore.Types.to_string_safe(123)
      "123"

  """
  @spec to_string_safe(term()) :: String.t()
  def to_string_safe(value) when is_binary(value), do: value
  @spec to_string_safe(term()) :: term()
  def to_string_safe(value) when is_atom(value), do: Atom.to_string(value)
  def to_string_safe(value), do: inspect(value)

  @doc """
  Validates that a map contains all required keys.

  ## Examples

      iex> PrismaticCore.Types.validate_required_keys(%{a: 1, b: 2}, [:a, :b])
      :ok

      iex> PrismaticCore.Types.validate_required_keys(%{a: 1}, [:a, :b])
      {:error, [:b]}

  """
  @spec validate_required_keys(map(), [atom()]) :: :ok | {:error, [atom()]}
  def validate_required_keys(map, required_keys) when is_map(map) and is_list(required_keys) do
    # Deduplicate required keys before checking
    unique_required_keys = Enum.uniq(required_keys)
    missing_keys = unique_required_keys -- Map.keys(map)

    case missing_keys do
      [] -> :ok
      missing -> {:error, missing}
    end
  end

  @doc """
  Creates a standardized error tuple with additional context.

  ## Examples

      iex> PrismaticCore.Types.error(:not_found, "User not found")
      {:error, %{reason: :not_found, message: "User not found"}}

  """
  @spec error(reason(), String.t(), metadata()) :: {:error, map()}
  def error(reason, message, context \\ %{}) do
    # Context values override default reason/message if present
    base = %{reason: reason, message: message}
    {:error, Map.merge(base, context)}
  end

  @doc """
  Creates a standardized success tuple.

  ## Examples

      iex> PrismaticCore.Types.success("Operation completed")
      {:ok, "Operation completed"}

  """
  @spec success(term()) :: {:ok, term()}
  def success(data), do: {:ok, data}
end
