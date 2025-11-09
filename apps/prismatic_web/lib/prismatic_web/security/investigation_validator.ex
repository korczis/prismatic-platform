defmodule PrismaticWeb.Security.InvestigationValidator do
  @moduledoc """
  ARCHER SUPREME SECURITY: Investigation Workflow Validation Module

  Provides secure investigation workflow validation to prevent atom table
  exhaustion attacks from user-controlled investigation parameters.

  ## Security Considerations

  Investigation workflows handle sensitive data and user-controlled parameters
  including phases, view modes, sort fields, and agent names. This module
  prevents atom table exhaustion by validating all inputs against strict whitelists.

  ## Usage

      iex> alias PrismaticWeb.Security.InvestigationValidator
      iex> InvestigationValidator.validate_phase("initialization")
      {:ok, :initialization}
      iex> InvestigationValidator.validate_view_mode("list")
      {:ok, :list}

  ## Telemetry

  Security violations are logged and emit telemetry events for monitoring:
  - `[:prismatic_web, :security, :investigation_validation]`
  """

  require Logger

  # Valid investigation workflow phases
  @valid_phases [
    "initialization",
    "ingest_normalization",
    "linkage_analysis",
    "anomaly_detection",
    "report_generation",
    "completed",
    "failed",
    "cancelled"
  ]

  # Valid view modes for investigation dashboards
  @valid_view_modes [
    "list",
    "grid",
    "table",
    "kanban",
    "timeline",
    "map",
    "graph",
    "details"
  ]

  # Valid sort fields for investigations
  @valid_sort_fields [
    "created_at",
    "updated_at",
    "started_at",
    "completed_at",
    "status",
    "type",
    "priority",
    "subject",
    "investigator",
    "id",
    "name",
    "title"
  ]

  # Valid investigation agent names (specialized OSINT agents)
  @valid_agent_names [
    # Core investigation agents
    "primary_identity_verification",
    "cross_border_identity",
    "social_media_network_analyst",

    # Asset discovery agents
    "real_estate_valuation",
    "cryptocurrency_asset",
    "hidden_asset_detection",
    "investment_portfolio_analyst",

    # Risk analysis agents
    "financial_forensics",
    "political_network_intelligence",
    "criminal_network_analyst",
    "geopolitical_risk_analyst",

    # Verification agents
    "biometric_verification",
    "document_authentication",

    # Business intelligence agents
    "reputation_risk",
    "corporate_governance_analyst",
    "regulatory_compliance_risk",

    # Generic agents
    "coordinator",
    "aggregator",
    "validator",
    "reporter"
  ]

  @typedoc "Valid investigation phase atoms"
  @type phase ::
          :initialization
          | :ingest_normalization
          | :linkage_analysis
          | :anomaly_detection
          | :report_generation
          | :completed
          | :failed
          | :cancelled

  @typedoc "Valid view mode atoms"
  @type view_mode :: :list | :grid | :table | :kanban | :timeline | :map | :graph | :details

  @typedoc "Valid sort field atoms"
  @type sort_field ::
          :created_at
          | :updated_at
          | :started_at
          | :completed_at
          | :status
          | :type
          | :priority
          | :subject
          | :investigator
          | :id
          | :name
          | :title

  @doc """
  Validates an investigation phase string and safely converts to atom.

  Returns `{:ok, atom}` for valid phases, `{:error, :invalid_phase}` otherwise.

  ## Examples

      iex> InvestigationValidator.validate_phase("initialization")
      {:ok, :initialization}

      iex> InvestigationValidator.validate_phase("malicious_phase")
      {:error, :invalid_phase}
  """
  @spec validate_phase(String.t()) :: {:ok, phase()} | {:error, :invalid_phase}
  def validate_phase(phase_string) when is_binary(phase_string) do
    if phase_string in @valid_phases do
      # Safe to convert - phase is whitelisted
      atom = String.to_atom(phase_string)

      # Emit success telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{phase: phase_string, result: :valid, type: :phase}
      )

      {:ok, atom}
    else
      # SECURITY VIOLATION: Log and reject unknown phases
      Logger.warning(
        "SECURITY: Invalid investigation phase validation attempted",
        phase: phase_string,
        valid_phases: @valid_phases,
        type: :phase
      )

      # Emit security violation telemetry
      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{phase: phase_string, result: :invalid, severity: :warning, type: :phase}
      )

      {:error, :invalid_phase}
    end
  end

  def validate_phase(_), do: {:error, :invalid_phase}

  @doc """
  Validates a view mode string and safely converts to atom.

  Returns `{:ok, atom}` for valid modes, `{:error, :invalid_view_mode}` otherwise.
  """
  @spec validate_view_mode(String.t()) :: {:ok, view_mode()} | {:error, :invalid_view_mode}
  def validate_view_mode(mode_string) when is_binary(mode_string) do
    if mode_string in @valid_view_modes do
      atom = String.to_atom(mode_string)

      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{view_mode: mode_string, result: :valid, type: :view_mode}
      )

      {:ok, atom}
    else
      Logger.warning(
        "SECURITY: Invalid view mode validation attempted",
        view_mode: mode_string,
        valid_modes: @valid_view_modes,
        type: :view_mode
      )

      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{view_mode: mode_string, result: :invalid, severity: :warning, type: :view_mode}
      )

      {:error, :invalid_view_mode}
    end
  end

  def validate_view_mode(_), do: {:error, :invalid_view_mode}

  @doc """
  Validates a sort field string and safely converts to atom.

  Returns `{:ok, atom}` for valid fields, `{:error, :invalid_sort_field}` otherwise.
  """
  @spec validate_sort_field(String.t()) :: {:ok, sort_field()} | {:error, :invalid_sort_field}
  def validate_sort_field(field_string) when is_binary(field_string) do
    if field_string in @valid_sort_fields do
      atom = String.to_atom(field_string)

      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{sort_field: field_string, result: :valid, type: :sort_field}
      )

      {:ok, atom}
    else
      Logger.warning(
        "SECURITY: Invalid sort field validation attempted",
        sort_field: field_string,
        valid_fields: @valid_sort_fields,
        type: :sort_field
      )

      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{sort_field: field_string, result: :invalid, severity: :warning, type: :sort_field}
      )

      {:error, :invalid_sort_field}
    end
  end

  def validate_sort_field(_), do: {:error, :invalid_sort_field}

  @doc """
  Validates an agent name string and safely converts to atom.

  Returns `{:ok, atom}` for valid agents, `{:error, :invalid_agent_name}` otherwise.
  """
  @spec validate_agent_name(String.t()) :: {:ok, atom()} | {:error, :invalid_agent_name}
  def validate_agent_name(agent_string) when is_binary(agent_string) do
    if agent_string in @valid_agent_names do
      atom = String.to_atom(agent_string)

      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{agent_name: agent_string, result: :valid, type: :agent_name}
      )

      {:ok, atom}
    else
      Logger.warning(
        "SECURITY: Invalid agent name validation attempted",
        agent_name: agent_string,
        valid_agents: @valid_agent_names,
        type: :agent_name
      )

      :telemetry.execute(
        [:prismatic_web, :security, :investigation_validation],
        %{count: 1},
        %{agent_name: agent_string, result: :invalid, severity: :warning, type: :agent_name}
      )

      {:error, :invalid_agent_name}
    end
  end

  def validate_agent_name(_), do: {:error, :invalid_agent_name}

  @doc """
  Returns the list of valid investigation phases.
  """
  @spec valid_phases() :: [String.t()]
  def valid_phases, do: @valid_phases

  @doc """
  Returns the list of valid view modes.
  """
  @spec valid_view_modes() :: [String.t()]
  def valid_view_modes, do: @valid_view_modes

  @doc """
  Returns the list of valid sort fields.
  """
  @spec valid_sort_fields() :: [String.t()]
  def valid_sort_fields, do: @valid_sort_fields

  @doc """
  Returns the list of valid agent names.
  """
  @spec valid_agent_names() :: [String.t()]
  def valid_agent_names, do: @valid_agent_names

  @doc """
  Validates a view mode with fallback to default.
  """
  @spec validate_view_mode_with_fallback(String.t(), view_mode()) :: view_mode()
  def validate_view_mode_with_fallback(mode_string, default_mode) when is_binary(mode_string) and is_atom(default_mode) do
    case validate_view_mode(mode_string) do
      {:ok, mode_atom} -> mode_atom
      {:error, :invalid_view_mode} -> default_mode
    end
  end

  def validate_view_mode_with_fallback(_, default_mode) when is_atom(default_mode), do: default_mode

  @doc """
  Validates a sort field with fallback to default.
  """
  @spec validate_sort_field_with_fallback(String.t(), sort_field()) :: sort_field()
  def validate_sort_field_with_fallback(field_string, default_field)
      when is_binary(field_string) and is_atom(default_field) do
    case validate_sort_field(field_string) do
      {:ok, field_atom} -> field_atom
      {:error, :invalid_sort_field} -> default_field
    end
  end

  def validate_sort_field_with_fallback(_, default_field) when is_atom(default_field), do: default_field
end
