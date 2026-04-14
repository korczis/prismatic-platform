defmodule Prismatic.MCP.Tools.OsintBridge do
  @moduledoc """
  MCP bridge that exposes all self-registered OSINT tools as MCP tools.

  Each tool in `PrismaticOsintCore.ToolRegistry` is automatically exposed via MCP
  with a normalized `osint.<slug>` name. Tools become callable through:

  - MCP protocol: `POST /mcp/exec` with `{"name": "osint.czech-ares", ...}`
  - Swagger UI: Tools appear under the `/api/mcp/exec` endpoint schema
  - Direct executor: `Prismatic.MCP.Executor.execute("osint.czech-ares", args, ctx)`

  ## Design

  Uses runtime module resolution (`Module.concat/1`) to avoid compile-time
  dependency on `prismatic_osint_core`, since `prismatic_mcp` compiles first
  in the umbrella. If OSINT registry is not available at runtime, returns
  an empty tool list (graceful degradation).

  ## Integration

  This module is registered in `Prismatic.MCP.Executor.collect_legacy_tools/0`
  as a provider. The Executor discovers all OSINT tools at registry-build time
  (first MCP call) and merges them with Foundation tools.
  """

  require Logger

  @osint_registry PrismaticOsintCore.ToolRegistry
  @osint_facade PrismaticOSINT

  @doc """
  Returns MCP tool definitions for every registered OSINT tool.

  Each OSINT tool becomes an MCP tool with:
  - Name: `osint.<slug>` (e.g. `osint.czech-ares`)
  - Description: tool's human description
  - Input schema: derived from `input_fields` metadata

  Returns `[]` if the OSINT registry is not loaded or unreachable.
  """
  @spec tool_definitions() :: [map()]
  def tool_definitions do
    with true <- Code.ensure_loaded?(@osint_registry),
         true <- function_exported?(@osint_registry, :list_tools, 0),
         {:ok, tools} <- safe_list_tools() do
      Enum.map(tools, &to_mcp_definition/1)
    else
      _ -> []
    end
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.debug("[OsintBridge] Registry unavailable: #{Exception.message(e)}")
      []
  end

  @doc """
  Execute an OSINT MCP tool by name.

  Expects tool name in the `osint.<slug>` format. Dispatches to
  `PrismaticOSINT.execute_tool/3` which returns a run_id for async
  execution tracking.

  Returns `{:ok, %{run_id: ...}}` or `{:error, reason}`.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_tool("osint." <> slug, arguments) when is_map(arguments) do
    query = extract_query(arguments)
    params = Map.drop(arguments, ["query", :query])

    with true <- Code.ensure_loaded?(@osint_facade),
         true <- function_exported?(@osint_facade, :execute_tool, 3),
         {:ok, run_id} <- apply(@osint_facade, :execute_tool, [slug, query, params]) do
      {:ok, %{"run_id" => run_id, "tool" => slug, "status" => "started"}}
    else
      false -> {:error, "OSINT facade not available at runtime"}
      {:error, reason} -> {:error, reason}
      other -> {:error, "Unexpected response: #{inspect(other)}"}
    end
  end

  def execute_tool(name, _args) do
    {:error, "Invalid OSINT tool name: #{name}. Expected format: osint.<slug>"}
  end

  @spec extract_query(map()) :: String.t()
  defp extract_query(%{"query" => q}) when is_binary(q), do: q
  defp extract_query(%{query: q}) when is_binary(q), do: q

  defp extract_query(args) when map_size(args) > 0 do
    # Fall back to first string value
    args
    |> Map.values()
    |> Enum.find("", &is_binary/1)
  end

  defp extract_query(_), do: ""

  # --- Private helpers ---

  @spec safe_list_tools() :: {:ok, [map()]} | {:error, term()}
  defp safe_list_tools do
    case apply(@osint_registry, :list_tools, []) do
      {:ok, tools} when is_list(tools) -> {:ok, tools}
      tools when is_list(tools) -> {:ok, tools}
      other -> {:error, {:unexpected_registry_response, other}}
    end
  rescue
    e in [ArgumentError, RuntimeError, UndefinedFunctionError] ->
      {:error, Exception.message(e)}
  catch
    :exit, reason ->
      # Registry GenServer not running (e.g. during tests, compile time, or boot)
      {:error, {:registry_not_running, reason}}
  end

  @spec to_mcp_definition(map() | tuple()) :: map()
  defp to_mcp_definition({_module, config}), do: to_mcp_definition(config)

  defp to_mcp_definition(%{slug: slug} = config) do
    %{
      "name" => "osint.#{slug}",
      "description" => tool_description(config),
      "inputSchema" => build_input_schema(config)
    }
  end

  defp to_mcp_definition(%{"slug" => slug} = config) do
    %{
      "name" => "osint.#{slug}",
      "description" => tool_description(config),
      "inputSchema" => build_input_schema(config)
    }
  end

  defp to_mcp_definition(_), do: nil

  @spec tool_description(map()) :: String.t()
  defp tool_description(config) do
    name = config[:name] || config["name"] || "OSINT Tool"
    desc = config[:description] || config["description"] || ""
    category = config[:category] || config["category"] || :osint
    "[#{category}] #{name} — #{desc}"
  end

  @spec build_input_schema(map()) :: map()
  defp build_input_schema(config) do
    fields = config[:input_fields] || config["input_fields"] || []

    {properties, required} =
      Enum.reduce(fields, {%{}, []}, fn field, {props, req} ->
        name = to_string(field[:name] || field["name"] || "query")
        type = field_to_json_type(field[:type] || field["type"] || :text)
        description = field[:label] || field["label"] || name

        placeholder = field[:placeholder] || field["placeholder"]

        field_schema =
          %{"type" => type, "description" => description}
          |> maybe_put("examples", placeholder && [placeholder])

        new_props = Map.put(props, name, field_schema)
        new_req = if field[:required] || field["required"], do: [name | req], else: req

        {new_props, new_req}
      end)

    %{
      "type" => "object",
      "properties" => properties,
      "required" => Enum.reverse(required)
    }
  end

  @spec field_to_json_type(atom() | String.t()) :: String.t()
  defp field_to_json_type(:number), do: "number"
  defp field_to_json_type("number"), do: "number"
  defp field_to_json_type(:boolean), do: "boolean"
  defp field_to_json_type("boolean"), do: "boolean"
  defp field_to_json_type(_), do: "string"

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)
end
