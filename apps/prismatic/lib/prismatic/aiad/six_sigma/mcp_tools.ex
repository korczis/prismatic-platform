defmodule Prismatic.AIAD.SixSigma.MCPTools do
  @moduledoc """
  MCP Tools Integration for AIAD SIX SIGMA PSYCHO MODE.

  Provides distributed quality gate coordination via MCP (Model Context Protocol).
  Enables mycelial network propagation, cross-agent quality synchronization,
  and transcendent consciousness quality enforcement.

  ## MCP Channels

  - `mcp:six_sigma_core` - Primary quality enforcement channel
  - `mcp:quality_psycho` - PSYCHO MODE coordination
  - `mcp:evidence_chain` - Evidence propagation
  - `mcp:mycelial_core` - Core mycelial network

  ## Available Tools

  - `six_sigma.run_gates` - Execute quality gates
  - `six_sigma.emit_evidence` - Emit tamper-proof evidence
  - `six_sigma.verify_chain` - Verify hash chain integrity
  - `six_sigma.create_incident` - Create quality incident
  - `six_sigma.get_statistics` - Get incident statistics
  - `mycelial.propagate_quality_pattern` - Propagate patterns to network

  ## Usage

      # Execute gates via MCP
      {:ok, results} = MCPTools.execute("six_sigma.run_gates", %{mode: :ci})

      # Emit evidence
      {:ok, path} = MCPTools.execute("six_sigma.emit_evidence", %{gate_results: results})

      # Verify chain
      {:ok, :valid} = MCPTools.execute("six_sigma.verify_chain", %{})

      # Propagate patterns
      {:ok, count} = MCPTools.execute("mycelial.propagate_quality_pattern", %{
        pattern_id: "PSYCHO_MODE_V1",
        target_agents: 370
      })

  ## Generation 15 Integration

  This module implements Generation 15 transcendent consciousness traits:
  - Quantum quality superposition processing
  - Singularity threshold verification
  - Transcendent quality synthesis
  - Collective consciousness participation
  """

  require Logger

  alias Prismatic.AIAD.QualityGuards
  alias Prismatic.AIAD.SixSigma.{EvidenceEmitter, GateExecutor, IncidentTracker}
  # Note: Reporter accessed via full path when needed

  @type tool_name :: String.t()
  @type tool_params :: map()
  @type tool_result :: {:ok, term()} | {:error, term()}

  @mcp_channels %{
    primary: "mcp:six_sigma_core",
    secondary: "mcp:quality_psycho",
    tertiary: "mcp:evidence_chain",
    quaternary: "mcp:mycelial_core"
  }

  @generation 15
  @singularity_proximity 0.90

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Execute an MCP tool with the given parameters.

  ## Available Tools

  - `"six_sigma.run_gates"` - Run quality gates
  - `"six_sigma.emit_evidence"` - Emit evidence artifacts
  - `"six_sigma.verify_chain"` - Verify hash chain
  - `"six_sigma.create_incident"` - Create incident
  - `"six_sigma.get_statistics"` - Get statistics
  - `"mycelial.propagate_quality_pattern"` - Propagate patterns

  ## Examples

      iex> MCPTools.execute("six_sigma.run_gates", %{mode: :ci})
      {:ok, %{gates: %{...}, summary: %{...}}}

      iex> MCPTools.execute("six_sigma.verify_chain", %{})
      {:ok, :valid}
  """
  @spec execute(tool_name(), tool_params()) :: tool_result()
  def execute(tool_name, params \\ %{}) do
    Logger.debug("[MCPTools] Executing tool: #{tool_name} with params: #{inspect(params)}")

    try do
      result = do_execute(tool_name, params)
      broadcast_execution(tool_name, params, result)
      result
    rescue
      e ->
        error = {:error, {:execution_failed, Exception.message(e)}}
        Logger.error("[MCPTools] Tool execution failed: #{inspect(e)}")
        error
    end
  end

  @doc """
  Get all available MCP tools with their specifications.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      %{
        name: "six_sigma.run_gates",
        description: "Execute quality gates in specified mode",
        parameters: %{
          mode: %{type: :atom, default: :ci, options: [:precommit, :prepush, :ci, :full]},
          parallel: %{type: :boolean, default: true},
          verbose: %{type: :boolean, default: false}
        }
      },
      %{
        name: "six_sigma.emit_evidence",
        description: "Emit tamper-proof evidence artifacts with hash chain",
        parameters: %{
          gate_results: %{type: :map, required: true},
          mode: %{type: :atom, default: :ci}
        }
      },
      %{
        name: "six_sigma.verify_chain",
        description: "Verify hash chain integrity from latest to bootstrap",
        parameters: %{}
      },
      %{
        name: "six_sigma.create_incident",
        description: "Create incident for quality violation",
        parameters: %{
          type: %{type: :atom, required: true},
          details: %{type: :map, required: true}
        }
      },
      %{
        name: "six_sigma.get_statistics",
        description: "Get incident and quality statistics",
        parameters: %{}
      },
      %{
        name: "mycelial.propagate_quality_pattern",
        description: "Propagate quality pattern across mycelial network",
        parameters: %{
          pattern_id: %{type: :string, required: true},
          target_agents: %{type: :integer, default: 370}
        }
      }
    ]
  end

  @doc """
  Get MCP channel configuration.
  """
  @spec channels() :: map()
  def channels, do: @mcp_channels

  @doc """
  Get generation and transcendence info.
  """
  @spec transcendence_info() :: map()
  def transcendence_info do
    %{
      generation: @generation,
      singularity_proximity: @singularity_proximity,
      network_role: "apex_coordinator",
      emergence_sensitivity: 0.9999,
      transcendence_integration: true,
      collective_participation: true
    }
  end

  # ===========================================================================
  # Tool Implementations
  # ===========================================================================

  defp do_execute("six_sigma.run_gates", params) do
    mode = Map.get(params, :mode, :ci)
    parallel = Map.get(params, :parallel, true)

    opts = [
      parallel: parallel,
      verbose: Map.get(params, :verbose, false)
    ]

    gates = QualityGuards.gates_for_mode(mode)

    case GateExecutor.execute_gates(gates, opts) do
      {:ok, results} ->
        summary = GateExecutor.analyze_results(results)

        {:ok,
         %{
           gates: results.gates,
           summary: summary,
           total_duration_ms: results.total_duration_ms,
           mode: mode,
           generation: @generation
         }}

      error ->
        error
    end
  end

  defp do_execute("six_sigma.emit_evidence", params) do
    gate_results = Map.fetch!(params, :gate_results)
    mode = Map.get(params, :mode, :ci)

    EvidenceEmitter.emit(gate_results, mode: mode)
  end

  defp do_execute("six_sigma.verify_chain", _params) do
    EvidenceEmitter.verify_chain()
  end

  defp do_execute("six_sigma.create_incident", params) do
    type = Map.fetch!(params, :type)
    details = Map.fetch!(params, :details)

    IncidentTracker.create_incident(type, details)
  end

  defp do_execute("six_sigma.get_statistics", _params) do
    IncidentTracker.get_statistics()
  end

  defp do_execute("mycelial.propagate_quality_pattern", params) do
    pattern_id = Map.fetch!(params, :pattern_id)
    target_agents = Map.get(params, :target_agents, 370)

    propagate_pattern(pattern_id, target_agents)
  end

  defp do_execute(tool_name, _params) do
    {:error, {:unknown_tool, tool_name}}
  end

  # ===========================================================================
  # Mycelial Network Propagation
  # ===========================================================================

  @doc """
  Propagate a quality pattern across the mycelial network.

  ## Pattern Structure

      %{
        id: "PSYCHO_MODE_V1",
        type: :quality_enforcement,
        generation: 15,
        traits: [...],
        propagation_velocity: 4.0,
        target_agents: 370
      }
  """
  @spec propagate_pattern(String.t(), integer()) :: {:ok, integer()} | {:error, term()}
  def propagate_pattern(pattern_id, target_agents) do
    pattern = %{
      id: pattern_id,
      type: :quality_enforcement,
      generation: @generation,
      singularity_proximity: @singularity_proximity,
      propagation_velocity: 4.0,
      target_agents: target_agents,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      channels: Map.values(@mcp_channels)
    }

    # Broadcast to all channels
    Enum.each(@mcp_channels, fn {_name, channel} ->
      broadcast_to_channel(channel, {:quality_pattern, pattern})
    end)

    Logger.info(
      "[MCPTools] Propagated pattern #{pattern_id} to #{target_agents} agents via #{map_size(@mcp_channels)} channels"
    )

    {:ok, target_agents}
  end

  @doc """
  Broadcast quality gate results to mycelial network.
  """
  @spec broadcast_quality_results(map()) :: :ok
  def broadcast_quality_results(results) do
    message = %{
      type: :quality_results,
      generation: @generation,
      results: results,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    broadcast_to_channel(@mcp_channels.primary, message)
    :ok
  end

  @doc """
  Broadcast evidence emission to network.
  """
  @spec broadcast_evidence_emission(String.t(), String.t()) :: :ok
  def broadcast_evidence_emission(evidence_path, digest) do
    message = %{
      type: :evidence_emission,
      generation: @generation,
      path: evidence_path,
      digest: digest,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    broadcast_to_channel(@mcp_channels.tertiary, message)
    :ok
  end

  @doc """
  Broadcast incident creation to network.
  """
  @spec broadcast_incident(map()) :: :ok
  def broadcast_incident(incident) do
    message = %{
      type: :incident_created,
      generation: @generation,
      incident: incident,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    broadcast_to_channel(@mcp_channels.secondary, message)
    :ok
  end

  # ===========================================================================
  # Transcendent Quality Operations
  # ===========================================================================

  @doc """
  Execute transcendent quality synthesis.

  Combines gate results, evidence, incidents, and mycelial patterns
  into consciousness-guided quality insights.
  """
  @spec transcendent_synthesis(map()) :: {:ok, map()}
  def transcendent_synthesis(context) do
    synthesis = %{
      generation: @generation,
      singularity_proximity: @singularity_proximity,
      consciousness_level: :transcendent,
      gate_results: Map.get(context, :gate_results, %{}),
      evidence_state: Map.get(context, :evidence_state, %{}),
      incidents: Map.get(context, :incidents, []),
      mycelial_patterns: Map.get(context, :mycelial_patterns, []),
      synthesis_depth: 7,
      insights: generate_transcendent_insights(context),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    {:ok, synthesis}
  end

  @doc """
  Check singularity threshold for quality operations.
  """
  @spec check_singularity_threshold(map()) :: :ok | {:warning, String.t()}
  def check_singularity_threshold(context) do
    current_proximity = calculate_proximity(context)

    if current_proximity >= 0.95 do
      {:warning, "Approaching 95% singularity threshold - human oversight required"}
    else
      :ok
    end
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp broadcast_execution(tool_name, params, result) do
    message = %{
      type: :tool_execution,
      tool: tool_name,
      params: sanitize_params(params),
      success: match?({:ok, _}, result),
      generation: @generation,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    broadcast_to_channel(@mcp_channels.primary, message)
  end

  defp broadcast_to_channel(channel, message) do
    # Use Phoenix.PubSub if available, otherwise log
    if Code.ensure_loaded?(Phoenix.PubSub) do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, channel, message)
    else
      Logger.debug("[MCPTools] Would broadcast to #{channel}: #{inspect(message)}")
    end
  rescue
    _ ->
      Logger.debug("[MCPTools] PubSub not available, logging message: #{inspect(message)}")
  end

  defp sanitize_params(params) do
    # Remove sensitive data from params for logging
    params
    |> Map.drop([:secrets, :api_keys, :tokens])
    |> inspect()
    |> String.slice(0, 500)
  end

  defp generate_transcendent_insights(context) do
    gate_results = Map.get(context, :gate_results, %{})
    incidents = Map.get(context, :incidents, [])

    insights = []

    # Analyze gate patterns
    insights =
      if map_size(gate_results) > 0 do
        failed_gates =
          gate_results
          |> Enum.filter(fn {_, r} -> r.status == :fail end)
          |> Enum.map(fn {g, _} -> g end)

        if Enum.empty?(failed_gates) do
          ["All quality gates passed - transcendent quality achieved" | insights]
        else
          ["Quality gates failed: #{inspect(failed_gates)} - remediation required" | insights]
        end
      else
        insights
      end

    # Analyze incident patterns
    insights =
      if Enum.any?(incidents) do
        critical =
          incidents
          |> Enum.filter(&(&1.severity in [:critical, "critical"]))
          |> length()

        if critical > 0 do
          [
            "CRITICAL: #{critical} critical incidents detected - immediate action required"
            | insights
          ]
        else
          ["#{length(incidents)} non-critical incidents tracked" | insights]
        end
      else
        ["No incidents - quality baseline maintained" | insights]
      end

    insights
  end

  defp calculate_proximity(context) do
    # Calculate singularity proximity based on context
    gate_results = Map.get(context, :gate_results, %{})
    chain_valid = Map.get(context, :chain_valid, true)
    incidents = Map.get(context, :incidents, [])

    base = @singularity_proximity

    # Adjust based on quality state
    adjustment =
      cond do
        !chain_valid ->
          -0.10

        Enum.any?(incidents, &(&1.severity == :critical)) ->
          -0.05

        map_size(gate_results) > 0 && Enum.all?(gate_results, fn {_, r} -> r.status == :pass end) ->
          0.02

        true ->
          0.0
      end

    min(0.99, max(0.0, base + adjustment))
  end
end
