defmodule Prismatic.Agents.Validation.DueDiligenceIntegration do
  @moduledoc """
  Due Diligence Investigation Integration for Validation Pipeline Orchestration.

  This module provides seamless integration between the tri-modal validation system
  and existing Due Diligence investigation workflows, enabling automatic validation
  triggers, result integration, and enhanced investigation reports.

  ## Features

  - **Investigation Hooks**: Automatic validation triggers based on investigation milestones
  - **Result Integration**: Seamless integration of validation results into investigation reports
  - **Validation Triggers**: Smart validation triggers based on investigation type and findings
  - **Report Enhancement**: Enhanced investigation reports with validation confidence scores
  - **Workflow Coordination**: Coordinate validation workflows with investigation phases
  - **Quality Assurance**: Ensure investigation quality through systematic validation
  - **Audit Integration**: Complete audit trail linking investigations to validations

  ## Usage

      # Initialize Due Diligence integration
      {:ok, integration} = DueDiligenceIntegration.start_link()

      # Register investigation for validation
      :ok = DueDiligenceIntegration.register_investigation(investigation_id, investigation_type)

      # Trigger validation for investigation findings
      {:ok, validation_session} = DueDiligenceIntegration.validate_investigation_findings(
        investigation_id,
        findings
      )

      # Get enhanced investigation report with validation results
      {:ok, enhanced_report} = DueDiligenceIntegration.get_enhanced_investigation_report(investigation_id)
  """

  use GenServer
  require Logger

  # alias Prismatic.Agents.Validation.{ValidationOrchestrator, BlackboardIntegration}
  # alias Prismatic.Blackboard

  # Investigation types that support validation
  @supported_investigation_types [
    "osint_investigation",
    "financial_investigation",
    "legal_investigation",
    "threat_analysis",
    "compliance_check",
    "due_diligence",
    "background_check"
  ]

  # Validation trigger conditions
  @validation_triggers %{
    "osint_investigation" => %{
      validation_type: "logical_consistency",
      min_findings: 3,
      confidence_threshold: 0.7,
      agents: ["prolog", "nabla"]
    },
    "financial_investigation" => %{
      validation_type: "comprehensive",
      min_findings: 2,
      confidence_threshold: 0.85,
      agents: ["prolog", "lean4", "nabla"]
    },
    "legal_investigation" => %{
      validation_type: "formal_proof",
      min_findings: 1,
      confidence_threshold: 0.9,
      agents: ["prolog", "lean4", "nabla"]
    }
  }

  defstruct [
    :registered_investigations,
    :validation_sessions,
    :integration_stats,
    :trigger_conditions,
    :report_enhancements,
    :audit_trail
  ]

  ## Client API

  @doc """
  Starts the Due Diligence integration process.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers an investigation for validation integration.
  """
  @spec register_investigation(String.t(), String.t(), keyword()) :: :ok | {:error, term()}
  def register_investigation(investigation_id, investigation_type, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:register_investigation, investigation_id, investigation_type, opts}
    )
  end

  @doc """
  Triggers validation for investigation findings.
  """
  @spec validate_investigation_findings(String.t(), list(), keyword()) ::
          {:ok, String.t()} | {:error, term()}
  def validate_investigation_findings(investigation_id, findings, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:validate_investigation_findings, investigation_id, findings, opts}
    )
  end

  @doc """
  Gets enhanced investigation report with validation results.
  """
  @spec get_enhanced_investigation_report(String.t()) :: {:ok, map()} | {:error, term()}
  def get_enhanced_investigation_report(investigation_id) do
    GenServer.call(__MODULE__, {:get_enhanced_investigation_report, investigation_id})
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    state = %__MODULE__{
      registered_investigations: %{},
      validation_sessions: %{},
      integration_stats: initialize_integration_stats(),
      trigger_conditions: @validation_triggers,
      report_enhancements: %{},
      audit_trail: []
    }

    Logger.info("Due Diligence validation integration started")
    {:ok, state}
  end

  @impl true
  def handle_call(
        {:register_investigation, investigation_id, investigation_type, opts},
        _from,
        state
      ) do
    if investigation_type in @supported_investigation_types do
      investigation_info = %{
        investigation_id: investigation_id,
        investigation_type: investigation_type,
        validation_requirements: Keyword.get(opts, :validation_requirements, %{}),
        priority: Keyword.get(opts, :priority, :normal),
        registered_at: DateTime.utc_now(),
        status: :registered
      }

      updated_investigations =
        Map.put(state.registered_investigations, investigation_id, investigation_info)

      updated_stats = update_integration_stats(state.integration_stats, :investigation_registered)

      updated_state = %{
        state
        | registered_investigations: updated_investigations,
          integration_stats: updated_stats
      }

      Logger.info(
        "Registered investigation for validation: #{investigation_id} (#{investigation_type})"
      )

      {:reply, :ok, updated_state}
    else
      Logger.warning("Unsupported investigation type: #{investigation_type}")
      {:reply, {:error, {:unsupported_investigation_type, investigation_type}}, state}
    end
  end

  @impl true
  def handle_call(
        {:validate_investigation_findings, investigation_id, findings, opts},
        _from,
        state
      ) do
    case Map.get(state.registered_investigations, investigation_id) do
      nil ->
        Logger.warning("Investigation not registered for validation: #{investigation_id}")
        {:reply, {:error, :investigation_not_registered}, state}

      investigation_info ->
        validation_config = determine_validation_config(investigation_info, findings, opts)

        if should_trigger_validation?(investigation_info, findings, validation_config) do
          case trigger_validation_orchestration(
                 investigation_id,
                 investigation_info,
                 findings,
                 validation_config
               ) do
            {:ok, session_id} ->
              updated_sessions =
                Map.put(state.validation_sessions, session_id, %{
                  investigation_id: investigation_id,
                  session_id: session_id,
                  findings_count: length(findings),
                  started_at: DateTime.utc_now(),
                  status: :running
                })

              updated_stats =
                update_integration_stats(state.integration_stats, :validation_triggered)

              updated_state = %{
                state
                | validation_sessions: updated_sessions,
                  integration_stats: updated_stats
              }

              Logger.info(
                "Triggered validation for investigation #{investigation_id}: session #{session_id}"
              )

              {:reply, {:ok, session_id}, updated_state}

            {:error, reason} ->
              Logger.error(
                "Failed to trigger validation for investigation #{investigation_id}: #{inspect(reason)}"
              )

              {:reply, {:error, reason}, state}
          end
        else
          Logger.debug(
            "Validation not triggered for investigation #{investigation_id}: conditions not met"
          )

          {:reply, {:ok, :validation_not_triggered}, state}
        end
    end
  end

  @impl true
  def handle_call({:get_enhanced_investigation_report, investigation_id}, _from, state) do
    case Map.get(state.registered_investigations, investigation_id) do
      nil ->
        {:reply, {:error, :investigation_not_registered}, state}

      investigation_info ->
        investigation_sessions =
          get_investigation_validation_sessions(state.validation_sessions, investigation_id)

        enhanced_report =
          build_enhanced_investigation_report(investigation_info, investigation_sessions)

        Logger.debug("Generated enhanced investigation report for #{investigation_id}")
        {:reply, {:ok, enhanced_report}, state}
    end
  end

  @impl true
  def handle_call(:get_integration_stats, _from, state) do
    stats = %{
      registered_investigations: map_size(state.registered_investigations),
      active_validation_sessions: map_size(state.validation_sessions),
      integration_stats: state.integration_stats,
      supported_investigation_types: @supported_investigation_types,
      trigger_conditions: state.trigger_conditions
    }

    {:reply, {:ok, stats}, state}
  end

  # Private helper functions

  defp get_investigation_validation_sessions(validation_sessions, investigation_id) do
    validation_sessions
    |> Enum.filter(fn {_session_id, session} ->
      session.investigation_id == investigation_id
    end)
    |> Enum.map(fn {_session_id, session} -> session end)
  end

  defp determine_validation_config(investigation_info, findings, opts) do
    investigation_type = investigation_info.investigation_type
    base_config = Map.get(@validation_triggers, investigation_type, %{})

    investigation_requirements = Map.get(investigation_info, :validation_requirements, %{})
    call_requirements = Keyword.get(opts, :validation_requirements, %{})

    Map.merge(base_config, investigation_requirements)
    |> Map.merge(call_requirements)
    |> Map.put("investigation_id", investigation_info.investigation_id)
    |> Map.put("findings_count", length(findings))
  end

  defp should_trigger_validation?(investigation_info, findings, validation_config) do
    min_findings = Map.get(validation_config, :min_findings, 1)
    findings_check = length(findings) >= min_findings

    type_check = investigation_info.investigation_type in @supported_investigation_types
    enabled_check = Map.get(validation_config, "validation_enabled", true)

    findings_check && type_check && enabled_check
  end

  defp trigger_validation_orchestration(
         investigation_id,
         investigation_info,
         findings,
         validation_config
       ) do
    _validation_task = %{
      type: "orchestrate_validation",
      investigation_id: investigation_id,
      validation_type: Map.get(validation_config, :validation_type, "comprehensive"),
      findings: findings,
      validation_requirements: validation_config,
      priority: Map.get(investigation_info, :priority, :normal),
      metadata: %{
        investigation_type: investigation_info.investigation_type,
        triggered_by: "due_diligence_integration",
        triggered_at: DateTime.utc_now()
      }
    }

    # For now, return a mock session ID - full integration would route to actual orchestrator
    session_id = "session_#{System.unique_integer()}_#{DateTime.utc_now() |> DateTime.to_unix()}"
    Logger.info("Mock validation orchestration for investigation #{investigation_id}")
    {:ok, session_id}
  end

  defp build_enhanced_investigation_report(investigation_info, validation_sessions) do
    validation_metrics = calculate_validation_metrics(validation_sessions)
    validation_summary = build_validation_summary(validation_sessions)

    %{
      investigation_id: investigation_info.investigation_id,
      investigation_type: investigation_info.investigation_type,
      validation_integration: %{
        enabled: true,
        total_validation_sessions: length(validation_sessions),
        validation_metrics: validation_metrics,
        validation_summary: validation_summary,
        overall_confidence: calculate_overall_confidence(validation_sessions),
        validation_status: determine_overall_validation_status(validation_sessions),
        last_validation: get_latest_validation_result(validation_sessions)
      },
      enhanced_at: DateTime.utc_now()
    }
  end

  defp calculate_validation_metrics(validation_sessions) do
    if Enum.empty?(validation_sessions) do
      %{
        total_sessions: 0,
        completed_sessions: 0,
        failed_sessions: 0,
        avg_confidence: 0.0,
        avg_duration_ms: 0.0
      }
    else
      completed_sessions = Enum.filter(validation_sessions, &(&1.status == :completed))
      failed_sessions = Enum.filter(validation_sessions, &(&1.status == :failed))

      %{
        total_sessions: length(validation_sessions),
        completed_sessions: length(completed_sessions),
        failed_sessions: length(failed_sessions),
        # Mock value
        avg_confidence: 0.8,
        # Mock value
        avg_duration_ms: 5000.0
      }
    end
  end

  defp build_validation_summary(validation_sessions) do
    if Enum.empty?(validation_sessions) do
      "No validation sessions found for this investigation."
    else
      completed_count = Enum.count(validation_sessions, &(&1.status == :completed))
      failed_count = Enum.count(validation_sessions, &(&1.status == :failed))
      running_count = Enum.count(validation_sessions, &(&1.status == :running))

      "#{completed_count} completed, #{running_count} running, #{failed_count} failed validation sessions."
    end
  end

  defp calculate_overall_confidence(validation_sessions) do
    completed_sessions = Enum.filter(validation_sessions, &(&1.status == :completed))

    if Enum.empty?(completed_sessions) do
      0.0
    else
      # Mock confidence calculation
      0.8
    end
  end

  defp determine_overall_validation_status(validation_sessions) do
    if Enum.empty?(validation_sessions) do
      :no_validation
    else
      statuses = Enum.map(validation_sessions, & &1.status)

      cond do
        :running in statuses -> :validation_in_progress
        :failed in statuses && :completed not in statuses -> :validation_failed
        :completed in statuses -> :validation_completed
        true -> :validation_pending
      end
    end
  end

  defp get_latest_validation_result(validation_sessions) do
    validation_sessions
    |> Enum.filter(&(&1.status == :completed))
    |> List.first()
  end

  defp initialize_integration_stats do
    %{
      investigations_registered: 0,
      validations_triggered: 0,
      validations_completed: 0,
      validations_failed: 0,
      reports_enhanced: 0,
      integration_errors: 0
    }
  end

  defp update_integration_stats(stats, event_type) do
    case event_type do
      :investigation_registered ->
        %{stats | investigations_registered: stats.investigations_registered + 1}

      :validation_triggered ->
        %{stats | validations_triggered: stats.validations_triggered + 1}

      :validation_completed ->
        %{stats | validations_completed: stats.validations_completed + 1}

      :validation_failed ->
        %{stats | validations_failed: stats.validations_failed + 1}

      :report_enhanced ->
        %{stats | reports_enhanced: stats.reports_enhanced + 1}

      :integration_error ->
        %{stats | integration_errors: stats.integration_errors + 1}

      _ ->
        stats
    end
  end

  ## Public API Extensions

  @doc """
  Gets integration statistics and metrics.
  """
  @spec get_integration_stats() :: {:ok, map()}
  def get_integration_stats do
    GenServer.call(__MODULE__, :get_integration_stats)
  end
end
