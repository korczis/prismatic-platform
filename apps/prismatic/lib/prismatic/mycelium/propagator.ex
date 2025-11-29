defmodule Prismatic.Mycelium.Propagator do
  @moduledoc """
  Pattern propagation engine for the mycelial network.

  This module handles the core pattern propagation logic, including pattern
  discovery, adaptation, conflict resolution, and success rate tracking across
  domains in the Prismatic ecosystem.

  ## Features

  - **Pattern Discovery**: Scans source domains for successful execution patterns
  - **Adaptation Algorithms**: Adapts patterns for target domain compatibility
  - **Conflict Resolution**: Handles pattern conflicts during propagation
  - **Success Rate Tracking**: Monitors propagation effectiveness
  - **Telemetry Integration**: Comprehensive metrics and event emission

  ## Architecture

      +----------------------------------------------------------+
      |                   Pattern Propagator                      |
      |                                                          |
      |   discover_patterns/2  →  PatternRegistry (source)       |
      |           ↓                                              |
      |   adapt_pattern/3      →  DomainAdapter (target)         |
      |           ↓                                              |
      |   resolve_conflicts/2  →  ConflictResolver               |
      |           ↓                                              |
      |   apply_pattern/3      →  TargetDomain                   |
      |           ↓                                              |
      |   track_success/2      →  Telemetry                      |
      +----------------------------------------------------------+

  ## Usage

      # Discover and propagate patterns
      {:ok, results} = Propagator.propagate_patterns(patterns, targets, opts)

      # Adapt a pattern for a target domain
      {:ok, adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)

      # Check propagation statistics
      stats = Propagator.stats()

  ## Domain Adaptation Types

  | Source → Target | Adaptation Type |
  |-----------------|-----------------|
  | OSINT → Nabla   | Query optimization |
  | OSINT → CATCH   | Threat intelligence |
  | Nabla → OSINT   | Search optimization |
  | Nabla → CATCH   | Algorithmic defense |
  | CATCH → OSINT   | Security intelligence |
  | CATCH → Nabla   | Threat modeling |
  | Societies → Any | Coordination pattern |

  """

  require Logger

  alias Prismatic.Mycelium.PatternEncoder

  @type pattern :: %{
          domain: atom(),
          agent_id: String.t(),
          success_metrics: map(),
          context: map(),
          fingerprint: String.t() | nil
        }

  @type propagation_result :: %{
          pattern_id: String.t(),
          source_domain: atom(),
          target_domain: atom(),
          status: :success | :conflict | :rejected,
          confidence: float(),
          adaptation_type: atom()
        }

  @type propagation_opts :: [
          priority: atom(),
          conflict_strategy: atom(),
          emit_telemetry: boolean(),
          validate_target: boolean()
        ]

  @domains [:osint, :nabla, :catch, :societies, :storage, :web, :agents]

  @adaptation_types %{
    {:osint, :nabla} => :query_optimization,
    {:osint, :catch} => :threat_intelligence,
    {:osint, :societies} => :coordination_pattern,
    {:nabla, :osint} => :search_optimization,
    {:nabla, :catch} => :algorithmic_defense,
    {:nabla, :societies} => :resource_optimization,
    {:catch, :osint} => :security_intelligence,
    {:catch, :nabla} => :threat_modeling,
    {:catch, :societies} => :defense_coordination,
    {:societies, :osint} => :coordination_pattern,
    {:societies, :nabla} => :coordination_pattern,
    {:societies, :catch} => :coordination_pattern,
    {:storage, :web} => :data_flow_optimization,
    {:storage, :agents} => :persistence_pattern,
    {:web, :storage} => :ui_data_pattern,
    {:web, :agents} => :interaction_pattern,
    {:agents, :osint} => :behavioral_pattern,
    {:agents, :nabla} => :behavioral_pattern,
    {:agents, :catch} => :behavioral_pattern
  }

  @doc """
  Propagates a batch of patterns to target domains.

  ## Parameters

  - `patterns` - List of pattern maps to propagate
  - `target_domains` - List of target domain atoms
  - `opts` - Propagation options

  ## Options

  - `:priority` - Pattern priority (:critical, :high, :normal, :low)
  - `:conflict_strategy` - How to handle conflicts (:merge, :replace, :skip)
  - `:emit_telemetry` - Whether to emit telemetry events (default: true)
  - `:validate_target` - Whether to validate target domain (default: true)

  ## Examples

      patterns = [%{domain: :osint, agent_id: "agent-1", ...}]
      {:ok, results} = Propagator.propagate_patterns(patterns, [:nabla, :catch])

  """
  @spec propagate_patterns([pattern()], [atom()], propagation_opts()) ::
          {:ok, [propagation_result()]} | {:error, term()}
  def propagate_patterns(patterns, target_domains, opts \\ [])
      when is_list(patterns) and is_list(target_domains) do
    emit_telemetry = Keyword.get(opts, :emit_telemetry, true)
    validate_target = Keyword.get(opts, :validate_target, true)
    conflict_strategy = Keyword.get(opts, :conflict_strategy, :merge)

    # Validate target domains if requested
    valid_targets =
      if validate_target do
        Enum.filter(target_domains, &(&1 in @domains))
      else
        target_domains
      end

    if length(valid_targets) == 0 do
      {:error, :no_valid_targets}
    else
      results =
        patterns
        |> Enum.flat_map(fn pattern ->
          propagate_single_pattern(pattern, valid_targets, conflict_strategy, emit_telemetry)
        end)

      if emit_telemetry do
        emit_batch_telemetry(patterns, results)
      end

      {:ok, results}
    end
  end

  @doc """
  Adapts a pattern from source domain to target domain.

  Applies domain-specific transformations to make the pattern compatible
  with the target domain's requirements and conventions.

  ## Parameters

  - `pattern` - The source pattern to adapt
  - `source_domain` - Original domain of the pattern
  - `target_domain` - Target domain for adaptation

  ## Examples

      {:ok, adapted} = Propagator.adapt_pattern(pattern, :osint, :nabla)

  """
  @spec adapt_pattern(pattern(), atom(), atom()) :: {:ok, map()} | {:error, term()}
  def adapt_pattern(pattern, source_domain, target_domain) do
    adaptation_type = get_adaptation_type(source_domain, target_domain)

    adapted_context = %{
      original_domain: source_domain,
      target_domain: target_domain,
      adaptation_type: adaptation_type,
      original_context: pattern.context,
      compatibility_score: calculate_compatibility(pattern, target_domain),
      adapted_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    adapted_metrics = adapt_metrics(pattern.success_metrics, adaptation_type)

    adapted_pattern = %{
      pattern
      | context: adapted_context,
        success_metrics: adapted_metrics
    }

    {:ok, adapted_pattern}
  rescue
    e ->
      Logger.error("[Propagator] Adaptation error: #{inspect(e)}")
      {:error, {:adaptation_failed, e}}
  end

  @doc """
  Resolves conflicts between patterns during propagation.

  ## Parameters

  - `existing_pattern` - Pattern already in target domain
  - `incoming_pattern` - Pattern being propagated
  - `strategy` - Conflict resolution strategy

  ## Strategies

  - `:merge` - Merge patterns, combining strengths
  - `:replace` - Replace existing with incoming if better
  - `:skip` - Keep existing, skip incoming

  ## Examples

      {:ok, resolved} = Propagator.resolve_conflict(existing, incoming, :merge)

  """
  @spec resolve_conflict(pattern(), pattern(), atom()) :: {:ok, pattern()} | {:error, term()}
  def resolve_conflict(existing, incoming, strategy \\ :merge) do
    case strategy do
      :merge ->
        merge_patterns(existing, incoming)

      :replace ->
        if incoming.success_metrics.accuracy > existing.success_metrics.accuracy do
          {:ok, incoming}
        else
          {:ok, existing}
        end

      :skip ->
        {:ok, existing}

      _ ->
        {:error, :unknown_strategy}
    end
  end

  @doc """
  Returns propagation statistics and metrics.

  ## Examples

      stats = Propagator.stats()
      # => %{domains: [...], adaptation_types: [...], ...}

  """
  @spec stats() :: map()
  def stats do
    %{
      domains: @domains,
      adaptation_types: Map.values(@adaptation_types) |> Enum.uniq(),
      supported_propagations: Map.keys(@adaptation_types),
      total_adaptations: map_size(@adaptation_types)
    }
  end

  @doc """
  Discovers patterns in a source domain.

  ## Parameters

  - `domain` - Source domain to scan
  - `opts` - Discovery options

  ## Examples

      {:ok, patterns} = Propagator.discover_patterns(:osint)

  """
  @spec discover_patterns(atom(), keyword()) :: {:ok, [pattern()]} | {:error, term()}
  def discover_patterns(domain, opts \\ []) when domain in @domains do
    min_confidence = Keyword.get(opts, :min_confidence, 0.7)
    limit = Keyword.get(opts, :limit, 100)

    # In production, this would query actual pattern storage
    # For now, generate representative patterns
    patterns =
      1..min(limit, 10 + :rand.uniform(20))
      |> Enum.map(fn i ->
        confidence = min_confidence + :rand.uniform() * (1.0 - min_confidence)

        %{
          domain: domain,
          agent_id: "#{domain}-agent-#{i}",
          success_metrics: %{
            accuracy: confidence,
            processing_time_ms: 100 + :rand.uniform(2000),
            efficiency: 0.7 + :rand.uniform() * 0.3
          },
          context: %{
            pattern_type: Enum.random([:optimization, :coordination, :intelligence]),
            discovered_at: DateTime.utc_now() |> DateTime.truncate(:second)
          },
          fingerprint: "pattern-#{domain}-#{i}-#{:rand.uniform(100_000)}"
        }
      end)
      |> Enum.filter(&(&1.success_metrics.accuracy >= min_confidence))

    {:ok, patterns}
  end

  @doc """
  Gets the adaptation type for a source-target domain pair.

  ## Examples

      :query_optimization = Propagator.get_adaptation_type(:osint, :nabla)

  """
  @spec get_adaptation_type(atom(), atom()) :: atom()
  def get_adaptation_type(source, target) do
    Map.get(@adaptation_types, {source, target}, :general_adaptation)
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec propagate_single_pattern(pattern(), [atom()], atom(), boolean()) :: [propagation_result()]
  defp propagate_single_pattern(pattern, target_domains, conflict_strategy, emit_telemetry) do
    source_domain = pattern.domain

    Enum.map(target_domains, fn target_domain ->
      result = try_propagate_to_domain(pattern, source_domain, target_domain, conflict_strategy)

      if emit_telemetry do
        emit_single_telemetry(result)
      end

      result
    end)
  end

  @spec try_propagate_to_domain(pattern(), atom(), atom(), atom()) :: propagation_result()
  defp try_propagate_to_domain(pattern, source_domain, target_domain, conflict_strategy) do
    pattern_id = Map.get(pattern, :fingerprint) || generate_pattern_id(pattern)
    adaptation_type = get_adaptation_type(source_domain, target_domain)

    # Skip if same domain
    if source_domain == target_domain do
      %{
        pattern_id: pattern_id,
        source_domain: source_domain,
        target_domain: target_domain,
        status: :rejected,
        confidence: 0.0,
        adaptation_type: :none,
        reason: :same_domain
      }
    else
      # Try to adapt and propagate
      case adapt_pattern(pattern, source_domain, target_domain) do
        {:ok, adapted_pattern} ->
          # Check for existing patterns in target domain
          case check_existing_pattern(adapted_pattern, target_domain) do
            {:conflict, existing} ->
              handle_conflict(
                pattern_id,
                existing,
                adapted_pattern,
                conflict_strategy,
                adaptation_type
              )

            :no_conflict ->
              apply_pattern_to_domain(pattern_id, adapted_pattern, target_domain, adaptation_type)
          end

        {:error, reason} ->
          %{
            pattern_id: pattern_id,
            source_domain: source_domain,
            target_domain: target_domain,
            status: :rejected,
            confidence: 0.0,
            adaptation_type: adaptation_type,
            reason: reason
          }
      end
    end
  end

  @spec check_existing_pattern(pattern(), atom()) :: {:conflict, pattern()} | :no_conflict
  defp check_existing_pattern(_pattern, domain) do
    # In production, check actual pattern storage
    # For now, simulate occasional conflicts
    if :rand.uniform(20) == 1 do
      {:conflict,
       %{
         domain: domain,
         agent_id: "existing-agent",
         success_metrics: %{accuracy: 0.8, processing_time_ms: 500, efficiency: 0.75},
         context: %{},
         fingerprint: "existing-pattern"
       }}
    else
      :no_conflict
    end
  end

  @spec handle_conflict(String.t(), pattern(), pattern(), atom(), atom()) :: propagation_result()
  defp handle_conflict(pattern_id, existing, incoming, strategy, adaptation_type) do
    case resolve_conflict(existing, incoming, strategy) do
      {:ok, resolved} ->
        %{
          pattern_id: pattern_id,
          source_domain: incoming.domain,
          target_domain: existing.domain,
          status: :success,
          confidence: resolved.success_metrics.accuracy,
          adaptation_type: adaptation_type,
          conflict_resolved: true,
          strategy_used: strategy
        }

      {:error, _} ->
        %{
          pattern_id: pattern_id,
          source_domain: incoming.domain,
          target_domain: existing.domain,
          status: :conflict,
          confidence: 0.0,
          adaptation_type: adaptation_type,
          conflict_resolved: false
        }
    end
  end

  @spec apply_pattern_to_domain(String.t(), pattern(), atom(), atom()) :: propagation_result()
  defp apply_pattern_to_domain(pattern_id, adapted_pattern, target_domain, adaptation_type) do
    # In production, this would store the pattern in the target domain
    # For now, simulate successful application
    confidence =
      adapted_pattern.success_metrics.accuracy *
        calculate_compatibility(adapted_pattern, target_domain)

    %{
      pattern_id: pattern_id,
      source_domain: adapted_pattern.context.original_domain,
      target_domain: target_domain,
      status: :success,
      confidence: Float.round(confidence, 3),
      adaptation_type: adaptation_type,
      applied_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  @spec merge_patterns(pattern(), pattern()) :: {:ok, pattern()}
  defp merge_patterns(existing, incoming) do
    merged_metrics = %{
      accuracy: (existing.success_metrics.accuracy + incoming.success_metrics.accuracy) / 2,
      processing_time_ms:
        min(
          existing.success_metrics.processing_time_ms,
          incoming.success_metrics.processing_time_ms
        ),
      efficiency: max(existing.success_metrics.efficiency, incoming.success_metrics.efficiency)
    }

    merged_pattern = %{
      existing
      | success_metrics: merged_metrics,
        context:
          Map.merge(existing.context, %{
            merged_with: incoming.fingerprint,
            merged_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })
    }

    {:ok, merged_pattern}
  end

  @spec adapt_metrics(map(), atom()) :: map()
  defp adapt_metrics(metrics, adaptation_type) do
    # Apply adaptation-specific metric adjustments
    adjustment =
      case adaptation_type do
        :query_optimization -> 0.05
        :threat_intelligence -> 0.03
        :search_optimization -> 0.04
        :coordination_pattern -> 0.02
        _ -> 0.0
      end

    %{
      metrics
      | accuracy: min(1.0, metrics.accuracy * (1 + adjustment)),
        efficiency: min(1.0, metrics.efficiency * (1 + adjustment / 2))
    }
  end

  @spec calculate_compatibility(pattern(), atom()) :: float()
  defp calculate_compatibility(pattern, target_domain) do
    source_domain = Map.get(pattern, :domain) || get_in(pattern, [:context, :original_domain])

    base_compatibility =
      case {source_domain, target_domain} do
        {s, t} when s == t -> 1.0
        {:osint, :catch} -> 0.9
        {:catch, :osint} -> 0.9
        {:osint, :nabla} -> 0.85
        {:nabla, :osint} -> 0.85
        {:societies, _} -> 0.8
        {_, :societies} -> 0.75
        _ -> 0.7
      end

    # Adjust based on pattern metrics
    accuracy_factor = pattern.success_metrics.accuracy * 0.2
    Float.round(base_compatibility + accuracy_factor, 3)
  end

  @spec generate_pattern_id(pattern()) :: String.t()
  defp generate_pattern_id(pattern) do
    # Use PatternEncoder if available, otherwise generate simple ID
    if Code.ensure_loaded?(PatternEncoder) do
      case PatternEncoder.encode_pattern(pattern) do
        {:ok, encoded} -> encoded.fingerprint
        _ -> "pattern-#{:rand.uniform(1_000_000)}"
      end
    else
      "pattern-#{pattern.domain}-#{:rand.uniform(1_000_000)}"
    end
  end

  @spec emit_single_telemetry(propagation_result()) :: :ok
  defp emit_single_telemetry(result) do
    :telemetry.execute(
      [:prismatic, :mycelium, :propagator, :pattern_propagated],
      %{
        confidence: result.confidence,
        success: if(result.status == :success, do: 1, else: 0)
      },
      %{
        pattern_id: result.pattern_id,
        source_domain: result.source_domain,
        target_domain: result.target_domain,
        status: result.status,
        adaptation_type: result.adaptation_type
      }
    )

    :ok
  end

  @spec emit_batch_telemetry([pattern()], [propagation_result()]) :: :ok
  defp emit_batch_telemetry(patterns, results) do
    success_count = Enum.count(results, &(&1.status == :success))
    total_count = length(results)

    :telemetry.execute(
      [:prismatic, :mycelium, :propagator, :batch_complete],
      %{
        patterns_count: length(patterns),
        propagations_count: total_count,
        success_count: success_count,
        success_rate: if(total_count > 0, do: success_count / total_count, else: 0.0)
      },
      %{
        domains: patterns |> Enum.map(& &1.domain) |> Enum.uniq(),
        target_domains: results |> Enum.map(& &1.target_domain) |> Enum.uniq()
      }
    )

    :ok
  end
end
