defmodule Mix.Tasks.Uwds do
  @moduledoc """
  UWDS management tasks.

  ## Commands

      mix uwds                    # Show UWDS status
      mix uwds.list               # List all workflows
      mix uwds.validate           # Validate all workflows
      mix uwds.execute WORKFLOW   # Execute a workflow
      mix uwds.session            # Show session state

  """

  use Mix.Task

  @shortdoc "Show UWDS system status"

  @impl Mix.Task
  def run(_args) do
    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║         UWDS - Universal Workflow Definition System          ║
    ╠══════════════════════════════════════════════════════════════╣
    ║  Version: 1.0.0                                              ║
    ║  Status: Production Ready                                    ║
    ╚══════════════════════════════════════════════════════════════╝

    Available commands:

      mix uwds.list               List all UWDS workflows
      mix uwds.validate           Validate workflow definitions
      mix uwds.validate WORKFLOW  Validate specific workflow
      mix uwds.execute WORKFLOW   Execute a workflow (dry-run)
      mix uwds.session            Show current session state
      mix uwds.chunks             List knowledge chunks
      mix uwds.providers          List provider adapters

    Documentation:

      .aiad/universal/README.md   UWDS documentation
      .aiad/universal/schemas/    JSON schemas
      .aiad/knowledge-chunks/     Knowledge chunks

    """)
  end
end

defmodule Mix.Tasks.Uwds.List do
  @moduledoc "List all UWDS workflows"
  use Mix.Task

  @shortdoc "List all UWDS workflows"

  @impl Mix.Task
  def run(_args) do
    workflows_path = ".aiad/universal/workflows"

    Mix.shell().info("\n=== UWDS Workflows ===\n")

    case File.ls(workflows_path) do
      {:ok, files} ->
        workflows =
          files
          |> Enum.filter(&String.ends_with?(&1, ".uwds.yaml"))
          |> Enum.sort()

        if workflows == [] do
          Mix.shell().info("No workflows found in #{workflows_path}")
        else
          Enum.each(workflows, fn file ->
            workflow_id = String.replace(file, ".uwds.yaml", "")
            path = Path.join(workflows_path, file)

            info = get_workflow_info(path)

            Mix.shell().info("""
              #{workflow_id}
                Classification: #{Map.get(info, :classification) || "unknown"}
                Trigger: #{Map.get(info, :trigger) || "unknown"}
                Phases: #{Map.get(info, :phase_count) || "?"}
            """)
          end)

          Mix.shell().info("\nTotal: #{length(workflows)} workflows")
        end

      {:error, reason} ->
        Mix.shell().error("Error listing workflows: #{inspect(reason)}")
    end
  end

  defp get_workflow_info(path) do
    case YamlElixir.read_from_file(path) do
      {:ok, data} ->
        workflow = data["workflow"] || %{}
        phases = data["phases"] || []

        %{
          classification: workflow["classification"],
          trigger: get_in(workflow, ["trigger", "type"]),
          phase_count: length(phases)
        }

      {:error, _} ->
        %{}
    end
  end
end

defmodule Mix.Tasks.Uwds.Validate do
  @moduledoc "Validate UWDS workflow definitions"
  use Mix.Task

  @shortdoc "Validate UWDS workflows"

  @impl Mix.Task
  def run(args) do
    workflows_path = ".aiad/universal/workflows"
    schemas_path = ".aiad/universal/schemas"

    Mix.shell().info("\n=== UWDS Validation ===\n")

    # Load schema
    schema_file = Path.join(schemas_path, "uwds-schema.json")

    unless File.exists?(schema_file) do
      Mix.shell().error("Schema not found: #{schema_file}")
      exit({:shutdown, 1})
    end

    case args do
      [workflow_id] ->
        validate_single_workflow(workflow_id, workflows_path)

      [] ->
        validate_all_workflows(workflows_path)
    end
  end

  defp validate_single_workflow(workflow_id, workflows_path) do
    path = Path.join(workflows_path, "#{workflow_id}.uwds.yaml")

    if File.exists?(path) do
      validate_workflow_file(path)
    else
      Mix.shell().error("Workflow not found: #{workflow_id}")
      exit({:shutdown, 1})
    end
  end

  defp validate_all_workflows(workflows_path) do
    case File.ls(workflows_path) do
      {:ok, files} ->
        workflows =
          files
          |> Enum.filter(&String.ends_with?(&1, ".uwds.yaml"))
          |> Enum.sort()

        results =
          Enum.map(workflows, fn file ->
            path = Path.join(workflows_path, file)
            {file, validate_workflow_file(path)}
          end)

        valid_count = Enum.count(results, fn {_, result} -> result == :ok end)
        invalid_count = length(results) - valid_count

        Mix.shell().info("""

        === Summary ===
        Valid: #{valid_count}
        Invalid: #{invalid_count}
        Total: #{length(results)}
        """)

        if invalid_count > 0 do
          exit({:shutdown, 1})
        end

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp validate_workflow_file(path) do
    workflow_id = path |> Path.basename() |> String.replace(".uwds.yaml", "")

    case YamlElixir.read_from_file(path) do
      {:ok, data} ->
        errors = validate_structure(data)

        if errors == [] do
          Mix.shell().info("✅ #{workflow_id}")
          :ok
        else
          Mix.shell().error("❌ #{workflow_id}")

          Enum.each(errors, fn error ->
            Mix.shell().error("   - #{error}")
          end)

          :error
        end

      {:error, reason} ->
        Mix.shell().error("❌ #{workflow_id} (YAML parse error)")
        Mix.shell().error("   - #{inspect(reason)}")
        :error
    end
  end

  defp validate_structure(data) do
    errors = []

    errors =
      unless Map.has_key?(data, "uwds_version"),
        do: ["Missing required field: uwds_version" | errors],
        else: errors

    errors =
      unless Map.has_key?(data, "workflow"),
        do: ["Missing required field: workflow" | errors],
        else: errors

    errors =
      unless Map.has_key?(data, "phases"),
        do: ["Missing required field: phases" | errors],
        else: errors

    workflow = data["workflow"] || %{}

    errors =
      unless Map.has_key?(workflow, "id"),
        do: ["Missing required field: workflow.id" | errors],
        else: errors

    errors =
      unless Map.has_key?(workflow, "name"),
        do: ["Missing required field: workflow.name" | errors],
        else: errors

    errors =
      unless Map.has_key?(workflow, "trigger"),
        do: ["Missing required field: workflow.trigger" | errors],
        else: errors

    Enum.reverse(errors)
  end
end

defmodule Mix.Tasks.Uwds.Session do
  @moduledoc "Show UWDS session state"
  use Mix.Task

  @shortdoc "Show UWDS session state"

  @impl Mix.Task
  def run(_args) do
    session_file = ".aiad/sync/current-session.yaml"

    Mix.shell().info("\n=== UWDS Session State ===\n")

    case YamlElixir.read_from_file(session_file) do
      {:ok, data} ->
        Mix.shell().info("""
        Session ID: #{data["session_id"]}
        Provider: #{data["provider"]}
        Started: #{data["started_at"]}
        Last Updated: #{data["last_updated"]}

        Mission:
          Description: #{get_in(data, ["mission", "description"]) || "N/A"}
          Status: #{get_in(data, ["mission", "status"]) || "N/A"}
          Progress: #{get_in(data, ["mission", "progress_percent"]) || 0}%

        Quality State:
          QDP Start: #{get_in(data, ["quality_state", "qdp_start"]) || 0}
          QDP Current: #{get_in(data, ["quality_state", "qdp_current"]) || 0}
          QDP Eliminated: #{get_in(data, ["quality_state", "qdp_eliminated"]) || 0}
          Quality Score: #{get_in(data, ["quality_state", "quality_score"]) || 0}/100

        Actions: #{length(data["actions"] || [])}
        Deliverables: #{length(data["deliverables"] || [])}
        Next Steps: #{length(data["next_steps"] || [])}
        """)

      {:error, :enoent} ->
        Mix.shell().info("No active session found.")
        Mix.shell().info("Session file: #{session_file}")

      {:error, reason} ->
        Mix.shell().error("Error reading session: #{inspect(reason)}")
    end
  end
end

defmodule Mix.Tasks.Uwds.Chunks do
  @moduledoc "List knowledge chunks"
  use Mix.Task

  @shortdoc "List UWDS knowledge chunks"

  @impl Mix.Task
  def run(_args) do
    chunks_path = ".aiad/knowledge-chunks"

    Mix.shell().info("\n=== UWDS Knowledge Chunks ===\n")

    case File.ls(chunks_path) do
      {:ok, files} ->
        chunks =
          files
          |> Enum.filter(&String.ends_with?(&1, ".chunk.yaml"))
          |> Enum.sort()

        if chunks == [] do
          Mix.shell().info("No knowledge chunks found")
        else
          Enum.each(chunks, fn file ->
            path = Path.join(chunks_path, file)
            chunk_id = String.replace(file, ".chunk.yaml", "")

            case YamlElixir.read_from_file(path) do
              {:ok, data} ->
                Mix.shell().info("""
                  #{chunk_id}
                    Category: #{data["category"] || "unknown"}
                    Priority: #{data["priority"] || "unknown"}
                    Max Tokens: #{data["max_tokens"] || "unknown"}
                """)

              {:error, _} ->
                Mix.shell().info("  #{chunk_id} (parse error)")
            end
          end)

          Mix.shell().info("\nTotal: #{length(chunks)} chunks")
        end

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end
end

defmodule Mix.Tasks.Uwds.Providers do
  @moduledoc "List provider adapters"
  use Mix.Task

  @shortdoc "List UWDS provider adapters"

  @impl Mix.Task
  def run(_args) do
    providers_path = ".aiad/providers"

    Mix.shell().info("\n=== UWDS Provider Adapters ===\n")

    case File.ls(providers_path) do
      {:ok, dirs} ->
        providers =
          dirs
          |> Enum.filter(&File.dir?(Path.join(providers_path, &1)))
          |> Enum.sort()

        if providers == [] do
          Mix.shell().info("No provider adapters found")
        else
          Enum.each(providers, fn provider ->
            adapter_path = Path.join([providers_path, provider, "adapter.yaml"])

            if File.exists?(adapter_path) do
              case YamlElixir.read_from_file(adapter_path) do
                {:ok, data} ->
                  provider_info = data["provider"] || %{}
                  capabilities = data["capabilities"] || %{}

                  Mix.shell().info("""
                    #{provider}
                      Name: #{provider_info["name"] || "unknown"}
                      Vendor: #{provider_info["vendor"] || "unknown"}
                      Type: #{provider_info["type"] || "unknown"}
                      Tools: #{length(capabilities["tools"] || [])}
                      Parallel: #{get_in(capabilities, ["features", "parallel_tool_calls"]) || false}
                  """)

                {:error, _} ->
                  Mix.shell().info("  #{provider} (parse error)")
              end
            else
              Mix.shell().info("  #{provider} (no adapter.yaml)")
            end
          end)

          Mix.shell().info("\nTotal: #{length(providers)} providers")
        end

      {:error, reason} ->
        Mix.shell().error("Error: #{inspect(reason)}")
    end
  end
end
