defmodule PrismaticMcp.Cooperation.ToolContract do
  @moduledoc """
  MCP Tool Contract validation with strict JSON schema enforcement.

  Prevents tool hallucination by validating all tool calls against predefined contracts.
  Implements the three core MCP cooperation tools with comprehensive schema validation.

  ## Core Tools

  ### 1. blackboard.write_event

  Post structured events to the blackboard for observability and coordination.

  **Schema**:
  ```json
  {
    "event_type": "string (required)",
    "session_id": "string (required)",
    "agent_id": "string (required)",
    "payload": "object (required)",
    "timestamp": "ISO 8601 datetime (auto-generated)",
    "metadata": "object (optional)"
  }
  ```

  ### 2. fs.dump

  Write redacted state dumps to ~/.prismatic/logs/dumps/ for mycelial introspection.

  **Schema**:
  ```json
  {
    "dump_id": "string (required)",
    "session_id": "string (required)",
    "agent_id": "string (required)",
    "content": "string (required)",
    "redacted_fields": "array of strings (optional)",
    "compression": "none | gzip | zstd (default: none)"
  }
  ```

  ### 3. ui.note

  Display user-facing notifications with severity levels.

  **Schema**:
  ```json
  {
    "message": "string (required)",
    "severity": "info | warning | error | critical (required)",
    "session_id": "string (optional)",
    "agent_id": "string (required)",
    "dismissible": "boolean (default: true)",
    "timeout_ms": "integer (optional)"
  }
  ```

  ## Anti-Hallucination Features

  - ✅ Strict schema validation prevents invalid tool calls
  - ✅ Unknown tools are rejected immediately
  - ✅ Type checking for all parameters
  - ✅ Required field enforcement
  - ✅ Enum validation for constrained values
  - ✅ Size limits on string fields
  - ✅ Comprehensive error messages for debugging
  """

  require Logger

  @type tool_name :: String.t()
  @type validation_error :: {atom(), String.t()}

  # Tool schemas
  @blackboard_event_schema %{
    required: [:event_type, :session_id, :agent_id, :payload],
    types: %{
      event_type: :string,
      session_id: :string,
      agent_id: :string,
      payload: :map,
      metadata: :map
    },
    constraints: %{
      event_type: %{max_length: 100},
      session_id: %{max_length: 100},
      agent_id: %{max_length: 100}
    }
  }

  @fs_dump_schema %{
    required: [:dump_id, :session_id, :agent_id, :content],
    types: %{
      dump_id: :string,
      session_id: :string,
      agent_id: :string,
      content: :string,
      redacted_fields: {:list, :string},
      compression: :string
    },
    constraints: %{
      dump_id: %{max_length: 100},
      session_id: %{max_length: 100},
      agent_id: %{max_length: 100},
      # 10 MB
      content: %{max_length: 10_000_000},
      compression: %{enum: ["none", "gzip", "zstd"]}
    },
    defaults: %{
      compression: "none",
      redacted_fields: []
    }
  }

  @ui_note_schema %{
    required: [:message, :severity, :agent_id],
    types: %{
      message: :string,
      severity: :string,
      session_id: :string,
      agent_id: :string,
      dismissible: :boolean,
      timeout_ms: :integer
    },
    constraints: %{
      message: %{max_length: 1000},
      severity: %{enum: ["info", "warning", "error", "critical"]},
      session_id: %{max_length: 100},
      agent_id: %{max_length: 100},
      # Max 5 minutes
      timeout_ms: %{min: 0, max: 300_000}
    },
    defaults: %{
      dismissible: true
    }
  }

  @tool_schemas %{
    "blackboard.write_event" => @blackboard_event_schema,
    "fs.dump" => @fs_dump_schema,
    "ui.note" => @ui_note_schema
  }

  @doc """
  Validates a tool call against its contract schema.

  ## Parameters

  - `tool_name` - Name of the tool being called
  - `args` - Arguments to validate

  ## Returns

  - `:ok` - Tool call is valid
  - `{:error, errors}` - Validation failed with list of errors

  ## Examples

      iex> PrismaticMcp.Cooperation.ToolContract.validate("blackboard.write_event", %{
      ...>   event_type: "agent.started",
      ...>   session_id: "coop_123",
      ...>   agent_id: "claude-1",
      ...>   payload: %{status: "active"}
      ...> })
      :ok

      iex> PrismaticMcp.Cooperation.ToolContract.validate("blackboard.write_event", %{})
      {:error, [
        {:missing_required, "event_type"},
        {:missing_required, "session_id"},
        {:missing_required, "agent_id"},
        {:missing_required, "payload"}
      ]}

      iex> PrismaticMcp.Cooperation.ToolContract.validate("unknown.tool", %{})
      {:error, [{:unknown_tool, "unknown.tool"}]}
  """
  @spec validate(tool_name(), map()) :: :ok | {:error, [validation_error()]}
  def validate(tool_name, args) do
    case Map.get(@tool_schemas, tool_name) do
      nil ->
        Logger.error("Unknown tool called: #{tool_name}")
        {:error, [{:unknown_tool, tool_name}]}

      schema ->
        errors =
          []
          |> validate_required_fields(args, schema.required)
          |> validate_types(args, schema.types)
          |> validate_constraints(args, schema.constraints)

        if Enum.empty?(errors) do
          :ok
        else
          {:error, errors}
        end
    end
  end

  @doc """
  Applies default values to tool arguments.

  ## Parameters

  - `tool_name` - Name of the tool
  - `args` - Tool arguments

  ## Returns

  - Updated arguments with defaults applied
  """
  @spec apply_defaults(tool_name(), map()) :: map()
  def apply_defaults(tool_name, args) do
    case Map.get(@tool_schemas, tool_name) do
      %{defaults: defaults} ->
        Map.merge(defaults, args)

      _ ->
        args
    end
  end

  @doc """
  Gets the schema for a specific tool.

  ## Parameters

  - `tool_name` - Name of the tool

  ## Returns

  - `{:ok, schema}` - Schema found
  - `{:error, :unknown_tool}` - Tool not found
  """
  @spec get_schema(tool_name()) :: {:ok, map()} | {:error, :unknown_tool}
  def get_schema(tool_name) do
    case Map.get(@tool_schemas, tool_name) do
      nil -> {:error, :unknown_tool}
      schema -> {:ok, schema}
    end
  end

  @doc """
  Lists all available tool names.

  ## Returns

  - List of tool names
  """
  @spec list_tools() :: [String.t()]
  def list_tools do
    Map.keys(@tool_schemas)
  end

  @doc """
  Generates JSON schema documentation for a tool.

  ## Parameters

  - `tool_name` - Name of the tool

  ## Returns

  - `{:ok, json_schema}` - JSON schema representation
  - `{:error, :unknown_tool}` - Tool not found
  """
  @spec generate_json_schema(tool_name()) :: {:ok, map()} | {:error, :unknown_tool}
  def generate_json_schema(tool_name) do
    case get_schema(tool_name) do
      {:ok, schema} ->
        json_schema = %{
          "$schema" => "http://json-schema.org/draft-07/schema#",
          "type" => "object",
          "title" => tool_name,
          "required" => Enum.map(schema.required, &to_string/1),
          "properties" => build_properties(schema.types, schema.constraints)
        }

        {:ok, json_schema}

      error ->
        error
    end
  end

  ## Private Functions

  defp validate_required_fields(errors, args, required) do
    required
    |> Enum.reduce(errors, fn field, acc ->
      if Map.has_key?(args, field) do
        acc
      else
        [{:missing_required, to_string(field)} | acc]
      end
    end)
  end

  defp validate_types(errors, args, types) do
    args
    |> Enum.reduce(errors, fn {key, value}, acc ->
      case Map.get(types, key) do
        nil ->
          [{:unknown_field, to_string(key)} | acc]

        expected_type ->
          if valid_type?(value, expected_type) do
            acc
          else
            [
              {:type_mismatch,
               "#{key}: expected #{inspect(expected_type)}, got #{inspect(value)}"}
              | acc
            ]
          end
      end
    end)
  end

  defp validate_constraints(errors, args, constraints) do
    args
    |> Enum.reduce(errors, fn {key, value}, acc ->
      case Map.get(constraints, key) do
        nil ->
          acc

        field_constraints ->
          validate_field_constraints(acc, key, value, field_constraints)
      end
    end)
  end

  defp validate_field_constraints(errors, key, value, constraints) do
    constraints
    |> Enum.reduce(errors, fn {constraint_type, constraint_value}, acc ->
      case validate_constraint(value, constraint_type, constraint_value) do
        :ok -> acc
        {:error, msg} -> [{:constraint_violation, "#{key}: #{msg}"} | acc]
      end
    end)
  end

  defp validate_constraint(value, :max_length, max) when is_binary(value) do
    if String.length(value) <= max do
      :ok
    else
      {:error, "exceeds max length #{max}"}
    end
  end

  defp validate_constraint(value, :min, min) when is_number(value) do
    if value >= min do
      :ok
    else
      {:error, "below minimum #{min}"}
    end
  end

  defp validate_constraint(value, :max, max) when is_number(value) do
    if value <= max do
      :ok
    else
      {:error, "exceeds maximum #{max}"}
    end
  end

  defp validate_constraint(value, :enum, allowed) when is_binary(value) do
    if value in allowed do
      :ok
    else
      {:error, "must be one of: #{Enum.join(allowed, ", ")}"}
    end
  end

  defp validate_constraint(_value, _type, _constraint), do: :ok

  defp valid_type?(value, :string), do: is_binary(value)
  defp valid_type?(value, :integer), do: is_integer(value)
  defp valid_type?(value, :boolean), do: is_boolean(value)
  defp valid_type?(value, :map), do: is_map(value)
  defp valid_type?(value, {:list, :string}), do: is_list(value) and Enum.all?(value, &is_binary/1)
  defp valid_type?(_value, _type), do: false

  defp build_properties(types, constraints) do
    types
    |> Enum.map(fn {key, type} ->
      property = %{
        "type" => json_type(type)
      }

      property =
        case Map.get(constraints, key) do
          nil -> property
          field_constraints -> Map.merge(property, build_json_constraints(field_constraints))
        end

      {to_string(key), property}
    end)
    |> Enum.into(%{})
  end

  defp json_type(:string), do: "string"
  defp json_type(:integer), do: "integer"
  defp json_type(:boolean), do: "boolean"
  defp json_type(:map), do: "object"
  defp json_type({:list, :string}), do: "array"
  defp json_type(_), do: "string"

  defp build_json_constraints(constraints) do
    constraints
    |> Enum.map(fn
      {:max_length, max} -> {"maxLength", max}
      {:min, min} -> {"minimum", min}
      {:max, max} -> {"maximum", max}
      {:enum, values} -> {"enum", values}
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.into(%{})
  end
end
