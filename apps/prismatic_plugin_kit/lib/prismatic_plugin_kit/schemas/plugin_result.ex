defmodule PrismaticPluginKit.Schemas.PluginResult do
  @moduledoc """
  Standardized result structure for plugin operations.

  All plugin operations return results in this standardized format to ensure
  consistency across different plugin types and implementations.

  ## Fields

  - `:action` - The action that was performed (atom)
  - `:data` - The result data (varies by action and plugin)
  - `:metadata` - Additional metadata about the operation
  - `:timestamp` - When the operation was completed
  - `:plugin` - Information about the plugin that generated this result

  ## Examples

      # Search result
      %PluginResult{
        action: :search,
        data: [
          %{source: :my_plugin, title: "Result 1", ...},
          %{source: :my_plugin, title: "Result 2", ...}
        ],
        metadata: %{
          query: "search term",
          count: 2,
          page: 1,
          total_pages: 5
        },
        timestamp: ~U[2025-01-01 12:00:00Z],
        plugin: %{name: :my_plugin, version: "1.0.0"}
      }

      # Details result
      %PluginResult{
        action: :details,
        data: %{
          source: :my_plugin,
          source_id: "123",
          data: %{name: "John Doe", email: "john@example.com"}
        },
        metadata: %{source_id: "123", cached: false},
        timestamp: ~U[2025-01-01 12:00:00Z],
        plugin: %{name: :my_plugin, version: "1.0.0"}
      }

      # Validation result
      %PluginResult{
        action: :validate,
        data: %{
          valid: true,
          confidence: 0.95,
          issues: []
        },
        metadata: %{rules_applied: 15, duration_ms: 45},
        timestamp: ~U[2025-01-01 12:00:00Z],
        plugin: %{name: :validator_plugin, version: "2.1.0"}
      }

  ## Plugin Information

  The `:plugin` field contains metadata about the plugin that generated the result:

      %{
        name: :plugin_name,      # Plugin identifier
        version: "1.0.0",        # Plugin version
        type: :source            # Plugin type (optional)
      }

  ## Data Formats by Action

  ### :search
  - List of search result maps with standardized fields
  - Each result should include: source, source_id, title, data, confidence, timestamp

  ### :details
  - Single detailed resource map
  - Should include: source, source_id, data, timestamp

  ### :validate
  - Validation result map with: valid (boolean), confidence (float), issues (list)

  ### :analyze
  - Analysis result map with findings, metrics, or computed values

  ### :export
  - Export result with: format, destination, size, success status

  ## JSON Serialization

  PluginResult structs can be serialized to JSON for API responses:

      iex> result = %PluginResult{action: :search, data: [], metadata: %{}}
      iex> Jason.encode!(result)
      "{\"action\":\"search\",\"data\":[],\"metadata\":{},...}"

  ## Validation

  Use `valid?/1` to check if a PluginResult is properly formed:

      iex> PluginResult.valid?(%PluginResult{action: :search, data: []})
      true

      iex> PluginResult.valid?(%{action: :search})  # Not a PluginResult struct
      false
  """

  @enforce_keys [:action, :data, :timestamp]

  @type action :: atom()
  @type data :: term()
  @type metadata :: map()
  @type plugin_info :: %{
          name: atom(),
          version: String.t(),
          type: atom() | nil
        }

  @type t :: %__MODULE__{
          action: action(),
          data: data(),
          metadata: metadata(),
          timestamp: DateTime.t(),
          plugin: plugin_info() | nil
        }

  defstruct [
    :action,
    :data,
    metadata: %{},
    timestamp: nil,
    plugin: nil
  ]

  @doc """
  Create a new PluginResult with automatic timestamp.

  ## Options

  - `:action` - Required. The action that was performed
  - `:data` - Required. The result data
  - `:metadata` - Optional. Additional metadata (default: %{})
  - `:plugin` - Optional. Plugin information
  - `:timestamp` - Optional. Custom timestamp (default: current UTC time)

  ## Examples

      iex> PluginResult.new(action: :search, data: [])
      %PluginResult{
        action: :search,
        data: [],
        metadata: %{},
        timestamp: ~U[2025-01-01 12:00:00Z],
        plugin: nil
      }

      iex> PluginResult.new(
      ...>   action: :search,
      ...>   data: [%{title: "Result"}],
      ...>   metadata: %{count: 1},
      ...>   plugin: %{name: :my_plugin, version: "1.0.0"}
      ...> )
  """
  @spec new(keyword()) :: t()
  def new(opts) do
    action = Keyword.fetch!(opts, :action)
    data = Keyword.fetch!(opts, :data)
    metadata = Keyword.get(opts, :metadata, %{})
    plugin = Keyword.get(opts, :plugin)
    timestamp = Keyword.get(opts, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))

    %__MODULE__{
      action: action,
      data: data,
      metadata: metadata,
      plugin: plugin,
      timestamp: timestamp
    }
  end

  @doc """
  Validate if a PluginResult is properly formed.

  Checks:
  - Is a PluginResult struct
  - Has required fields (action, data, timestamp)
  - Action is an atom
  - Timestamp is a DateTime
  - Metadata is a map
  - Plugin info is valid (if present)

  ## Examples

      iex> result = PluginResult.new(action: :search, data: [])
      iex> PluginResult.valid?(result)
      true

      iex> PluginResult.valid?(%{action: :search, data: []})
      false

      iex> PluginResult.valid?(%PluginResult{action: "search", data: []})
      false
  """
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{
        action: action,
        data: _data,
        metadata: metadata,
        timestamp: timestamp,
        plugin: plugin
      })
      when is_atom(action) and is_map(metadata) and is_struct(timestamp, DateTime) do
    valid_plugin_info?(plugin)
  end

  def valid?(_), do: false

  @doc """
  Convert PluginResult to a JSON-serializable map.

  ## Examples

      iex> result = PluginResult.new(action: :search, data: [])
      iex> PluginResult.to_map(result)
      %{
        action: :search,
        data: [],
        metadata: %{},
        timestamp: ~U[2025-01-01 12:00:00Z],
        plugin: nil
      }
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = result) do
    %{
      action: result.action,
      data: result.data,
      metadata: result.metadata,
      timestamp: result.timestamp,
      plugin: result.plugin
    }
  end

  @doc """
  Add or update metadata in a PluginResult.

  ## Examples

      iex> result = PluginResult.new(action: :search, data: [])
      iex> PluginResult.put_metadata(result, :count, 0)
      %PluginResult{metadata: %{count: 0}, ...}

      iex> result = PluginResult.new(action: :search, data: [])
      iex> PluginResult.put_metadata(result, %{count: 0, page: 1})
      %PluginResult{metadata: %{count: 0, page: 1}, ...}
  """
  @spec put_metadata(t(), atom() | map(), term()) :: t()
  def put_metadata(%__MODULE__{} = result, key, value) when is_atom(key) do
    %{result | metadata: Map.put(result.metadata, key, value)}
  end

  def put_metadata(%__MODULE__{} = result, metadata_map) when is_map(metadata_map) do
    %{result | metadata: Map.merge(result.metadata, metadata_map)}
  end

  @doc """
  Set plugin information in a PluginResult.

  ## Examples

      iex> result = PluginResult.new(action: :search, data: [])
      iex> PluginResult.put_plugin(result, name: :my_plugin, version: "1.0.0")
      %PluginResult{plugin: %{name: :my_plugin, version: "1.0.0"}, ...}
  """
  @spec put_plugin(t(), keyword() | map()) :: t()
  def put_plugin(%__MODULE__{} = result, plugin_info) when is_list(plugin_info) do
    plugin_map = Enum.into(plugin_info, %{})
    %{result | plugin: plugin_map}
  end

  def put_plugin(%__MODULE__{} = result, plugin_info) when is_map(plugin_info) do
    %{result | plugin: plugin_info}
  end

  @doc """
  Get the result count for list-type data.

  Returns the number of items in the data field if it's a list,
  or 1 if it's a single item, or 0 if data is nil/empty.

  ## Examples

      iex> result = PluginResult.new(action: :search, data: [1, 2, 3])
      iex> PluginResult.count(result)
      3

      iex> result = PluginResult.new(action: :details, data: %{id: 1})
      iex> PluginResult.count(result)
      1

      iex> result = PluginResult.new(action: :search, data: [])
      iex> PluginResult.count(result)
      0
  """
  @spec count(t()) :: non_neg_integer()
  def count(%__MODULE__{data: data}) when is_list(data), do: length(data)
  def count(%__MODULE__{data: nil}), do: 0
  def count(%__MODULE__{data: data}) when is_map(data) and map_size(data) == 0, do: 0
  def count(%__MODULE__{data: _}), do: 1

  # Private helper functions

  defp valid_plugin_info?(nil), do: true

  defp valid_plugin_info?(%{name: name, version: version})
       when is_atom(name) and is_binary(version) do
    true
  end

  defp valid_plugin_info?(%{name: name, version: version, type: type})
       when is_atom(name) and is_binary(version) and is_atom(type) do
    true
  end

  defp valid_plugin_info?(_), do: false

  # Jason encoder for JSON serialization
  if Code.ensure_loaded?(Jason) do
    defimpl Jason.Encoder, for: __MODULE__ do
      def encode(result, opts) do
        result
        |> PrismaticPluginKit.Schemas.PluginResult.to_map()
        |> Jason.Encode.map(opts)
      end
    end
  end
end
