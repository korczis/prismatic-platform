defmodule Mix.Tasks.Agents.Version do
  @moduledoc """
  Mix task for agent specification versioning and immutability.

  Provides semantic versioning, immutable snapshots, version history,
  diff comparison, and rollback capabilities for agent specifications.

  ## Usage

      # Bump agent version
      mix agents.version bump archer-supreme --minor
      mix agents.version bump archer-supreme --major --reason "Breaking API change"

      # Create immutable snapshots
      mix agents.version snapshot                    # Snapshot all agents
      mix agents.version snapshot archer-supreme     # Snapshot specific agent

      # View version history
      mix agents.version history archer-supreme

      # Compare versions
      mix agents.version diff archer-supreme 1.0.0 2.0.0

      # Rollback to previous version
      mix agents.version rollback archer-supreme 1.0.0

      # Check for changes since last snapshot
      mix agents.version check archer-supreme

      # Show lineage statistics
      mix agents.version stats

  ## Commands

  ### bump

  Increments the version number using semantic versioning.

      mix agents.version bump <agent_id> --major|--minor|--patch [OPTIONS]

  Options:
    --major           Major version bump (breaking changes)
    --minor           Minor version bump (new features)
    --patch           Patch version bump (bug fixes) [default]
    --reason TEXT     Reason for version change
    --breaking TEXT   Breaking change description (can be repeated)

  ### snapshot

  Creates an immutable snapshot of agent specification(s).

      mix agents.version snapshot [agent_id]

  If no agent_id is provided, snapshots all agents.

  ### history

  Shows version history for an agent.

      mix agents.version history <agent_id>

  Options:
    --json            Output as JSON
    --ancestors       Show ancestor chain for current version
    --descendants V   Show descendants of version V

  ### diff

  Compares two versions of an agent specification.

      mix agents.version diff <agent_id> <version1> <version2>

  Options:
    --full            Show full content diff

  ### rollback

  Rolls back an agent specification to a previous version.

      mix agents.version rollback <agent_id> <version> [OPTIONS]

  Options:
    --reason TEXT     Reason for rollback

  ### check

  Checks if an agent has changed since its last snapshot.

      mix agents.version check <agent_id>

  ### stats

  Shows lineage statistics.

      mix agents.version stats

  Options:
    --json            Output as JSON

  ## Examples

      # Bump minor version with reason
      mix agents.version bump archer-supreme --minor --reason "Added new tactical capability"

      # Major version with breaking changes
      mix agents.version bump strategic-command --major \\
        --reason "Complete API redesign" \\
        --breaking "Changed coordination protocol" \\
        --breaking "Removed legacy tool support"

      # Snapshot all agents before release
      mix agents.version snapshot

      # View archer-supreme history
      mix agents.version history archer-supreme

      # Compare versions
      mix agents.version diff archer-supreme 2.0.0 2.1.0

      # Rollback to stable version
      mix agents.version rollback archer-supreme 2.0.0 --reason "Bug in 2.1.0"

  """

  use Mix.Task

  alias PrismaticAgents.Versioning.{SpecLineage, SpecVersioner}

  @shortdoc "Agent specification versioning and immutability"

  @commands ~w(bump snapshot history diff rollback check stats init)

  @switches [
    major: :boolean,
    minor: :boolean,
    patch: :boolean,
    reason: :string,
    breaking: :keep,
    json: :boolean,
    full: :boolean,
    ancestors: :boolean,
    descendants: :string,
    help: :boolean
  ]

  @aliases [
    r: :reason,
    j: :json,
    h: :help
  ]

  @impl Mix.Task
  @spec run(term()) :: term()
  def run(args) do
    # Ensure application is started for Jason
    Application.ensure_all_started(:jason)

    {opts, rest, _} = OptionParser.parse(args, switches: @switches, aliases: @aliases)

    if Keyword.get(opts, :help) do
      print_help()
    else
      case rest do
        [command | command_args] when command in @commands ->
          execute_command(String.to_existing_atom(command), command_args, opts)

        [unknown_command | _] ->
          Mix.shell().error("Unknown command: #{unknown_command}")
          Mix.shell().info("Available commands: #{Enum.join(@commands, ", ")}")
          exit({:shutdown, 1})

        [] ->
          print_help()
      end
    end
  end

  # Command Implementations

  defp execute_command(:bump, [agent_id | _], opts) do
    bump_type = determine_bump_type(opts)
    reason = Keyword.get(opts, :reason, "Version bump: #{bump_type}")
    breaking_changes = Keyword.get_values(opts, :breaking)

    Mix.shell().info("\n#{color(:cyan)}Bumping version for #{agent_id}...#{color(:reset)}")

    case SpecVersioner.bump_version(agent_id, bump_type,
           reason: reason,
           breaking_changes: breaking_changes
         ) do
      {:ok, new_version} ->
        Mix.shell().info("#{color(:green)}Successfully bumped to v#{new_version}#{color(:reset)}")

        if not Enum.empty?(breaking_changes) do
          Mix.shell().info("\n#{color(:yellow)}Breaking changes:#{color(:reset)}")

          Enum.each(breaking_changes, fn change ->
            Mix.shell().info("  - #{change}")
          end)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to bump version: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp execute_command(:bump, [], _opts) do
    Mix.shell().error("Usage: mix agents.version bump <agent_id> --major|--minor|--patch")
    exit({:shutdown, 1})
  end

  defp execute_command(:snapshot, [], _opts) do
    Mix.shell().info("\n#{color(:cyan)}Creating snapshots for all agents...#{color(:reset)}")

    {:ok, count} = SpecVersioner.create_all_snapshots()
    Mix.shell().info("#{color(:green)}Created #{count} snapshots#{color(:reset)}")
  end

  defp execute_command(:snapshot, [agent_id | _], _opts) do
    Mix.shell().info("\n#{color(:cyan)}Creating snapshot for #{agent_id}...#{color(:reset)}")

    case SpecVersioner.create_snapshot(agent_id) do
      {:ok, path} ->
        Mix.shell().info("#{color(:green)}Snapshot created: #{path}#{color(:reset)}")

      {:error, reason} ->
        Mix.shell().error("Failed to create snapshot: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp execute_command(:history, [agent_id | _], opts) do
    cond do
      Keyword.get(opts, :ancestors) ->
        show_ancestors(agent_id, opts)

      Keyword.get(opts, :descendants) ->
        show_descendants(agent_id, Keyword.get(opts, :descendants), opts)

      true ->
        show_full_history(agent_id, opts)
    end
  end

  defp execute_command(:history, [], _opts) do
    Mix.shell().error("Usage: mix agents.version history <agent_id>")
    exit({:shutdown, 1})
  end

  defp execute_command(:diff, [agent_id, v1, v2 | _], opts) do
    Mix.shell().info(
      "\n#{color(:cyan)}Comparing #{agent_id} v#{v1} vs v#{v2}...#{color(:reset)}\n"
    )

    case SpecVersioner.diff_versions(agent_id, v1, v2) do
      {:ok, diff} ->
        if Keyword.get(opts, :json) do
          print_json(diff)
        else
          print_diff(diff, opts)
        end

      {:error, :snapshot_not_found} ->
        Mix.shell().error("One or both versions not found in snapshots")
        Mix.shell().info("Available versions:")

        case SpecVersioner.list_snapshots(agent_id) do
          {:ok, versions} -> Enum.each(versions, &Mix.shell().info("  - v#{&1}"))
          _ -> :ok
        end

        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Failed to diff: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp execute_command(:diff, _, _opts) do
    Mix.shell().error("Usage: mix agents.version diff <agent_id> <version1> <version2>")
    exit({:shutdown, 1})
  end

  defp execute_command(:rollback, [agent_id, version | _], opts) do
    reason = Keyword.get(opts, :reason, "Rollback to v#{version}")

    Mix.shell().info(
      "\n#{color(:yellow)}Rolling back #{agent_id} to v#{version}...#{color(:reset)}"
    )

    case SpecVersioner.rollback(agent_id, version, reason: reason) do
      {:ok, new_version} ->
        Mix.shell().info(
          "#{color(:green)}Rolled back successfully. New version: v#{new_version}#{color(:reset)}"
        )

      {:error, :snapshot_not_found} ->
        Mix.shell().error("Version #{version} not found in snapshots")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Failed to rollback: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp execute_command(:rollback, _, _opts) do
    Mix.shell().error("Usage: mix agents.version rollback <agent_id> <version>")
    exit({:shutdown, 1})
  end

  defp execute_command(:check, [agent_id | _], _opts) do
    Mix.shell().info("\n#{color(:cyan)}Checking #{agent_id} for changes...#{color(:reset)}")

    case SpecVersioner.detect_changes(agent_id) do
      {:ok, :unchanged} ->
        Mix.shell().info("#{color(:green)}No changes detected since last snapshot#{color(:reset)}")

      {:ok, :changed} ->
        Mix.shell().info(
          "#{color(:yellow)}Agent has been modified since last snapshot#{color(:reset)}"
        )

        Mix.shell().info("Run: mix agents.version bump #{agent_id} --patch")

      {:ok, :no_snapshot} ->
        Mix.shell().info("#{color(:yellow)}No snapshot exists for this agent#{color(:reset)}")
        Mix.shell().info("Run: mix agents.version snapshot #{agent_id}")

      {:error, reason} ->
        Mix.shell().error("Failed to check: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp execute_command(:check, [], _opts) do
    Mix.shell().error("Usage: mix agents.version check <agent_id>")
    exit({:shutdown, 1})
  end

  defp execute_command(:stats, _args, opts) do
    case SpecLineage.get_statistics() do
      {:ok, stats} ->
        if Keyword.get(opts, :json) do
          print_json(stats)
        else
          print_stats(stats)
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get statistics: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp execute_command(:init, _args, _opts) do
    Mix.shell().info("\n#{color(:cyan)}Initializing lineage tracking...#{color(:reset)}")

    case SpecLineage.initialize() do
      :ok ->
        Mix.shell().info("#{color(:green)}Lineage tracking initialized#{color(:reset)}")

      {:error, reason} ->
        Mix.shell().error("Failed to initialize: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  # Helper Functions

  defp determine_bump_type(opts) do
    cond do
      Keyword.get(opts, :major) -> :major
      Keyword.get(opts, :minor) -> :minor
      true -> :patch
    end
  end

  defp show_full_history(agent_id, opts) do
    case SpecLineage.get_lineage(agent_id) do
      {:ok, versions} when versions != [] ->
        if Keyword.get(opts, :json) do
          print_json(versions)
        else
          print_history(agent_id, versions)
        end

      {:ok, []} ->
        Mix.shell().info("No version history found for #{agent_id}")
        Mix.shell().info("Run: mix agents.version snapshot #{agent_id}")

      {:error, reason} ->
        Mix.shell().error("Failed to get history: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp show_ancestors(agent_id, opts) do
    with {:ok, current} <- SpecLineage.get_current_version(agent_id),
         {:ok, ancestors} <- SpecLineage.get_ancestors(agent_id, current) do
      if Keyword.get(opts, :json) do
        print_json(%{current_version: current, ancestors: ancestors})
      else
        Mix.shell().info("\n#{color(:cyan)}Ancestors of #{agent_id} v#{current}#{color(:reset)}")
        Mix.shell().info(String.duplicate("─", 60))

        if Enum.empty?(ancestors) do
          Mix.shell().info("No ancestors (this is the original version)")
        else
          ancestors
          |> Enum.with_index()
          |> Enum.each(fn {version, idx} ->
            indent = String.duplicate("  ", idx)
            Mix.shell().info("#{indent}└─ v#{version}")
          end)

          Mix.shell().info("#{String.duplicate("  ", length(ancestors))}└─ v#{current} (current)")
        end
      end
    else
      {:error, :not_found} ->
        Mix.shell().error("Agent not found in lineage: #{agent_id}")
        exit({:shutdown, 1})
    end
  end

  defp show_descendants(agent_id, version, opts) do
    case SpecLineage.get_descendants(agent_id, version) do
      {:ok, descendants} ->
        if Keyword.get(opts, :json) do
          print_json(%{version: version, descendants: descendants})
        else
          Mix.shell().info(
            "\n#{color(:cyan)}Descendants of #{agent_id} v#{version}#{color(:reset)}"
          )

          Mix.shell().info(String.duplicate("─", 60))

          if Enum.empty?(descendants) do
            Mix.shell().info("No descendants (this is the latest version)")
          else
            Enum.each(descendants, &Mix.shell().info("  └─ v#{&1}"))
          end
        end

      {:error, reason} ->
        Mix.shell().error("Failed to get descendants: #{inspect(reason)}")
        exit({:shutdown, 1})
    end
  end

  defp print_history(agent_id, versions) do
    Mix.shell().info("\n#{color(:cyan)}Version History: #{agent_id}#{color(:reset)}")
    Mix.shell().info(String.duplicate("═", 60))

    Enum.each(versions, fn v ->
      version = v["version"]
      parent = v["parent"]
      created = v["created_at"]
      reason = v["reason"]
      breaking = v["breaking_changes"] || []

      Mix.shell().info("")
      Mix.shell().info("#{color(:bright)}v#{version}#{color(:reset)}")
      Mix.shell().info("  Created: #{created}")

      if parent, do: Mix.shell().info("  Parent: v#{parent}")

      Mix.shell().info("  Reason: #{reason}")

      if not Enum.empty?(breaking) do
        Mix.shell().info("  #{color(:yellow)}Breaking changes:#{color(:reset)}")
        Enum.each(breaking, &Mix.shell().info("    - #{&1}"))
      end

      if v["checksum"] do
        Mix.shell().info("  Checksum: #{String.slice(v["checksum"], 0..15)}...")
      end
    end)

    Mix.shell().info("\n" <> String.duplicate("─", 60))
    Mix.shell().info("Total versions: #{length(versions)}")
  end

  defp print_diff(diff, opts) do
    Mix.shell().info("#{color(:bright)}Version Comparison#{color(:reset)}")
    Mix.shell().info(String.duplicate("─", 60))
    Mix.shell().info("From: v#{diff.from_version}")
    Mix.shell().info("To:   v#{diff.to_version}")
    Mix.shell().info("")
    Mix.shell().info("#{color(:green)}+ Lines added:   #{diff.lines_added}#{color(:reset)}")
    Mix.shell().info("#{color(:red)}- Lines removed: #{diff.lines_removed}#{color(:reset)}")
    Mix.shell().info("  Total changes: #{diff.total_changes}")

    if Keyword.get(opts, :full) do
      if not Enum.empty?(diff.added_lines) do
        Mix.shell().info("\n#{color(:green)}Added lines:#{color(:reset)}")

        Enum.each(diff.added_lines, fn line ->
          Mix.shell().info("  + #{line}")
        end)
      end

      if not Enum.empty?(diff.removed_lines) do
        Mix.shell().info("\n#{color(:red)}Removed lines:#{color(:reset)}")

        Enum.each(diff.removed_lines, fn line ->
          Mix.shell().info("  - #{line}")
        end)
      end
    end
  end

  defp print_stats(stats) do
    Mix.shell().info("\n#{color(:cyan)}Lineage Statistics#{color(:reset)}")
    Mix.shell().info(String.duplicate("═", 60))
    Mix.shell().info("Total agents:                    #{stats.total_agents}")
    Mix.shell().info("Total versions:                  #{stats.total_versions}")
    Mix.shell().info("Agents with multiple versions:   #{stats.agents_with_multiple_versions}")
    Mix.shell().info("Last updated:                    #{stats.last_updated}")

    if stats.total_agents > 0 do
      avg = Float.round(stats.total_versions / stats.total_agents, 2)
      Mix.shell().info("Average versions per agent:      #{avg}")
    end
  end

  defp print_json(data) do
    case Jason.encode(data, pretty: true) do
      {:ok, json} -> Mix.shell().info(json)
      {:error, _} -> Mix.shell().error("Failed to encode JSON")
    end
  end

  defp color(:green), do: IO.ANSI.green()
  defp color(:red), do: IO.ANSI.red()
  defp color(:yellow), do: IO.ANSI.yellow()
  defp color(:cyan), do: IO.ANSI.cyan()
  defp color(:bright), do: IO.ANSI.bright()
  defp color(:reset), do: IO.ANSI.reset()

  defp print_help do
    Mix.shell().info("""
    #{IO.ANSI.cyan()}Agent Specification Versioning#{IO.ANSI.reset()}

    Semantic versioning, immutable snapshots, and lineage tracking for agent specs.

    #{IO.ANSI.yellow()}USAGE#{IO.ANSI.reset()}

        mix agents.version <command> [arguments] [options]

    #{IO.ANSI.yellow()}COMMANDS#{IO.ANSI.reset()}

        bump <agent_id>              Bump agent version
          --major                    Major version bump (breaking changes)
          --minor                    Minor version bump (new features)
          --patch                    Patch version bump (bug fixes) [default]
          --reason TEXT              Reason for version change
          --breaking TEXT            Breaking change (repeatable)

        snapshot [agent_id]          Create immutable snapshot(s)
                                     Without agent_id: snapshot all agents

        history <agent_id>           Show version history
          --json                     Output as JSON
          --ancestors                Show ancestor chain
          --descendants VERSION      Show descendants of version

        diff <id> <v1> <v2>          Compare two versions
          --full                     Show full line diff

        rollback <id> <version>      Rollback to previous version
          --reason TEXT              Reason for rollback

        check <agent_id>             Check for changes since last snapshot

        stats                        Show lineage statistics
          --json                     Output as JSON

        init                         Initialize lineage tracking

    #{IO.ANSI.yellow()}EXAMPLES#{IO.ANSI.reset()}

        # Bump minor version
        mix agents.version bump archer-supreme --minor --reason "Added capability"

        # Snapshot all agents
        mix agents.version snapshot

        # View history
        mix agents.version history archer-supreme

        # Compare versions
        mix agents.version diff archer-supreme 1.0.0 2.0.0 --full

        # Rollback
        mix agents.version rollback archer-supreme 1.0.0 --reason "Regression"

    #{IO.ANSI.yellow()}VERSIONING STRATEGY#{IO.ANSI.reset()}

        MAJOR.MINOR.PATCH

        MAJOR  Breaking changes that require coordination updates
        MINOR  New features, capabilities, or non-breaking enhancements
        PATCH  Bug fixes, documentation updates, minor adjustments

    #{IO.ANSI.cyan()}For more information, see: .aiad/agent-snapshots/README.md#{IO.ANSI.reset()}
    """)
  end
end
