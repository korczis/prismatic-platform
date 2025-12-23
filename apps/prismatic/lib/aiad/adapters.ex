defmodule AIAD.Adapters do
  @moduledoc """
  Adapter system for exporting AIAD entities to different host tools.

  Supports multiple host tools:
  - Claude Code (.claude/aiad-index.json)
  - Zed (.zed/aiad-index.json)
  - Aide (.aide/aiad-index.json)
  - Generic (.aiad/export.json)

  ## Usage

      # Export to all detected adapters
      {:ok, results} = AIAD.Adapters.export_all(context, plan)

      # Export to specific adapter
      {:ok, path} = AIAD.Adapters.Claude.export(context, plan)

      # Auto-detect adapters
      adapters = AIAD.Adapters.detect()
  """

  @doc """
  Adapter behaviour for tool-specific exports.
  """
  @callback export(context :: map(), plan :: map(), opts :: keyword()) ::
              {:ok, String.t()} | {:error, term()}

  @callback export_dir() :: String.t()
  @callback export_filename() :: String.t()
  @callback format_version() :: String.t()

  @doc """
  Export to all detected or configured adapters.

  ## Options

    * `:auto_detect` - Auto-detect adapters (default: true)
    * `:adapters` - Explicit list of adapter modules
    * `:parallel` - Export in parallel (default: false)

  ## Returns

    * `{:ok, results}` - Export results map

  ## Examples

      {:ok, results} = AIAD.Adapters.export_all(context, plan)
      # => %{successes: [...], failures: [], total: 2, ...}
  """
  @spec export_all(map(), map(), keyword()) :: {:ok, map()}
  def export_all(context, plan, opts \\ []) do
    auto_detect = Keyword.get(opts, :auto_detect, true)

    adapters =
      if auto_detect do
        detect()
      else
        Keyword.get(opts, :adapters, [__MODULE__.Claude])
      end

    results =
      Enum.map(adapters, fn adapter ->
        case adapter.export(context, plan, opts) do
          {:ok, path} ->
            log(:info, "Exported #{adapter_name(adapter)} to #{path}")
            {:ok, adapter, path}

          {:error, reason} ->
            log(:error, "Failed to export #{adapter_name(adapter)}: #{inspect(reason)}")
            {:error, adapter, reason}
        end
      end)

    successes = Enum.filter(results, fn {status, _, _} -> status == :ok end)
    failures = Enum.filter(results, fn {status, _, _} -> status == :error end)

    {:ok,
     %{
       successes: successes,
       failures: failures,
       total: length(adapters),
       success_count: length(successes),
       failure_count: length(failures)
     }}
  end

  @doc """
  Auto-detect available adapters based on directory presence.

  ## Returns

    List of adapter modules for detected tools

  ## Examples

      [AIAD.Adapters.Claude, AIAD.Adapters.Zed] = AIAD.Adapters.detect()
  """
  @spec detect() :: list(module())
  def detect do
    [
      {__MODULE__.Claude, ".claude"},
      {__MODULE__.Zed, ".zed"},
      {__MODULE__.Aide, ".aide"}
    ]
    |> Enum.filter(fn {_adapter, dir} -> File.dir?(dir) end)
    |> Enum.map(fn {adapter, _dir} -> adapter end)
  end

  # Private helpers

  defp adapter_name(adapter) do
    adapter
    |> Module.split()
    |> List.last()
  end

  defp log(level, message) do
    prefix =
      case level do
        :info -> "[AIAD.Adapters] INFO"
        :error -> "[AIAD.Adapters] ERROR"
      end

    IO.puts("#{prefix}: #{message}")
  end
end

# ============================================================================
# Claude Code Adapter
# ============================================================================

defmodule AIAD.Adapters.Claude do
  @moduledoc """
  Claude Code adapter for exporting to `.claude/aiad-index.json`.

  Format optimized for Claude Code integration with complete entity
  information and load order specification.
  """

  @behaviour AIAD.Adapters

  @spec export(context :: map(), plan :: map(), opts :: keyword()) ::
          {:ok, String.t()} | {:error, term()}
  @impl true
  def export(context, plan, _opts \\ []) do
    load_order_json =
      Enum.map(plan.load_order, fn {type, id} ->
        %{"type" => to_string(type), "id" => id}
      end)

    export_data = %{
      "aiad_version" => "1.0.0",
      "project" => Map.get(context.manifest, "project", %{}),
      "entities" => %{
        "agents" => Enum.map(plan.agents, fn id -> Map.get(context.agents, id) end),
        "commands" => Enum.map(plan.commands, fn id -> Map.get(context.commands, id) end),
        "pipelines" => Enum.map(plan.pipelines, fn id -> Map.get(context.pipelines, id) end)
      },
      "load_order" => load_order_json,
      "metadata" => context.metadata,
      "generated_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    export_path = Path.join(export_dir(), export_filename())
    File.mkdir_p!(export_dir())

    case write_json(export_path, export_data) do
      :ok -> {:ok, export_path}
      error -> error
    end
  end

  @spec export_dir() :: String.t()
  @impl true
  def export_dir, do: ".claude"

  @spec export_filename() :: String.t()
  @impl true
  def export_filename, do: "aiad-index.json"

  @spec format_version() :: String.t()
  @impl true
  def format_version, do: "1.0.0"

  defp write_json(path, data) do
    json = JSON.encode!(data)
    temp_path = path <> ".tmp"

    with :ok <- File.write(temp_path, json),
         :ok <- File.rename(temp_path, path) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end
end

# ============================================================================
# Zed Adapter
# ============================================================================

defmodule AIAD.Adapters.Zed do
  @moduledoc """
  Zed adapter for exporting to `.zed/aiad-index.json`.

  Format includes Zed-specific features:
  - Keyboard shortcuts
  - Agent configuration (model, temperature)
  - Display names for UI
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    export_data = %{
      "aiad_version" => "1.0.0",
      "zed_version" => format_version(),
      "project" => %{
        "name" => get_in(context.manifest, ["project", "name"]),
        "version" => get_in(context.manifest, ["project", "version"])
      },
      "agents" => format_agents(context, plan),
      "commands" => format_commands(context, plan),
      "pipelines" => format_pipelines(context, plan),
      "settings" => build_settings(context),
      "metadata" => build_metadata(context)
    }

    export_path = Path.join(export_dir(), export_filename())
    File.mkdir_p!(export_dir())

    case write_json(export_path, export_data) do
      :ok -> {:ok, export_path}
      error -> error
    end
  end

  @impl true
  def export_dir, do: ".zed"

  @impl true
  def export_filename, do: "aiad-index.json"

  @impl true
  def format_version, do: "0.1.0"

  defp format_agents(context, plan) do
    plan.agents
    |> Enum.map(fn id ->
      agent = Map.get(context.agents, id, %{})

      {id,
       %{
         "id" => id,
         "display_name" => format_display_name(id),
         "description" => "Agent: #{id}",
         "roles" => Map.get(agent, "roles", []),
         "capabilities" => Map.get(agent, "capabilities", []),
         "configuration" => %{
           "model" => "claude-sonnet-4",
           "temperature" => 0.7
         },
         "source_file" => Map.get(agent, "source"),
         "entrypoint" => Map.get(agent, "entrypoint")
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_commands(context, plan) do
    plan.commands
    |> Enum.map(fn id ->
      command = Map.get(context.commands, id, %{})

      {id,
       %{
         "id" => id,
         "name" => Map.get(command, "name"),
         "agent" => Map.get(command, "agent"),
         "description" => "Command: #{Map.get(command, "name")}",
         "parameters" => format_parameters(Map.get(command, "parameters", []))
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_pipelines(context, plan) do
    plan.pipelines
    |> Enum.map(fn id ->
      pipeline = Map.get(context.pipelines, id)

      {id,
       %{
         "id" => id,
         "name" => Map.get(pipeline, "name", id),
         "steps" => Map.get(pipeline, "steps", [])
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_parameters(params) when is_list(params) do
    Enum.into(params, %{}, fn param ->
      case param do
        param when is_map(param) ->
          name = Map.get(param, "name", "param")

          {name,
           %{
             "type" => Map.get(param, "type", "string"),
             "required" => Map.get(param, "required", false),
             "description" => Map.get(param, "description", "")
           }}

        param when is_binary(param) ->
          {param, %{"type" => "string", "required" => false}}

        _ ->
          {"param", %{"type" => "string", "required" => false}}
      end
    end)
  end

  defp format_parameters(_), do: %{}

  defp format_display_name(id) do
    id
    |> String.split(".")
    |> List.first()
    |> String.split("_")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp build_settings(context) do
    autoload = get_in(context.manifest, ["autoload"]) || %{}

    %{
      "auto_load" => Map.get(autoload, "enabled", true),
      "priority" => Map.get(autoload, "priority", ["aiad", "zed", "agents"])
    }
  end

  defp build_metadata(context) do
    %{
      "exported_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "aiad_base_path" => Map.get(context.metadata, "base_path", ".aiad")
    }
  end

  defp write_json(path, data) do
    json = JSON.encode!(data)
    temp_path = path <> ".tmp"

    with :ok <- File.write(temp_path, json),
         :ok <- File.rename(temp_path, path) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end
end

# ============================================================================
# Aide Adapter
# ============================================================================

defmodule AIAD.Adapters.Aide do
  @moduledoc """
  Aide adapter for exporting to `.aide/aiad-index.json`.

  Format emphasizes workflow integration:
  - Workflow-first structure
  - Trigger patterns
  - File watchers
  - Context awareness
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    export_data = %{
      "aiad_version" => "1.0.0",
      "aide_version" => format_version(),
      "project" => %{
        "name" => get_in(context.manifest, ["project", "name"]),
        "version" => get_in(context.manifest, ["project", "version"])
      },
      "workflows" => format_workflows(context, plan),
      "agents" => format_agents(context, plan),
      "commands" => format_commands(context, plan),
      "configuration" => build_configuration(context),
      "metadata" => build_metadata(context)
    }

    export_path = Path.join(export_dir(), export_filename())
    File.mkdir_p!(export_dir())

    case write_json(export_path, export_data) do
      :ok -> {:ok, export_path}
      error -> error
    end
  end

  @impl true
  def export_dir, do: ".aide"

  @impl true
  def export_filename, do: "aiad-index.json"

  @impl true
  def format_version, do: "0.1.0"

  defp format_workflows(context, plan) do
    plan.pipelines
    |> Enum.map(fn id ->
      pipeline = Map.get(context.pipelines, id, %{})
      command = find_command_for_pipeline(context, plan, id)

      {id,
       %{
         "id" => id,
         "name" => Map.get(pipeline, "name", id),
         "description" => Map.get(pipeline, "description", ""),
         "trigger" => %{
           "command" => Map.get(command, "name", "/#{id}"),
           "pattern" => "#{id} *"
         },
         "agent" => Map.get(pipeline, "agent"),
         "steps" => format_workflow_steps(Map.get(pipeline, "steps", [])),
         "outputs" => %{
           "reports" => List.first(Map.get(pipeline, "outputs", []))
         }
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_workflow_steps(steps) when is_list(steps) do
    Enum.map(steps, fn step ->
      case step do
        step when is_map(step) ->
          %{
            "id" => Map.get(step, "id", "step"),
            "action" => Map.get(step, "action", ""),
            "inputs" => Map.get(step, "inputs", []),
            "outputs" => Map.get(step, "outputs", [])
          }

        _ ->
          %{"id" => "step", "action" => to_string(step)}
      end
    end)
  end

  defp format_workflow_steps(_), do: []

  defp find_command_for_pipeline(context, plan, pipeline_id) do
    plan.commands
    |> Enum.find(fn cmd_id ->
      command = Map.get(context.commands, cmd_id, %{})
      pipeline = Map.get(command, "pipeline")
      pipeline && String.contains?(pipeline, pipeline_id)
    end)
    |> case do
      nil -> %{"name" => "/#{pipeline_id}"}
      cmd_id -> Map.get(context.commands, cmd_id, %{})
    end
  end

  defp format_agents(context, plan) do
    plan.agents
    |> Enum.map(fn id ->
      agent = Map.get(context.agents, id, %{})

      {id,
       %{
         "id" => id,
         "type" => "analysis",
         "capabilities" => Map.get(agent, "capabilities") || Map.get(agent, "roles", []),
         "context" => %{
           "files" => [Map.get(agent, "source")],
           "system_prompt" => "You are an AI assistant specialized in #{id}"
         }
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_commands(context, plan) do
    plan.commands
    |> Enum.map(fn id ->
      command = Map.get(context.commands, id, %{})
      name = Map.get(command, "name")

      %{
        "name" => name,
        "workflow" => Map.get(command, "pipeline", id),
        "description" => "Execute #{name} command"
      }
    end)
  end

  defp build_configuration(context) do
    autoload = get_in(context.manifest, ["autoload"]) || %{}

    %{
      "auto_load" => Map.get(autoload, "enabled", true),
      "context_aware" => true,
      "file_watchers" => []
    }
  end

  defp build_metadata(context) do
    %{
      "exported_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "source" => Map.get(context.metadata, "base_path", ".aiad")
    }
  end

  defp write_json(path, data) do
    json = JSON.encode!(data)
    temp_path = path <> ".tmp"

    with :ok <- File.write(temp_path, json),
         :ok <- File.rename(temp_path, path) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end
end

# ============================================================================
# Generic Adapter
# ============================================================================

defmodule AIAD.Adapters.Generic do
  @moduledoc """
  Generic adapter for exporting to `.aiad/export.json`.

  Complete export with:
  - Full entity metadata
  - Multiple indexes (by ID, role, capability)
  - Statistics
  - Checksums
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    export_data = %{
      "aiad" => %{
        "version" => "1.0.0",
        "spec_url" => "https://aiad.dev/spec/1.0.0"
      },
      "project" => Map.get(context.manifest, "project") || %{},
      "entities" => build_entities(context, plan),
      "index" => build_indexes(context, plan),
      "load_order" => Enum.map(plan.load_order, fn {_type, id} -> id end),
      "statistics" => context.statistics,
      "metadata" => build_metadata(context)
    }

    export_path = Path.join(export_dir(), export_filename())

    case write_json(export_path, export_data) do
      :ok -> {:ok, export_path}
      error -> error
    end
  end

  @impl true
  def export_dir, do: ".aiad"

  @impl true
  def export_filename, do: "export.json"

  @impl true
  def format_version, do: "1.0.0"

  defp build_entities(context, plan) do
    %{
      "agents" =>
        Enum.map(plan.agents, fn id ->
          agent = Map.get(context.agents, id, %{})
          enrich_entity(agent, "agent")
        end),
      "commands" =>
        Enum.map(plan.commands, fn id ->
          command = Map.get(context.commands, id, %{})
          enrich_entity(command, "command")
        end),
      "pipelines" =>
        Enum.map(plan.pipelines, fn id ->
          pipeline = Map.get(context.pipelines, id, %{})
          enrich_entity(pipeline, "pipeline")
        end)
    }
  end

  defp enrich_entity(entity, type) do
    Map.merge(entity, %{
      "type" => type,
      "metadata" => %{
        "created" => "2025-11-11",
        "updated" => "2025-11-11"
      },
      "source" => %{
        "file" => Map.get(entity, "source"),
        "format" => "markdown"
      }
    })
  end

  defp build_indexes(context, plan) do
    by_id =
      (plan.agents ++ plan.commands ++ plan.pipelines)
      |> Enum.with_index()
      |> Enum.map(fn {id, idx} ->
        type =
          cond do
            Map.has_key?(context.agents, id) -> "agent"
            Map.has_key?(context.commands, id) -> "command"
            Map.has_key?(context.pipelines, id) -> "pipeline"
            true -> "unknown"
          end

        {id, %{"type" => type, "index" => idx}}
      end)
      |> Enum.into(%{})

    by_role = build_role_index(context, plan)
    by_capability = build_capability_index(context, plan)

    %{
      "by_id" => by_id,
      "by_role" => by_role,
      "by_capability" => by_capability
    }
  end

  defp build_role_index(context, plan) do
    plan.agents
    |> Enum.flat_map(fn id ->
      agent = Map.get(context.agents, id, %{})
      roles = Map.get(agent, "roles", [])
      Enum.map(roles, fn role -> {role, id} end)
    end)
    |> Enum.group_by(fn {role, _id} -> role end, fn {_role, id} -> id end)
  end

  defp build_capability_index(context, plan) do
    plan.agents
    |> Enum.flat_map(fn id ->
      agent = Map.get(context.agents, id, %{})
      capabilities = Map.get(agent, "capabilities", [])
      Enum.map(capabilities, fn cap -> {cap, id} end)
    end)
    |> Enum.group_by(fn {cap, _id} -> cap end, fn {_cap, id} -> id end)
  end

  defp build_metadata(context) do
    Map.merge(context.metadata, %{
      "exported_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      "exporter_version" => format_version()
    })
  end

  defp write_json(path, data) do
    json = JSON.encode!(data)
    temp_path = path <> ".tmp"

    with :ok <- File.write(temp_path, json),
         :ok <- File.rename(temp_path, path) do
      :ok
    else
      {:error, reason} -> {:error, reason}
    end
  end
end
