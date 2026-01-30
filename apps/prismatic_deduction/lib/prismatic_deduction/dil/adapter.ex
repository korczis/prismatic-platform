defmodule PrismaticDeduction.DIL.Adapter do
  @moduledoc """
  Decision Integrity Layer (DIL) adapter for bidirectional communication.

  This module provides full DIL protocol compliance for the Prismatic Deduction Engine,
  enabling integration with decision-making systems that require integrity verification.

  ## DIL Protocol

  The Decision Integrity Layer protocol defines:
  - Decision Events: Discrete decision points with context
  - Integrity Constraints: Rules that must be satisfied
  - Verification Results: Outcomes of constraint checking
  - Audit Trail: Complete history of decisions and verifications

  ## Features

  - Convert findings to DIL decision events
  - Import DIL constraints as deduction rules
  - Export verification results
  - Maintain bidirectional sync

  ## Example

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> dil_format = PrismaticDeduction.DIL.Adapter.to_dil_format(findings)
      iex> is_map(dil_format)
      true
  """

  alias PrismaticDeduction.{Findings, Graph, Claim, Relation}

  @type dil_decision_event :: %{
          event_id: String.t(),
          event_type: atom(),
          timestamp: DateTime.t(),
          context: map(),
          constraints: [map()],
          verification_status: atom()
        }

  @type dil_constraint :: %{
          constraint_id: String.t(),
          constraint_type: atom(),
          expression: String.t(),
          severity: atom(),
          metadata: map()
        }

  @type dil_verification_result :: %{
          result_id: String.t(),
          decision_id: String.t(),
          status: :passed | :failed | :warning | :pending,
          violations: [map()],
          timestamp: DateTime.t()
        }

  @type conversion_options :: [
          include_metadata: boolean(),
          include_audit_trail: boolean(),
          severity_threshold: float(),
          namespace: String.t()
        ]

  @doc """
  Converts deduction findings to full DIL protocol format.

  This is the enhanced version of `Rules.to_dil_format/1` with full protocol compliance.

  ## Options

  - `:include_metadata` - Include extended metadata (default: true)
  - `:include_audit_trail` - Include audit information (default: true)
  - `:severity_threshold` - Minimum severity to include (default: 0.0)
  - `:namespace` - DIL namespace for identifiers (default: "prismatic_deduction")

  ## Examples

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> dil = PrismaticDeduction.DIL.Adapter.to_dil_format(findings)
      iex> Map.has_key?(dil, :decision_events)
      true
  """
  @spec to_dil_format(Findings.t(), conversion_options()) :: map()
  def to_dil_format(%Findings{} = findings, opts \\ []) do
    include_metadata = Keyword.get(opts, :include_metadata, true)
    include_audit = Keyword.get(opts, :include_audit_trail, true)
    threshold = Keyword.get(opts, :severity_threshold, 0.0)
    namespace = Keyword.get(opts, :namespace, "prismatic_deduction")

    # Filter by severity threshold
    filtered_findings = Findings.filter_by_severity(findings, threshold)

    # Generate decision events from contradictions
    decision_events =
      filtered_findings.contradictions
      |> Enum.map(&contradiction_to_decision_event(&1, namespace))

    # Generate integrity constraints from gaps
    integrity_constraints =
      (filtered_findings.missing_requirements ++ filtered_findings.implied_missing)
      |> Enum.map(&gap_to_constraint(&1, namespace))

    # Generate verification result
    verification = %{
      result_id: generate_id(namespace, "verification"),
      session_id: namespace,
      status: determine_overall_status(filtered_findings),
      total_events: length(decision_events),
      total_constraints: length(integrity_constraints),
      violations: extract_violations(filtered_findings),
      timestamp: DateTime.utc_now()
    }

    result = %{
      protocol_version: "1.0.0",
      source: "prismatic_deduction",
      namespace: namespace,
      decision_events: decision_events,
      integrity_constraints: integrity_constraints,
      verification_result: verification
    }

    # Add metadata if requested
    result =
      if include_metadata do
        Map.put(result, :metadata, %{
          findings_summary: %{
            total_contradictions: length(findings.contradictions),
            total_missing_requirements: length(findings.missing_requirements),
            total_implied_missing: length(findings.implied_missing),
            max_severity: Findings.max_severity(findings)
          },
          generation_timestamp: DateTime.utc_now(),
          lean_verification_pending:
            Enum.any?(findings.contradictions, & &1.meta[:lean_proof_hook])
        })
      else
        result
      end

    # Add audit trail if requested
    if include_audit do
      Map.put(result, :audit_trail, %{
        created_at: DateTime.utc_now(),
        source_module: __MODULE__,
        conversion_options: opts,
        findings_hash: hash_findings(findings)
      })
    else
      result
    end
  end

  @doc """
  Converts a DIL constraint to a deduction relation.

  ## Examples

      iex> constraint = %{constraint_type: :requires, source_id: "c1", target_id: "c2", weight: 0.9}
      iex> {:ok, relation} = PrismaticDeduction.DIL.Adapter.constraint_to_relation(constraint)
      iex> relation.type
      :requires
  """
  @spec constraint_to_relation(map()) :: {:ok, Relation.t()} | {:error, term()}
  def constraint_to_relation(
        %{constraint_type: type, source_id: from, target_id: to} = constraint
      ) do
    relation_type = constraint_type_to_relation_type(type)
    weight = Map.get(constraint, :weight, 1.0)
    meta = Map.get(constraint, :metadata, %{})

    Relation.new(%{
      from_id: from,
      to_id: to,
      type: relation_type,
      weight: weight,
      meta: Map.put(meta, :dil_source, true)
    })
  end

  def constraint_to_relation(_), do: {:error, :invalid_constraint_format}

  @doc """
  Converts a DIL decision event to a deduction claim.

  ## Examples

      iex> event = %{event_id: "e1", subject: :test, predicate: :status, object: :active, confidence: 0.95}
      iex> {:ok, claim} = PrismaticDeduction.DIL.Adapter.event_to_claim(event)
      iex> claim.id
      "e1"
  """
  @spec event_to_claim(map()) :: {:ok, Claim.t()} | {:error, term()}
  def event_to_claim(
        %{event_id: id, subject: subject, predicate: predicate, object: object} = event
      ) do
    confidence = Map.get(event, :confidence, 1.0)
    scope = Map.get(event, :scope, :global)
    meta = Map.get(event, :metadata, %{})

    Claim.new(%{
      id: id,
      subject: subject,
      predicate: predicate,
      object: object,
      confidence: confidence,
      scope: scope,
      meta: Map.put(meta, :dil_source, true)
    })
  end

  def event_to_claim(_), do: {:error, :invalid_event_format}

  @doc """
  Imports DIL data into a deduction graph.

  ## Examples

      iex> graph = PrismaticDeduction.Graph.new()
      iex> dil_data = %{events: [], constraints: []}
      iex> {:ok, updated_graph} = PrismaticDeduction.DIL.Adapter.import_dil_data(graph, dil_data)
      iex> is_struct(updated_graph, PrismaticDeduction.Graph)
      true
  """
  @spec import_dil_data(Graph.t(), map()) :: {:ok, Graph.t()} | {:error, term()}
  def import_dil_data(%Graph{} = graph, %{} = dil_data) do
    events = Map.get(dil_data, :events, [])
    constraints = Map.get(dil_data, :constraints, [])

    # Import events as claims
    graph_with_claims =
      Enum.reduce(events, graph, fn event, acc ->
        case event_to_claim(event) do
          {:ok, claim} -> Graph.put_claim(acc, claim)
          {:error, _} -> acc
        end
      end)

    # Import constraints as relations
    result =
      Enum.reduce_while(constraints, {:ok, graph_with_claims}, fn constraint, {:ok, acc} ->
        case constraint_to_relation(constraint) do
          {:ok, relation} ->
            case Graph.put_relation(acc, relation) do
              {:ok, new_graph} -> {:cont, {:ok, new_graph}}
              {:error, _reason} -> {:cont, {:ok, acc}}
            end

          {:error, _} ->
            {:cont, {:ok, acc}}
        end
      end)

    result
  end

  @doc """
  Generates a DIL-compatible verification report.

  ## Examples

      iex> findings = PrismaticDeduction.Findings.empty()
      iex> report = PrismaticDeduction.DIL.Adapter.generate_verification_report(findings)
      iex> Map.has_key?(report, :summary)
      true
  """
  @spec generate_verification_report(Findings.t(), keyword()) :: map()
  def generate_verification_report(%Findings{} = findings, opts \\ []) do
    report_id = Keyword.get(opts, :report_id, generate_uuid())
    session_id = Keyword.get(opts, :session_id, "deduction_session")

    %{
      report_id: report_id,
      session_id: session_id,
      generated_at: DateTime.utc_now(),
      summary: %{
        status: determine_overall_status(findings),
        total_issues: Findings.total_count(findings),
        critical_issues: count_critical_issues(findings),
        max_severity: Findings.max_severity(findings)
      },
      contradictions:
        Enum.map(findings.contradictions, fn c ->
          %{
            id: c.source_id <> "_" <> c.target_id,
            type: c.type,
            severity: c.severity,
            rule: c.rule,
            description: c.reason,
            dil_integration: c.meta[:dil_integration_hook] || false
          }
        end),
      missing_requirements:
        Enum.map(findings.missing_requirements, fn m ->
          %{
            id: m.source_id <> "_" <> m.missing_id,
            type: m.type,
            severity: m.severity,
            rule: m.rule,
            description: m.reason
          }
        end),
      recommendations: generate_recommendations(findings),
      metadata: %{
        source: "prismatic_deduction",
        version: "1.0.0",
        lean_proofs_available: Enum.any?(findings.contradictions, & &1.meta[:lean_proof_hook])
      }
    }
  end

  @doc """
  Validates DIL data format.

  ## Examples

      iex> PrismaticDeduction.DIL.Adapter.validate_dil_format(%{events: [], constraints: []})
      {:ok, :valid}

      iex> PrismaticDeduction.DIL.Adapter.validate_dil_format(%{})
      {:ok, :valid}
  """
  @spec validate_dil_format(map()) :: {:ok, :valid} | {:error, term()}
  def validate_dil_format(%{} = data) do
    events = Map.get(data, :events, [])
    constraints = Map.get(data, :constraints, [])

    cond do
      not is_list(events) ->
        {:error, :events_must_be_list}

      not is_list(constraints) ->
        {:error, :constraints_must_be_list}

      true ->
        {:ok, :valid}
    end
  end

  def validate_dil_format(_), do: {:error, :invalid_format}

  # Private helpers

  @spec contradiction_to_decision_event(map(), String.t()) :: dil_decision_event()
  defp contradiction_to_decision_event(contradiction, namespace) do
    %{
      event_id: generate_id(namespace, "event_#{contradiction.source_id}"),
      event_type: :contradiction_detected,
      timestamp: DateTime.utc_now(),
      context: %{
        source_claim: contradiction.source_id,
        target_claim: contradiction.target_id,
        conflict_claim: Map.get(contradiction, :conflict_id),
        rule_applied: contradiction.rule
      },
      constraints: [
        %{
          constraint_type: :no_contradiction,
          expression: "NOT (#{contradiction.source_id} AND #{contradiction.target_id})",
          status: :violated
        }
      ],
      verification_status: :failed,
      severity: contradiction.severity,
      metadata: contradiction.meta
    }
  end

  @spec gap_to_constraint(map(), String.t()) :: dil_constraint()
  defp gap_to_constraint(gap, namespace) do
    %{
      constraint_id: generate_id(namespace, "constraint_#{gap.source_id}"),
      constraint_type: gap_type_to_constraint_type(gap.type),
      expression: "EXISTS(#{gap.missing_id}) WHEN #{gap.source_id}",
      severity: severity_to_level(gap.severity),
      metadata: %{
        source_claim: gap.source_id,
        missing_claim: gap.missing_id,
        rule_applied: gap.rule,
        growth_hint: gap.meta[:mycelial_growth_hint] || false
      }
    }
  end

  @spec determine_overall_status(Findings.t()) :: atom()
  defp determine_overall_status(%Findings{} = findings) do
    cond do
      Enum.any?(findings.contradictions, &(&1.severity >= 0.8)) -> :critical
      length(findings.contradictions) > 0 -> :failed
      length(findings.missing_requirements) > 0 -> :warning
      length(findings.implied_missing) > 0 -> :info
      true -> :passed
    end
  end

  @spec extract_violations(Findings.t()) :: [map()]
  defp extract_violations(%Findings{} = findings) do
    contradiction_violations =
      Enum.map(findings.contradictions, fn c ->
        %{
          type: :contradiction,
          severity: c.severity,
          source: c.source_id,
          target: c.target_id,
          rule: c.rule
        }
      end)

    requirement_violations =
      Enum.map(findings.missing_requirements, fn m ->
        %{
          type: :missing_requirement,
          severity: m.severity,
          source: m.source_id,
          missing: m.missing_id,
          rule: m.rule
        }
      end)

    contradiction_violations ++ requirement_violations
  end

  @spec count_critical_issues(Findings.t()) :: non_neg_integer()
  defp count_critical_issues(%Findings{} = findings) do
    Enum.count(findings.contradictions, &(&1.severity >= 0.8)) +
      Enum.count(findings.missing_requirements, &(&1.severity >= 0.8))
  end

  @spec generate_recommendations(Findings.t()) :: [String.t()]
  defp generate_recommendations(%Findings{} = findings) do
    recommendations = []

    recommendations =
      if length(findings.contradictions) > 0 do
        ["Review and resolve logical contradictions in the knowledge base" | recommendations]
      else
        recommendations
      end

    recommendations =
      if length(findings.missing_requirements) > 0 do
        ["Add missing required claims to complete the reasoning chain" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(findings.contradictions, & &1.meta[:lean_proof_hook]) do
        ["Generate Lean4 proofs for formal verification of contradictions" | recommendations]
      else
        recommendations
      end

    recommendations
  end

  @spec constraint_type_to_relation_type(atom()) :: atom()
  defp constraint_type_to_relation_type(:requires), do: :requires
  defp constraint_type_to_relation_type(:implies), do: :implies
  defp constraint_type_to_relation_type(:contradicts), do: :contradicts
  defp constraint_type_to_relation_type(:supports), do: :supports
  defp constraint_type_to_relation_type(_), do: :requires

  @spec gap_type_to_constraint_type(atom()) :: atom()
  defp gap_type_to_constraint_type(:missing_requirement), do: :existence_required
  defp gap_type_to_constraint_type(:implied_missing), do: :existence_implied
  defp gap_type_to_constraint_type(_), do: :unknown

  @spec severity_to_level(float()) :: atom()
  defp severity_to_level(severity) when severity >= 0.8, do: :critical
  defp severity_to_level(severity) when severity >= 0.5, do: :high
  defp severity_to_level(severity) when severity >= 0.3, do: :medium
  defp severity_to_level(_), do: :low

  @spec generate_id(String.t(), String.t()) :: String.t()
  defp generate_id(namespace, prefix) do
    "#{namespace}_#{prefix}_#{:erlang.unique_integer([:positive])}"
  end

  @spec generate_uuid() :: String.t()
  defp generate_uuid do
    :crypto.strong_rand_bytes(16)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 32)
  end

  @spec hash_findings(Findings.t()) :: String.t()
  defp hash_findings(%Findings{} = findings) do
    data =
      :erlang.term_to_binary(%{
        contradictions: length(findings.contradictions),
        missing_requirements: length(findings.missing_requirements),
        implied_missing: length(findings.implied_missing)
      })

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end
end
