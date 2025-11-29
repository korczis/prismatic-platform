defmodule PrismaticMcp.Cooperation.Templates do
  @moduledoc """
  Cooperation initialization templates and checklists for Claude agents.

  Provides standardized initialization sequences, cooperation checklists,
  and protocol templates to ensure consistent agent behavior.

  ## Templates

  1. **Orchestrator Init**: Setup for orchestrator agents
  2. **Specialist Init**: Setup for specialist agents
  3. **Auditor Init**: Setup for auditor agents
  4. **Session Checklist**: Pre-flight checks before starting cooperation
  5. **Handoff Checklist**: Steps for clean delegation
  6. **Completion Checklist**: Post-work validation

  ## Usage

      # Get orchestrator initialization template
      {:ok, template} = Templates.get_template(:orchestrator_init)

      # Generate checklist for session start
      {:ok, checklist} = Templates.generate_checklist(:session_start, session)

      # Validate checklist completion
      :ok = Templates.validate_checklist_completion(checklist)
  """

  @type template_type ::
          :orchestrator_init
          | :specialist_init
          | :auditor_init
          | :session_start
          | :handoff
          | :completion

  @doc """
  Gets a cooperation template by type.

  ## Parameters

  - `type` - Template type

  ## Returns

  - `{:ok, template}` - Template found
  - `{:error, :unknown_template}` - Template not found
  """
  @spec get_template(template_type()) :: {:ok, map()} | {:error, :unknown_template}
  def get_template(:orchestrator_init) do
    {:ok,
     %{
       role: :orchestrator,
       responsibilities: [
         "Coordinate specialists and delegate tasks",
         "Send goal envelopes with clear objectives",
         "Evaluate specialist plans before approval",
         "Pass turn to specialists via act envelopes",
         "Collect results and validate outcomes",
         "Send checkpoints to auditor for validation",
         "Escalate issues when necessary",
         "Maintain session progress tracking"
       ],
       protocol: [
         "1. Initialize cooperation session with participants",
         "2. Define task and success criteria clearly",
         "3. Send goal envelope to first specialist",
         "4. Wait for plan envelope response",
         "5. Review plan for completeness and feasibility",
         "6. Send act envelope with approval/rejection",
         "7. Await result envelope with outcome",
         "8. Send checkpoint to auditor",
         "9. Repeat for additional specialists as needed",
         "10. Complete session with final result"
       ],
       checklist: [
         {:session_initialized, "Create cooperation session"},
         {:goals_defined, "Define clear objectives and constraints"},
         {:specialists_assigned, "Assign specialists to subtasks"},
         {:turn_management, "Track whose turn it is"},
         {:results_collected, "Gather all specialist results"},
         {:quality_validated, "Auditor validates checkpoints"},
         {:session_completed, "Mark session as completed with result"}
       ],
       tools: [
         "blackboard.write_event - Track coordination progress",
         "fs.dump - Capture session state for debugging",
         "ui.note - Notify user of key milestones"
       ]
     }}
  end

  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(:specialist_init) do
    {:ok,
     %{
       role: :specialist,
       responsibilities: [
         "Receive goal envelopes from orchestrator",
         "Develop detailed execution plans",
         "Send plan envelopes for approval",
         "Execute approved tasks with precision",
         "Return result envelopes with outcomes",
         "Escalate blockers immediately",
         "Follow quality standards (zero warnings, full tests)",
         "Document work for auditor review"
       ],
       protocol: [
         "1. Wait for goal envelope from orchestrator",
         "2. Analyze objective and constraints",
         "3. Develop step-by-step execution plan",
         "4. Send plan envelope to orchestrator",
         "5. Wait for act envelope with approval",
         "6. Execute plan if approved, otherwise revise",
         "7. Track progress and handle errors",
         "8. Send result envelope with outcome and artifacts",
         "9. Provide detailed execution summary",
         "10. Be ready for follow-up work if needed"
       ],
       checklist: [
         {:goal_received, "Confirm goal envelope received"},
         {:objective_understood, "Understand objective fully"},
         {:plan_developed, "Create detailed execution plan"},
         {:plan_approved, "Wait for orchestrator approval"},
         {:execution_started, "Begin executing approved plan"},
         {:quality_verified, "Run all quality gates (compile, test, credo)"},
         {:result_sent, "Send comprehensive result envelope"},
         {:artifacts_documented, "Document files changed and outcomes"}
       ],
       tools: [
         "blackboard.write_event - Log execution progress",
         "fs.dump - Capture detailed state for debugging",
         "ui.note - Report progress to user"
       ]
     }}
  end

  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(:auditor_init) do
    {:ok,
     %{
       role: :auditor,
       responsibilities: [
         "Receive checkpoint envelopes from orchestrator",
         "Validate work quality and completeness",
         "Verify adherence to quality standards",
         "Check compilation, tests, static analysis",
         "Review code for best practices",
         "Escalate quality issues",
         "Approve checkpoints or request fixes",
         "Maintain quality metrics"
       ],
       protocol: [
         "1. Wait for checkpoint envelope from orchestrator",
         "2. Review phase artifacts and metrics",
         "3. Run quality verification (compile, test, credo)",
         "4. Check zero-warning requirement",
         "5. Validate test coverage and pass rate",
         "6. Review code quality and patterns",
         "7. Send result envelope with approval/rejection",
         "8. If rejected, provide specific fix requirements",
         "9. Track quality metrics across session",
         "10. Provide final quality report at session end"
       ],
       checklist: [
         {:checkpoint_received, "Confirm checkpoint envelope"},
         {:artifacts_reviewed, "Review all changed files"},
         {:compilation_verified, "mix compile --warnings-as-errors passed"},
         {:tests_verified, "mix test passed with full coverage"},
         {:credo_verified, "mix credo --strict passed"},
         {:quality_gates_verified, "mix quality.gates passed"},
         {:patterns_reviewed, "Code follows best practices"},
         {:approval_sent, "Send approval/rejection result"}
       ],
       tools: [
         "blackboard.write_event - Log audit results",
         "fs.dump - Capture quality metrics",
         "ui.note - Notify of quality issues"
       ]
     }}
  end

  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(:session_start) do
    {:ok,
     %{
       type: :checklist,
       phase: :session_start,
       items: [
         %{
           id: :define_task,
           description: "Clearly define task objective and success criteria",
           required: true,
           validation: :manual
         },
         %{
           id: :identify_participants,
           description: "Identify orchestrator, specialists, and auditor",
           required: true,
           validation: :manual
         },
         %{
           id: :verify_availability,
           description: "Verify all agents are available and responsive",
           required: true,
           validation: :automated
         },
         %{
           id: :initialize_session,
           description: "Create cooperation session with timeout and retry limits",
           required: true,
           validation: :automated
         },
         %{
           id: :setup_monitoring,
           description: "Subscribe to cooperation PubSub topic for events",
           required: true,
           validation: :automated
         },
         %{
           id: :verify_turn_state,
           description: "Confirm orchestrator has initial turn",
           required: true,
           validation: :automated
         }
       ]
     }}
  end

  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(:handoff) do
    {:ok,
     %{
       type: :checklist,
       phase: :handoff,
       items: [
         %{
           id: :verify_current_turn,
           description: "Confirm you have the current turn",
           required: true,
           validation: :automated
         },
         %{
           id: :prepare_envelope,
           description: "Prepare envelope with complete payload",
           required: true,
           validation: :manual
         },
         %{
           id: :validate_envelope,
           description: "Validate envelope against protocol schema",
           required: true,
           validation: :automated
         },
         %{
           id: :send_envelope,
           description: "Send envelope to target agent",
           required: true,
           validation: :automated
         },
         %{
           id: :pass_turn,
           description: "Turn automatically passes to recipient",
           required: true,
           validation: :automated
         },
         %{
           id: :log_handoff,
           description: "Log handoff to blackboard for audit trail",
           required: true,
           validation: :automated
         }
       ]
     }}
  end

  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(:completion) do
    {:ok,
     %{
       type: :checklist,
       phase: :completion,
       items: [
         %{
           id: :collect_results,
           description: "Gather all specialist results and artifacts",
           required: true,
           validation: :manual
         },
         %{
           id: :verify_objectives,
           description: "Verify all objectives met successfully",
           required: true,
           validation: :manual
         },
         %{
           id: :run_quality_gates,
           description: "Run final quality verification (compile, test, credo, quality.gates)",
           required: true,
           validation: :automated
         },
         %{
           id: :auditor_approval,
           description: "Obtain auditor approval for final checkpoint",
           required: true,
           validation: :manual
         },
         %{
           id: :generate_summary,
           description: "Generate session summary with metrics",
           required: true,
           validation: :manual
         },
         %{
           id: :complete_session,
           description: "Mark cooperation session as completed",
           required: true,
           validation: :automated
         },
         %{
           id: :cleanup_resources,
           description: "Clean up turn state and temporary resources",
           required: true,
           validation: :automated
         }
       ]
     }}
  end

  @spec get_template(term()) :: {:ok, term()} | {:error, term()}
  def get_template(_type) do
    {:error, :unknown_template}
  end

  @doc """
  Generates a checklist for a specific cooperation phase.

  ## Parameters

  - `phase` - Checklist phase
  - `context` - Additional context (e.g., session details)

  ## Returns

  - `{:ok, checklist}` - Generated checklist
  - `{:error, reason}` - Failed to generate
  """
  @spec generate_checklist(template_type(), map()) :: {:ok, map()} | {:error, term()}
  def generate_checklist(phase, context \\ %{}) do
    case get_template(phase) do
      {:ok, template} when template.type == :checklist ->
        checklist = %{
          id: generate_checklist_id(),
          phase: phase,
          session_id: Map.get(context, :session_id),
          agent_id: Map.get(context, :agent_id),
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          items:
            Enum.map(template.items, fn item ->
              Map.put(item, :completed, false)
            end),
          status: :pending
        }

        {:ok, checklist}

      {:ok, _template} ->
        {:error, :not_a_checklist}

      error ->
        error
    end
  end

  @doc """
  Marks a checklist item as completed.

  ## Parameters

  - `checklist` - Checklist map
  - `item_id` - Item identifier to mark complete

  ## Returns

  - `{:ok, updated_checklist}` - Item marked complete
  - `{:error, :item_not_found}` - Item doesn't exist
  """
  @spec complete_checklist_item(map(), atom()) :: {:ok, map()} | {:error, :item_not_found}
  def complete_checklist_item(checklist, item_id) do
    updated_items =
      Enum.map(checklist.items, fn item ->
        if item.id == item_id do
          Map.put(item, :completed, true)
        else
          item
        end
      end)

    # Check if all required items completed
    all_required_complete? =
      updated_items
      |> Enum.filter(& &1.required)
      |> Enum.all?(& &1.completed)

    status = if all_required_complete?, do: :completed, else: :pending

    updated_checklist = %{
      checklist
      | items: updated_items,
        status: status
    }

    {:ok, updated_checklist}
  end

  @doc """
  Validates that all required checklist items are completed.

  ## Parameters

  - `checklist` - Checklist to validate

  ## Returns

  - `:ok` - All required items completed
  - `{:error, incomplete_items}` - Some required items not completed
  """
  @spec validate_checklist_completion(map()) :: :ok | {:error, [atom()]}
  def validate_checklist_completion(checklist) do
    incomplete_required =
      checklist.items
      |> Enum.filter(&(&1.required and not &1.completed))
      |> Enum.map(& &1.id)

    if Enum.empty?(incomplete_required) do
      :ok
    else
      {:error, incomplete_required}
    end
  end

  @doc """
  Generates a formatted cooperation prompt for Claude agents.

  ## Parameters

  - `role` - Agent role (:orchestrator, :specialist, :auditor)
  - `session` - Session details
  - `context` - Additional context

  ## Returns

  - `{:ok, prompt}` - Formatted prompt string
  - `{:error, reason}` - Failed to generate prompt
  """
  @spec generate_cooperation_prompt(atom(), map(), map()) :: {:ok, String.t()} | {:error, term()}
  def generate_cooperation_prompt(role, session, context \\ %{}) do
    case get_template(role_to_template(role)) do
      {:ok, template} ->
        prompt = """
        # MCP Cooperation Mode: #{String.upcase(to_string(role))}

        ## Session Details
        - Session ID: #{session.id}
        - Task: #{session.task}
        - Your Role: #{role}
        - Session Timeout: #{format_duration(session.timeout)}

        ## Your Responsibilities
        #{format_list(template.responsibilities)}

        ## Protocol Steps
        #{format_numbered_list(template.protocol)}

        ## Checklist
        #{format_checklist(template.checklist)}

        ## Available Tools
        #{format_list(template.tools)}

        ## Important Reminders
        - ✅ Only send envelopes when you have the turn
        - ✅ Always validate envelopes before sending
        - ✅ Use tools for observability (blackboard, fs.dump, ui.note)
        - ✅ Follow quality standards (zero warnings, full tests)
        - ✅ Escalate blockers immediately, don't wait
        - ✅ Provide detailed results with artifacts
        - ✅ Maximum 2 retries per step before escalation

        #{format_context(context)}

        You are ready to begin cooperation. Wait for your first envelope or send your initial envelope if you have the turn.
        """

        {:ok, prompt}

      error ->
        error
    end
  end

  ## Private Functions

  defp role_to_template(:orchestrator), do: :orchestrator_init
  defp role_to_template(:specialist), do: :specialist_init
  defp role_to_template(:auditor), do: :auditor_init
  defp role_to_template(_), do: :specialist_init

  defp generate_checklist_id do
    "checklist_" <> (:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false))
  end

  defp format_duration(ms) do
    minutes = div(ms, 60_000)
    "#{minutes} minutes"
  end

  defp format_list(items) do
    items
    |> Enum.map(&"- #{&1}")
    |> Enum.join("\n")
  end

  defp format_numbered_list(items) do
    items
    |> Enum.join("\n")
  end

  defp format_checklist(items) do
    items
    |> Enum.map(fn {_key, description} -> "- [ ] #{description}" end)
    |> Enum.join("\n")
  end

  defp format_context(context) when map_size(context) == 0, do: ""

  defp format_context(context) do
    """
    ## Additional Context
    #{Jason.encode!(context, pretty: true)}
    """
  end
end
