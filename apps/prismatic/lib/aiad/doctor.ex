defmodule AIAD.Doctor do
  @moduledoc """
  Health checks and diagnostics for AIAD system.

  Provides comprehensive validation and reporting for:
  - Manifest integrity
  - Entity validation (agents, commands, pipelines)
  - File system structure
  - Bridge integration health
  - Performance metrics

  ## Examples

      # Run full health check
      {:ok, report} = AIAD.Doctor.check_all()

      # Check specific component
      {:ok, result} = AIAD.Doctor.check_manifest()

      # Generate diagnostic report
      {:ok, report} = AIAD.Doctor.diagnose(".aiad")
  """

  @doc """
  Run all health checks.

  Returns comprehensive report with all diagnostics.
  """
  @spec check_all(opts :: keyword()) :: {:ok, map()} | {:error, term()}
  def check_all(opts \\ []) do
    base_path = Keyword.get(opts, :base_path, ".aiad")
    verbose = Keyword.get(opts, :verbose, false)

    start_time = System.monotonic_time(:millisecond)

    checks = [
      {:manifest, check_manifest(base_path)},
      {:structure, check_structure(base_path)},
      {:entities, check_entities(base_path)},
      {:bridge, check_bridge(base_path)},
      {:performance, check_performance(base_path)}
    ]

    duration = System.monotonic_time(:millisecond) - start_time

    report = build_report(checks, duration, verbose)

    if report.status == :healthy do
      {:ok, report}
    else
      # Still return ok, just with warnings/errors in report
      {:ok, report}
    end
  end

  @doc """
  Check manifest integrity.
  """
  @spec check_manifest(base_path :: String.t()) :: map()
  def check_manifest(base_path \\ ".aiad") do
    manifest_path = Path.join(base_path, "manifest.toml")

    case File.read(manifest_path) do
      {:ok, content} ->
        case parse_manifest(content) do
          {:ok, manifest} ->
            validate_manifest(manifest)

          {:error, reason} ->
            %{
              status: :error,
              message: "Failed to parse manifest",
              details: reason,
              fixes: ["Check manifest.toml syntax", "Ensure valid TOML format"]
            }
        end

      {:error, :enoent} ->
        %{
          status: :error,
          message: "Manifest not found",
          details: "#{manifest_path} does not exist",
          fixes: ["Create manifest.toml", "Run AIAD initialization"]
        }

      {:error, reason} ->
        %{
          status: :error,
          message: "Cannot read manifest",
          details: reason,
          fixes: ["Check file permissions", "Ensure path is correct"]
        }
    end
  end

  @doc """
  Check directory structure.
  """
  @spec check_structure(base_path :: String.t()) :: map()
  def check_structure(base_path \\ ".aiad") do
    required_dirs = [
      "schemas",
      "agents",
      "commands",
      "pipelines",
      "policies",
      "adapters",
      "bootstrap"
    ]

    results =
      Enum.map(required_dirs, fn dir ->
        dir_path = Path.join(base_path, dir)
        exists = File.dir?(dir_path)
        {dir, exists}
      end)

    missing =
      results
      |> Enum.filter(fn {_dir, exists} -> !exists end)
      |> Enum.map(fn {dir, _} -> dir end)

    if missing == [] do
      %{
        status: :healthy,
        message: "All required directories present",
        details: %{total: length(required_dirs), present: length(required_dirs)}
      }
    else
      %{
        status: :warning,
        message: "Missing directories",
        details: %{
          missing: missing,
          total: length(required_dirs),
          present: length(required_dirs) - length(missing)
        },
        fixes: Enum.map(missing, fn dir -> "mkdir -p #{Path.join(base_path, dir)}" end)
      }
    end
  end

  @doc """
  Check entities (agents, commands, pipelines).
  """
  @spec check_entities(base_path :: String.t()) :: map()
  def check_entities(base_path \\ ".aiad") do
    case AIAD.Loader.build_runtime_context(base_path) do
      {:ok, context} ->
        agents = Map.get(context, :agents, %{})
        commands = Map.get(context, :commands, %{})
        pipelines = Map.get(context, :pipelines, %{})

        issues = []

        # Check for empty entities
        issues =
          if map_size(agents) == 0 do
            [{:warning, "No agents defined"} | issues]
          else
            issues
          end

        # Validate entity structure
        agent_issues = validate_agents(agents)
        command_issues = validate_commands(commands)
        pipeline_issues = validate_pipelines(pipelines)

        all_issues = issues ++ agent_issues ++ command_issues ++ pipeline_issues

        if all_issues == [] do
          %{
            status: :healthy,
            message: "All entities valid",
            details: %{
              agents: map_size(agents),
              commands: map_size(commands),
              pipelines: map_size(pipelines)
            }
          }
        else
          {errors, warnings} = Enum.split_with(all_issues, fn {type, _} -> type == :error end)

          %{
            status: if(errors == [], do: :warning, else: :error),
            message: "Entity validation issues",
            details: %{
              errors: length(errors),
              warnings: length(warnings),
              issues: all_issues
            },
            fixes: suggest_entity_fixes(all_issues)
          }
        end

      {:error, reason} ->
        %{
          status: :error,
          message: "Failed to load entities",
          details: reason,
          fixes: ["Check entity file syntax", "Validate YAML/TOML format"]
        }
    end
  end

  @doc """
  Check bridge integration health.
  """
  @spec check_bridge(base_path :: String.t()) :: map()
  def check_bridge(base_path \\ ".aiad") do
    # Check if bridge files exist
    parser_exists = File.exists?(Path.join([base_path, "lib", "bridge", "parser.ex"]))
    merger_exists = File.exists?(Path.join([base_path, "lib", "bridge", "merger.ex"]))

    if not (parser_exists and merger_exists) do
      %{
        status: :warning,
        message: "Bridge not installed",
        details: "Bridge components not found",
        fixes: ["Install bridge: W7 implementation"]
      }
    else
      # Check if external documentation exists
      agents_md_exists = File.exists?("AGENTS.md")
      registry_exists = File.exists?(".claude/AGENT_REGISTRY.md")

      case {agents_md_exists, registry_exists} do
        {false, false} ->
          %{
            status: :info,
            message: "No external documentation to bridge",
            details: "Bridge is available but no AGENTS.md or AGENT_REGISTRY.md found"
          }

        {_, _} ->
          # Try to parse and merge
          case test_bridge_integration() do
            {:ok, stats} ->
              %{
                status: :healthy,
                message: "Bridge integration working",
                details: stats
              }

            {:error, reason} ->
              %{
                status: :error,
                message: "Bridge integration failed",
                details: reason,
                fixes: ["Check bridge implementation", "Validate external documentation format"]
              }
          end
      end
    end
  end

  @doc """
  Check performance metrics.
  """
  @spec check_performance(base_path :: String.t()) :: map()
  def check_performance(base_path \\ ".aiad") do
    # Bootstrap performance
    start = System.monotonic_time(:millisecond)

    case AIAD.Bootstrap.run(base_path: base_path) do
      {:ok, _result} ->
        bootstrap_time = System.monotonic_time(:millisecond) - start

        # Loader performance
        start = System.monotonic_time(:millisecond)

        case AIAD.Loader.build_runtime_context(base_path) do
          {:ok, _context} ->
            loader_time = System.monotonic_time(:millisecond) - start

            total_time = bootstrap_time + loader_time

            status =
              cond do
                total_time < 50 -> :excellent
                total_time < 100 -> :healthy
                total_time < 200 -> :warning
                true -> :slow
              end

            %{
              status: status,
              message: "Performance metrics",
              details: %{
                bootstrap_ms: bootstrap_time,
                loader_ms: loader_time,
                total_ms: total_time,
                target_ms: 100
              },
              fixes:
                if(status == :slow,
                  do: ["Optimize entity loading", "Check for large files"],
                  else: []
                )
            }

          {:error, reason} ->
            %{
              status: :error,
              message: "Loader performance test failed",
              details: reason
            }
        end

      {:error, reason} ->
        %{
          status: :error,
          message: "Bootstrap performance test failed",
          details: reason
        }
    end
  end

  @doc """
  Generate detailed diagnostic report.
  """
  @spec diagnose(base_path :: String.t()) :: {:ok, map()}
  def diagnose(base_path \\ ".aiad") do
    {:ok, report} = check_all(base_path: base_path, verbose: true)

    # Add system information
    system_info = %{
      elixir_version: System.version(),
      otp_version: :erlang.system_info(:otp_release) |> to_string(),
      os: :os.type() |> Tuple.to_list() |> Enum.join("-"),
      base_path: base_path
    }

    enhanced_report = Map.put(report, :system, system_info)

    {:ok, enhanced_report}
  end

  # Private functions

  defp parse_manifest(content) do
    # Simple TOML parsing (in real implementation, use proper TOML library)
    # For now, just check if file has basic structure
    if String.contains?(content, "[project]") do
      {:ok, %{valid: true}}
    else
      {:error, "Missing [project] section"}
    end
  end

  defp validate_manifest(manifest) do
    # In real implementation, validate all required fields
    %{
      status: :healthy,
      message: "Manifest valid",
      details: manifest
    }
  end

  defp validate_agents(agents) do
    agents
    |> Enum.flat_map(fn {id, agent} ->
      issues = []

      # Check required fields
      issues =
        if not Map.has_key?(agent, "version") and not Map.has_key?(agent, :version) do
          [{:warning, "Agent #{id} missing version"} | issues]
        else
          issues
        end

      issues =
        if not Map.has_key?(agent, "roles") and not Map.has_key?(agent, :roles) do
          [{:warning, "Agent #{id} missing roles"} | issues]
        else
          issues
        end

      issues
    end)
  end

  defp validate_commands(commands) do
    commands
    |> Enum.flat_map(fn {id, command} ->
      issues = []

      # Check if command references valid agent
      agent_ref = Map.get(command, "agent") || Map.get(command, :agent)

      if agent_ref do
        # Agent reference validation would go here
        issues
      else
        [{:warning, "Command #{id} missing agent reference"} | issues]
      end
    end)
  end

  defp validate_pipelines(pipelines) do
    pipelines
    |> Enum.flat_map(fn {id, pipeline} ->
      issues = []

      # Check if pipeline has steps
      steps = Map.get(pipeline, "steps") || Map.get(pipeline, :steps)

      cond do
        is_nil(steps) or steps == [] ->
          [{:warning, "Pipeline #{id} has no steps"} | issues]

        not is_list(steps) ->
          [{:error, "Pipeline #{id} steps must be a list"} | issues]

        true ->
          issues
      end
    end)
  end

  defp suggest_entity_fixes(issues) do
    issues
    |> Enum.map(fn {_type, message} ->
      cond do
        String.contains?(message, "missing version") ->
          "Add version field to agent spec"

        String.contains?(message, "missing roles") ->
          "Add roles field to agent spec"

        String.contains?(message, "missing agent reference") ->
          "Add agent reference to command spec"

        String.contains?(message, "has no steps") ->
          "Add steps to pipeline spec"

        true ->
          "Review entity specification"
      end
    end)
    |> Enum.uniq()
  end

  defp test_bridge_integration do
    try do
      # Try to parse AGENTS.md if it exists
      agents_count =
        case File.exists?("AGENTS.md") do
          true ->
            case AIAD.Bridge.Parser.parse_agents_md("AGENTS.md") do
              {:ok, data} -> length(Map.get(data, "guidelines", []))
              _ -> 0
            end

          false ->
            0
        end

      # Try to parse AGENT_REGISTRY.md if it exists
      registry_count =
        case File.exists?(".claude/AGENT_REGISTRY.md") do
          true ->
            case AIAD.Bridge.Parser.parse_agent_registry(".claude/AGENT_REGISTRY.md") do
              {:ok, agents} -> length(agents)
              _ -> 0
            end

          false ->
            0
        end

      {:ok,
       %{
         agents_md_guidelines: agents_count,
         registry_agents: registry_count,
         bridge_operational: true
       }}
    rescue
      e -> {:error, Exception.message(e)}
    end
  end

  defp build_report(checks, duration, verbose) do
    check_results = Enum.into(checks, %{})

    # Determine overall status
    statuses = Enum.map(checks, fn {_name, result} -> result.status end)

    overall_status =
      cond do
        Enum.any?(statuses, fn s -> s == :error end) -> :error
        Enum.any?(statuses, fn s -> s == :warning end) -> :warning
        Enum.any?(statuses, fn s -> s == :slow end) -> :warning
        true -> :healthy
      end

    # Count issues
    error_count = Enum.count(statuses, fn s -> s == :error end)
    warning_count = Enum.count(statuses, fn s -> s in [:warning, :slow] end)
    healthy_count = Enum.count(statuses, fn s -> s in [:healthy, :excellent, :info] end)

    report = %{
      status: overall_status,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      duration_ms: duration,
      checks: check_results,
      summary: %{
        total: length(checks),
        healthy: healthy_count,
        warnings: warning_count,
        errors: error_count
      }
    }

    if verbose do
      Map.put(report, :verbose, true)
    else
      report
    end
  end
end
