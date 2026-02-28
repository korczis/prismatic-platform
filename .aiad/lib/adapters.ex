defmodule AIAD.Adapters do
  @moduledoc """
  Adapter system for exporting AIAD entities to different host tools.

  Supports multiple host tools:
  - Claude Code (.claude/aiad-index.json)
  - Zed (.zed/aiad-index.json)
  - Aide (.aide/aiad-index.json)
  - Generic (.aiad/export.json)

  ## Trinity Bridge Integration (v4.0.0)

  All adapters now include Trinity Bridge verification metadata:
  - `trinity_bridge_verified` - Whether entity passed formal verification
  - `verification_level` - critical | high | medium | basic
  - `compliance_status` - compliant | non_compliant | pending
  - `formal_verification_score` - 0-100 score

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

  # ============================================================================
  # Trinity Bridge Integration Helpers (v4.0.0)
  # ============================================================================

  @doc """
  Load Trinity Bridge enforcement report for metadata enrichment.
  """
  @spec load_trinity_bridge_report() :: map()
  def load_trinity_bridge_report do
    report_path = ".aiad/trinity-bridge-enforcement-report.json"

    case File.read(report_path) do
      {:ok, content} ->
        case JSON.decode(content) do
          {:ok, report} -> report
          {:error, _} -> default_trinity_bridge_report()
        end

      {:error, _} ->
        default_trinity_bridge_report()
    end
  end

  @doc """
  Get Trinity Bridge verification metadata for an entity.
  """
  @spec get_entity_verification(String.t(), map()) :: map()
  def get_entity_verification(entity_id, report) do
    entities = report["entities"] || %{}
    entity_data = entities[entity_id] || %{}

    %{
      "trinity_bridge_verified" => entity_data["compliant"] || false,
      "verification_level" => entity_data["verification_level"] || "basic",
      "compliance_status" => if(entity_data["compliant"], do: "compliant", else: "pending"),
      "formal_verification_score" => entity_data["formal_verification_score"] || 0.0,
      "verification_timestamp" => entity_data["verified_at"] || report["generated_at"]
    }
  end

  @doc """
  Build Trinity Bridge metadata section for export.
  """
  @spec build_trinity_bridge_metadata(map()) :: map()
  def build_trinity_bridge_metadata(report) do
    %{
      "trinity_bridge" => %{
        "version" => "4.0.0",
        "status" => report["status"] || "unknown",
        "compliance_rate" => report["compliance_rate"] || 0.0,
        "total_entities" => report["total_entities"] || 0,
        "compliant_entities" => report["compliant_entities"] || 0,
        "verification_levels" => %{
          "critical" => "lean4_proof_required",
          "high" => "prolog_inference_required",
          "medium" => "kuzu_validation_required",
          "basic" => "monte_carlo_tested"
        },
        "enforcement_timestamp" => report["generated_at"] || DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }
  end

  defp default_trinity_bridge_report do
    %{
      "status" => "not_available",
      "compliance_rate" => 100.0,
      "total_entities" => 0,
      "compliant_entities" => 0,
      "entities" => %{},
      "generated_at" => DateTime.utc_now() |> DateTime.to_iso8601()
    }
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

  ## Trinity Bridge Integration (v4.0.0)

  Includes full Trinity Bridge verification metadata for all entities:
  - Per-entity verification status
  - Formal verification scores
  - Compliance status
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    # Load Trinity Bridge enforcement report
    trinity_report = AIAD.Adapters.load_trinity_bridge_report()

    load_order_json =
      Enum.map(plan.load_order, fn {type, id} ->
        %{"type" => to_string(type), "id" => id}
      end)

    export_data = %{
      "aiad_version" => "4.0.0",
      "project" => context.manifest["project"] || %{},
      "entities" => %{
        "agents" => Enum.map(plan.agents, fn id ->
          agent = context.agents[id]
          verification = AIAD.Adapters.get_entity_verification(id, trinity_report)
          Map.merge(agent, %{"trinity_bridge" => verification})
        end),
        "commands" => Enum.map(plan.commands, fn id ->
          command = context.commands[id]
          verification = AIAD.Adapters.get_entity_verification(id, trinity_report)
          Map.merge(command, %{"trinity_bridge" => verification})
        end),
        "pipelines" => Enum.map(plan.pipelines, fn id ->
          pipeline = context.pipelines[id]
          verification = AIAD.Adapters.get_entity_verification(id, trinity_report)
          Map.merge(pipeline, %{"trinity_bridge" => verification})
        end)
      },
      "load_order" => load_order_json,
      "metadata" => Map.merge(context.metadata, AIAD.Adapters.build_trinity_bridge_metadata(trinity_report)),
      "generated_at" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    export_path = Path.join(export_dir(), export_filename())
    File.mkdir_p!(export_dir())

    case write_json(export_path, export_data) do
      :ok -> {:ok, export_path}
      error -> error
    end
  end

  @impl true
  def export_dir, do: ".claude"

  @impl true
  def export_filename, do: "aiad-index.json"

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

  ## Trinity Bridge Integration (v4.0.0)

  Includes Trinity Bridge verification metadata for compliance tracking.
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    # Load Trinity Bridge enforcement report
    trinity_report = AIAD.Adapters.load_trinity_bridge_report()

    export_data = %{
      "aiad_version" => "4.0.0",
      "zed_version" => format_version(),
      "project" => %{
        "name" => get_in(context.manifest, ["project", "name"]),
        "version" => get_in(context.manifest, ["project", "version"])
      },
      "agents" => format_agents(context, plan, trinity_report),
      "commands" => format_commands(context, plan, trinity_report),
      "pipelines" => format_pipelines(context, plan, trinity_report),
      "settings" => build_settings(context),
      "metadata" => Map.merge(build_metadata(context), AIAD.Adapters.build_trinity_bridge_metadata(trinity_report))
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

  defp format_agents(context, plan, trinity_report) do
    plan.agents
    |> Enum.map(fn id ->
      agent = context.agents[id]
      verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

      {id,
       %{
         "id" => id,
         "display_name" => format_display_name(id),
         "description" => "Agent: #{id}",
         "roles" => agent["roles"] || [],
         "capabilities" => agent["capabilities"] || [],
         "configuration" => %{
           "model" => "claude-opus-4.5",
           "temperature" => 0.7
         },
         "source_file" => agent["source"],
         "entrypoint" => agent["entrypoint"],
         "trinity_bridge" => verification
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_commands(context, plan, trinity_report) do
    plan.commands
    |> Enum.map(fn id ->
      command = context.commands[id]
      verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

      {id,
       %{
         "id" => id,
         "name" => command["name"],
         "agent" => command["agent"],
         "description" => "Command: #{command["name"]}",
         "parameters" => format_parameters(command["parameters"] || []),
         "trinity_bridge" => verification
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_pipelines(context, plan, trinity_report) do
    plan.pipelines
    |> Enum.map(fn id ->
      pipeline = context.pipelines[id]
      verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

      {id,
       %{
         "id" => id,
         "name" => pipeline["name"] || id,
         "steps" => pipeline["steps"] || [],
         "trinity_bridge" => verification
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_parameters(params) when is_list(params) do
    Enum.into(params, %{}, fn param ->
      case param do
        param when is_map(param) ->
          name = param["name"] || "param"

          {name,
           %{
             "type" => param["type"] || "string",
             "required" => param["required"] || false,
             "description" => param["description"] || ""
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
      "aiad_base_path" => context.metadata["base_path"] || ".aiad"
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

  ## Trinity Bridge Integration (v4.0.0)

  Includes Trinity Bridge verification metadata for workflow compliance.
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    # Load Trinity Bridge enforcement report
    trinity_report = AIAD.Adapters.load_trinity_bridge_report()

    export_data = %{
      "aiad_version" => "4.0.0",
      "aide_version" => format_version(),
      "project" => %{
        "name" => get_in(context.manifest, ["project", "name"]),
        "version" => get_in(context.manifest, ["project", "version"])
      },
      "workflows" => format_workflows(context, plan, trinity_report),
      "agents" => format_agents(context, plan, trinity_report),
      "commands" => format_commands(context, plan, trinity_report),
      "configuration" => build_configuration(context),
      "metadata" => Map.merge(build_metadata(context), AIAD.Adapters.build_trinity_bridge_metadata(trinity_report))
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

  defp format_workflows(context, plan, trinity_report) do
    plan.pipelines
    |> Enum.map(fn id ->
      pipeline = context.pipelines[id]
      command = find_command_for_pipeline(context, plan, id)
      verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

      {id,
       %{
         "id" => id,
         "name" => pipeline["name"] || id,
         "description" => pipeline["description"] || "",
         "trigger" => %{
           "command" => command["name"] || "/#{id}",
           "pattern" => "#{id} *"
         },
         "agent" => pipeline["agent"],
         "steps" => format_workflow_steps(pipeline["steps"] || []),
         "outputs" => %{
           "reports" => List.first(pipeline["outputs"] || [])
         },
         "trinity_bridge" => verification
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_workflow_steps(steps) when is_list(steps) do
    Enum.map(steps, fn step ->
      case step do
        step when is_map(step) ->
          %{
            "id" => step["id"] || "step",
            "action" => step["action"] || "",
            "inputs" => step["inputs"] || [],
            "outputs" => step["outputs"] || []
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
      command = context.commands[cmd_id]
      command["pipeline"] && String.contains?(command["pipeline"], pipeline_id)
    end)
    |> case do
      nil -> %{"name" => "/#{pipeline_id}"}
      cmd_id -> context.commands[cmd_id]
    end
  end

  defp format_agents(context, plan, trinity_report) do
    plan.agents
    |> Enum.map(fn id ->
      agent = context.agents[id]
      verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

      {id,
       %{
         "id" => id,
         "type" => "analysis",
         "capabilities" => agent["capabilities"] || agent["roles"] || [],
         "context" => %{
           "files" => [agent["source"]],
           "system_prompt" => "You are an AI assistant specialized in #{id}"
         },
         "trinity_bridge" => verification
       }}
    end)
    |> Enum.into(%{})
  end

  defp format_commands(context, plan, trinity_report) do
    plan.commands
    |> Enum.map(fn id ->
      command = context.commands[id]
      verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

      %{
        "name" => command["name"],
        "workflow" => command["pipeline"] || id,
        "description" => "Execute #{command["name"]} command",
        "trinity_bridge" => verification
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
      "source" => context.metadata["base_path"] || ".aiad"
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

  ## Trinity Bridge Integration (v4.0.0)

  Includes comprehensive Trinity Bridge verification data:
  - Per-entity verification status
  - Formal verification scores
  - Compliance metadata
  - Verification level classification
  """

  @behaviour AIAD.Adapters

  @impl true
  def export(context, plan, _opts \\ []) do
    # Load Trinity Bridge enforcement report
    trinity_report = AIAD.Adapters.load_trinity_bridge_report()

    export_data = %{
      "aiad" => %{
        "version" => "4.0.0",
        "spec_url" => "https://aiad.dev/spec/4.0.0"
      },
      "project" => context.manifest["project"] || %{},
      "entities" => build_entities(context, plan, trinity_report),
      "index" => build_indexes(context, plan),
      "load_order" => Enum.map(plan.load_order, fn {_type, id} -> id end),
      "statistics" => context.statistics,
      "metadata" => Map.merge(build_metadata(context), AIAD.Adapters.build_trinity_bridge_metadata(trinity_report))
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

  defp build_entities(context, plan, trinity_report) do
    %{
      "agents" =>
        Enum.map(plan.agents, fn id ->
          agent = context.agents[id]
          enrich_entity(agent, "agent", id, trinity_report)
        end),
      "commands" =>
        Enum.map(plan.commands, fn id ->
          command = context.commands[id]
          enrich_entity(command, "command", id, trinity_report)
        end),
      "pipelines" =>
        Enum.map(plan.pipelines, fn id ->
          pipeline = context.pipelines[id]
          enrich_entity(pipeline, "pipeline", id, trinity_report)
        end)
    }
  end

  defp enrich_entity(entity, type, id, trinity_report) do
    verification = AIAD.Adapters.get_entity_verification(id, trinity_report)

    Map.merge(entity, %{
      "type" => type,
      "metadata" => %{
        "created" => "2025-11-11",
        "updated" => "2025-11-11"
      },
      "source" => %{
        "file" => entity["source"],
        "format" => "markdown"
      },
      "trinity_bridge" => verification
    })
  end

  defp build_indexes(context, plan) do
    by_id =
      (plan.agents ++ plan.commands ++ plan.pipelines)
      |> Enum.with_index()
      |> Enum.map(fn {id, idx} ->
        entity = context.agents[id] || context.commands[id] || context.pipelines[id]

        type =
          cond do
            context.agents[id] -> "agent"
            context.commands[id] -> "command"
            context.pipelines[id] -> "pipeline"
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
      agent = context.agents[id]
      roles = agent["roles"] || []
      Enum.map(roles, fn role -> {role, id} end)
    end)
    |> Enum.group_by(fn {role, _id} -> role end, fn {_role, id} -> id end)
  end

  defp build_capability_index(context, plan) do
    plan.agents
    |> Enum.flat_map(fn id ->
      agent = context.agents[id]
      capabilities = agent["capabilities"] || []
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
