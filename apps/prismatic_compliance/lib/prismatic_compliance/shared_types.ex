defmodule PrismaticCompliance.SharedTypes do
  @moduledoc """
  Shared types and utilities used across compliance modules.

  This module defines common data structures, enums, and utility functions
  used by Monitoring, Incidents, Risk, and Compliance modules.
  """

  # Status enumerations

  @type monitoring_status :: :active | :inactive | :paused | :error | :maintenance
  @type monitoring_run_status :: :pending | :running | :success | :warning | :critical | :failed

  @type incident_status :: :draft | :open | :acknowledged | :investigating | :resolved | :closed
  @type incident_severity :: :low | :medium | :high | :critical
  @type incident_priority :: :p1 | :p2 | :p3 | :p4

  # Compatibility aliases for IncidentContext
  @type incident_state :: :open | :investigating | :resolved | :closed

  defmodule IncidentState do
    @moduledoc "Valid incident states"
    @type t :: :open | :investigating | :resolved | :closed
  end

  defmodule IncidentSeverity do
    @moduledoc "Valid incident severity levels"
    @type t :: :critical | :high | :medium | :low | :info
  end

  defmodule IncidentAction do
    @moduledoc "Represents an action taken on an incident (timeline entry)"
    @type t :: %__MODULE__{
      id: String.t(),
      action_type: :created | :state_changed | :assigned | :note_added | :resolved | :escalated,
      description: String.t(),
      performed_by: String.t(),
      performed_at: DateTime.t(),
      metadata: map()
    }

    @enforce_keys [:id, :action_type, :description, :performed_by, :performed_at]
    defstruct [:id, :action_type, :description, :performed_by, :performed_at, metadata: %{}]
  end

  defmodule Incident do
    @moduledoc "Represents a compliance monitoring incident"
    @type t :: %__MODULE__{
      id: String.t(),
      title: String.t(),
      description: String.t(),
      severity: IncidentSeverity.t(),
      source: String.t(),
      source_data: map(),
      state: IncidentState.t(),
      assignee: String.t() | nil,
      created_at: DateTime.t(),
      updated_at: DateTime.t(),
      resolved_at: DateTime.t() | nil,
      actions: [IncidentAction.t()]
    }

    @enforce_keys [:id, :title, :severity, :source, :state, :created_at, :updated_at]
    defstruct [
      :id, :title, :description, :severity, :source, :source_data, :state,
      :assignee, :created_at, :updated_at, :resolved_at, actions: []
    ]
  end

  @type risk_status :: :draft | :identified | :assessed | :mitigating | :monitored | :closed | :accepted
  @type risk_level :: :very_low | :low | :medium | :high | :very_high | :extreme
  @type risk_category :: :operational | :financial | :reputational | :legal | :regulatory | :strategic | :technical

  defmodule RiskAssessment do
    @moduledoc "Represents a risk assessment with impact, likelihood, and score"
    @type t :: %__MODULE__{
      impact: float(),
      likelihood: float(),
      risk_score: float(),
      risk_level: :very_low | :low | :medium | :high | :very_high | :extreme,
      assessed_by: String.t(),
      assessed_at: DateTime.t(),
      methodology: String.t(),
      confidence: float(),
      notes: String.t() | nil
    }

    @enforce_keys [:impact, :likelihood, :risk_score, :risk_level, :assessed_by, :assessed_at, :methodology, :confidence]
    defstruct [
      :impact, :likelihood, :risk_score, :risk_level, :assessed_by, :assessed_at, :methodology, :confidence, :notes
    ]
  end

  defmodule RiskItem do
    @moduledoc "Represents a compliance risk item with full lifecycle management"
    @type t :: %__MODULE__{
      id: String.t(),
      title: String.t(),
      description: String.t(),
      category: :operational | :financial | :reputational | :legal | :regulatory | :strategic | :technical,
      source: String.t(),
      source_data: map(),
      status: :draft | :identified | :assessed | :mitigating | :monitored | :closed | :accepted,
      current_assessment: RiskAssessment.t(),
      assessment_history: [RiskAssessment.t()],
      assignee: String.t() | nil,
      created_at: DateTime.t(),
      updated_at: DateTime.t(),
      closed_at: DateTime.t() | nil,
      mitigation_actions: [map()],
      status_transitions: [StatusTransition.t()],
      regulatory_context: RegulatoryContext.t() | nil
    }

    @enforce_keys [:id, :title, :category, :source, :status, :current_assessment, :created_at, :updated_at]
    defstruct [
      :id, :title, :description, :category, :source, :source_data, :status,
      :current_assessment, :assessment_history, :assignee, :created_at, :updated_at, :closed_at,
      :mitigation_actions, :status_transitions, :regulatory_context
    ]
  end

  @type compliance_status :: :compliant | :non_compliant | :partial | :not_applicable | :pending_review
  @type control_status :: :implemented | :partially_implemented | :not_implemented | :not_applicable
  @type finding_severity :: :low | :medium | :high | :critical

  defmodule ComplianceFinding do
    @moduledoc "Represents a compliance finding for a specific requirement"
    @type t :: %__MODULE__{
      id: String.t(),
      framework_id: atom(),
      requirement_id: String.t(),
      control_ids: [String.t()],
      status: :compliant | :non_compliant | :partial | :not_applicable | :pending_review,
      severity: :low | :medium | :high | :critical,
      confidence: float(),
      evidence_count: integer(),
      supporting_evidence: [map()],
      gaps: [String.t()],
      recommendations: [String.t()],
      assessed_by: String.t(),
      assessed_at: DateTime.t(),
      next_review_at: DateTime.t() | nil,
      metadata: map()
    }

    @enforce_keys [:id, :framework_id, :requirement_id, :status, :assessed_by, :assessed_at]
    defstruct [
      :id, :framework_id, :requirement_id, :control_ids, :status, :severity, :confidence,
      :evidence_count, :supporting_evidence, :gaps, :recommendations, :assessed_by,
      :assessed_at, :next_review_at, :metadata
    ]
  end

  defmodule ComplianceAssessment do
    @moduledoc "Represents a complete framework assessment"
    @type t :: %__MODULE__{
      id: String.t(),
      framework_id: atom(),
      investigation_id: String.t() | nil,
      status: :draft | :in_progress | :completed | :approved | :rejected,
      overall_score: float(),
      compliance_score: float(),
      risk_score: float(),
      findings: [ComplianceFinding.t()],
      summary: map(),
      assessor: String.t(),
      reviewer: String.t() | nil,
      created_at: DateTime.t(),
      updated_at: DateTime.t(),
      completed_at: DateTime.t() | nil,
      approved_at: DateTime.t() | nil,
      regulatory_context: RegulatoryContext.t() | nil,
      metadata: map()
    }

    @enforce_keys [:id, :framework_id, :assessor, :created_at, :updated_at]
    defstruct [
      :id, :framework_id, :investigation_id, :status, :overall_score, :compliance_score,
      :risk_score, :findings, :summary, :assessor, :reviewer, :created_at, :updated_at,
      :completed_at, :approved_at, :regulatory_context, :metadata
    ]
  end

  # Link types for cross-module relationships

  @type link_type :: :monitoring_to_incident | :incident_to_risk | :risk_to_incident | :compliance_to_risk |
                     :incident_to_compliance | :risk_to_compliance | :compliance_to_incident |
                     :assessment_to_risk | :finding_to_incident | :generic

  # Shared data structures

  defmodule StatusTransition do
    @moduledoc """
    Represents a status change with metadata about who, when, and why.
    Used across all modules to track state changes consistently.
    """

    @type t :: %__MODULE__{
      from_status: atom(),
      to_status: atom(),
      changed_by: String.t(),
      changed_at: DateTime.t(),
      reason: String.t() | nil,
      metadata: map()
    }

    defstruct [
      :from_status,
      :to_status,
      :changed_by,
      :changed_at,
      :reason,
      metadata: %{}
    ]
  end

  defmodule TimestampedEvent do
    @moduledoc """
    Base structure for events that occur within the compliance system.
    Used for incident events, risk events, compliance findings, etc.
    """

    @type t :: %__MODULE__{
      id: String.t(),
      type: atom(),
      description: String.t(),
      occurred_at: DateTime.t(),
      recorded_by: String.t(),
      severity: atom() | nil,
      metadata: map()
    }

    defstruct [
      :id,
      :type,
      :description,
      :occurred_at,
      :recorded_by,
      :severity,
      metadata: %{}
    ]
  end

  defmodule CrossModuleLink do
    @moduledoc """
    Represents relationships between entities across different compliance modules.
    Used to track how incidents relate to risks, how monitoring relates to incidents, etc.
    """

    @type t :: %__MODULE__{
      id: String.t(),
      source_module: atom(),
      source_id: String.t(),
      target_module: atom(),
      target_id: String.t(),
      link_type: :monitoring_to_incident | :incident_to_risk | :risk_to_incident | :compliance_to_risk |
                 :incident_to_compliance | :risk_to_compliance | :compliance_to_incident |
                 :assessment_to_risk | :finding_to_incident | :generic,
      strength: float(),
      created_at: DateTime.t(),
      created_by: String.t(),
      metadata: map()
    }

    defstruct [
      :id,
      :source_module,
      :source_id,
      :target_module,
      :target_id,
      :link_type,
      :strength,
      :created_at,
      :created_by,
      metadata: %{}
    ]
  end

  defmodule RegulatoryContext do
    @moduledoc """
    Represents regulatory compliance context that affects multiple modules.
    Used to determine reporting requirements, deadlines, and escalation paths.
    """

    @type t :: %__MODULE__{
      framework: String.t(),
      jurisdiction: String.t(),
      regulation_code: String.t(),
      reporting_required: boolean(),
      reporting_deadline: DateTime.t() | nil,
      escalation_required: boolean(),
      contact_authority: String.t() | nil,
      metadata: map()
    }

    defstruct [
      :framework,
      :jurisdiction,
      :regulation_code,
      :reporting_required,
      :reporting_deadline,
      :escalation_required,
      :contact_authority,
      metadata: %{}
    ]
  end

  # Utility functions

  @doc """
  Validates status transitions according to business rules.

  Returns {:ok, transition} if valid, {:error, reason} if invalid.
  """
  @spec validate_status_transition(atom(), atom(), atom(), map()) ::
          {:ok, StatusTransition.t()} | {:error, String.t()}
  def validate_status_transition(from_status, to_status, entity_type, opts \\ %{}) do
    valid_transitions = get_valid_transitions(entity_type)

    if {from_status, to_status} in valid_transitions do
      transition = %StatusTransition{
        from_status: from_status,
        to_status: to_status,
        changed_by: Map.get(opts, :changed_by, "system"),
        changed_at: Map.get(opts, :changed_at, DateTime.utc_now()),
        reason: Map.get(opts, :reason),
        metadata: Map.get(opts, :metadata, %{})
      }

      {:ok, transition}
    else
      {:error, "Invalid transition from #{from_status} to #{to_status} for #{entity_type}"}
    end
  end

  @doc """
  Creates a timestamped event with automatic ID generation and validation.
  """
  @spec create_timestamped_event(atom(), String.t(), map()) ::
          {:ok, TimestampedEvent.t()} | {:error, String.t()}
  def create_timestamped_event(event_type, description, opts \\ %{}) do
    if String.length(description) < 5 do
      {:error, "Event description must be at least 5 characters"}
    else
      event = %TimestampedEvent{
        id: Map.get(opts, :id, generate_event_id()),
        type: event_type,
        description: description,
        occurred_at: Map.get(opts, :occurred_at, DateTime.utc_now()),
        recorded_by: Map.get(opts, :recorded_by, "system"),
        severity: Map.get(opts, :severity),
        metadata: Map.get(opts, :metadata, %{})
      }

      {:ok, event}
    end
  end

  @doc """
  Creates a cross-module link with validation.
  """
  @spec create_cross_module_link(atom(), String.t(), atom(), String.t(), link_type(), map()) ::
          {:ok, CrossModuleLink.t()} | {:error, String.t()}
  def create_cross_module_link(source_module, source_id, target_module, target_id, link_type, opts \\ %{}) do
    if source_module == target_module and source_id == target_id do
      {:error, "Cannot create self-referential link"}
    else
      link = %CrossModuleLink{
        id: Map.get(opts, :id, generate_link_id()),
        source_module: source_module,
        source_id: source_id,
        target_module: target_module,
        target_id: target_id,
        link_type: link_type,
        strength: Map.get(opts, :strength, 1.0),
        created_at: Map.get(opts, :created_at, DateTime.utc_now()),
        created_by: Map.get(opts, :created_by, "system"),
        metadata: Map.get(opts, :metadata, %{})
      }

      {:ok, link}
    end
  end

  @doc """
  Calculates risk score based on impact and likelihood.
  Standard formula: Risk = Impact × Likelihood
  """
  @spec calculate_risk_score(float(), float()) :: float()
  @doc """
  Calculates risk score given impact and given likelihood.

iex> RegulatoryContext.calculate_risk_score(arg_1, arg_1)
    result

iex> RegulatoryContext.calculate_risk_score(arg_2, arg_2)
    result

iex> RegulatoryContext.calculate_risk_score(arg_3, arg_3)
    result
  """
  def calculate_risk_score(impact, likelihood) when impact >= 0 and impact <= 1.0 and
                                                   likelihood >= 0 and likelihood <= 1.0 do
    impact * likelihood
  end

  def calculate_risk_score(_, _), do: 0.0

  @doc """
  Converts numeric risk score to risk level enum.
  """
  @spec risk_score_to_level(float()) :: risk_level()
  @doc """
  Executes risk score to level.

iex> RegulatoryContext.risk_score_to_level(arg_1)
    result

iex> RegulatoryContext.risk_score_to_level(arg_2)
    result

iex> RegulatoryContext.risk_score_to_level(arg_3)
    result
  """
  def risk_score_to_level(score) when score >= 0.9, do: :extreme
  def risk_score_to_level(score) when score >= 0.7, do: :very_high
  def risk_score_to_level(score) when score >= 0.5, do: :high
  def risk_score_to_level(score) when score >= 0.3, do: :medium
  def risk_score_to_level(score) when score >= 0.1, do: :low
  def risk_score_to_level(_), do: :very_low

  @doc """
  Determines if an entity requires regulatory reporting based on context.
  """
  @spec requires_regulatory_reporting?(atom(), atom(), map()) :: boolean()
  def requires_regulatory_reporting?(entity_type, severity_or_level, context \\ %{})

  def requires_regulatory_reporting?(:incident, severity, context) do
    high_severity_incident?(severity) or
    involves_sensitive_data?(context) or
    affects_critical_system?(context)
  end

  def requires_regulatory_reporting?(:risk, risk_level, context) do
    high_risk_level?(risk_level) or
    regulatory_category?(context) or
    external_stakeholder_impact?(context)
  end

  def requires_regulatory_reporting?(:compliance_finding, severity, context) do
    critical_finding?(severity) or
    regulatory_framework_violation?(context)
  end

  def requires_regulatory_reporting?(_, _, _), do: false

  @doc """
  Calculates reporting deadline based on entity type and regulatory context.
  """
  @spec calculate_reporting_deadline(atom(), atom(), RegulatoryContext.t()) :: DateTime.t()
  @doc """
  Calculates reporting deadline given entity type and given severity or level and given regulatory context.

iex> RegulatoryContext.calculate_reporting_deadline(arg_1, arg_1, arg_1)
    result

iex> RegulatoryContext.calculate_reporting_deadline(arg_2, arg_2, arg_2)
    result

iex> RegulatoryContext.calculate_reporting_deadline(arg_3, arg_3, arg_3)
    result
  """
  def calculate_reporting_deadline(entity_type, severity_or_level, regulatory_context)

  def calculate_reporting_deadline(:incident, :critical, _context) do
    DateTime.add(DateTime.utc_now(), 24, :hour)  # 24 hours for critical incidents
  end

  def calculate_reporting_deadline(:incident, :high, _context) do
    DateTime.add(DateTime.utc_now(), 72, :hour)  # 72 hours for high incidents
  end

  def calculate_reporting_deadline(:risk, level, _context) when level in [:extreme, :very_high] do
    DateTime.add(DateTime.utc_now(), 7, :day)    # 7 days for extreme/very high risks
  end

  def calculate_reporting_deadline(:compliance_finding, :critical, _context) do
    DateTime.add(DateTime.utc_now(), 48, :hour)  # 48 hours for critical findings
  end

  def calculate_reporting_deadline(_, _, _) do
    DateTime.add(DateTime.utc_now(), 30, :day)   # Default 30 days
  end

  # Private functions

  defp get_valid_transitions(:incident) do
    [
      {:draft, :open},
      {:open, :acknowledged},
      {:acknowledged, :investigating},
      {:investigating, :resolved},
      {:resolved, :closed},
      {:open, :closed},  # Emergency closure
      {:acknowledged, :closed},  # False alarm
      {:resolved, :investigating},  # Reopening
      {:closed, :investigating}  # Reopening from closed
    ]
  end

  defp get_valid_transitions(:risk) do
    [
      {:draft, :identified},
      {:identified, :assessed},
      {:assessed, :mitigating},
      {:mitigating, :monitored},
      {:monitored, :closed},
      {:assessed, :accepted},
      {:mitigating, :accepted},
      {:monitored, :mitigating},  # Risk reactivation
      {:accepted, :monitored}     # Risk reactivation
    ]
  end

  defp get_valid_transitions(:monitoring_check) do
    [
      {:active, :inactive},
      {:active, :paused},
      {:active, :maintenance},
      {:inactive, :active},
      {:paused, :active},
      {:maintenance, :active},
      {:error, :active}
    ]
  end

  defp get_valid_transitions(:compliance_control) do
    [
      {:not_implemented, :partially_implemented},
      {:partially_implemented, :implemented},
      {:not_implemented, :implemented},  # Direct implementation
      {:implemented, :partially_implemented},  # Degradation
      {:partially_implemented, :not_implemented},  # Failure
      {:implemented, :not_implemented}  # Complete failure
    ]
  end

  defp get_valid_transitions(_), do: []

  defp generate_event_id do
    "event_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false)
  end

  defp generate_link_id do
    "link_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false)
  end

  defp high_severity_incident?(severity) when severity in [:high, :critical], do: true
  defp high_severity_incident?(_), do: false

  defp involves_sensitive_data?(%{data_classification: classification}) when classification in [:confidential, :restricted], do: true
  defp involves_sensitive_data?(_), do: false

  defp affects_critical_system?(%{system_criticality: :critical}), do: true
  defp affects_critical_system?(_), do: false

  defp high_risk_level?(level) when level in [:extreme, :very_high], do: true
  defp high_risk_level?(_), do: false

  defp regulatory_category?(%{risk_category: category}) when category in [:regulatory, :legal], do: true
  defp regulatory_category?(_), do: false

  defp external_stakeholder_impact?(%{external_impact: true}), do: true
  defp external_stakeholder_impact?(_), do: false

  defp critical_finding?(severity) when severity in [:critical], do: true
  defp critical_finding?(_), do: false

  defp regulatory_framework_violation?(%{framework_violation: true}), do: true
  defp regulatory_framework_violation?(_), do: false
end


