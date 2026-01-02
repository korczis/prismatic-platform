defmodule PrismaticCompliance.RiskContext do
  @moduledoc """
  Risk Register GenServer for compliance risk lifecycle management.

  Manages risks through complete lifecycle: draft → identified → assessed →
  mitigating → monitored → closed. Integrates with IncidentContext for
  cross-module relationship tracking.
  """

  use GenServer
  require Logger

  alias PrismaticCompliance.SharedTypes.{
    RiskItem, RiskAssessment, StatusTransition, CrossModuleLink
  }

  @type risk_id :: String.t()
  @type server :: pid() | atom()

  # Client API

  @doc """
  Starts the RiskContext GenServer.

  ## Options
    * `:name` - The name to register the server under
    * `:max_risks` - Maximum number of risks to keep in memory (default: 2000)
    * `:auto_cleanup_days` - Days after which closed risks are archived (default: 90)
    * `:risk_scoring_enabled` - Enable automatic risk scoring (default: true)
  """
  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> PrismaticCompliance.RiskContext.start_link(arg_1)
    result

iex> PrismaticCompliance.RiskContext.start_link(arg_2)
    result

iex> PrismaticCompliance.RiskContext.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc "Creates a new risk with the given attributes."
  @spec create_risk(server, map()) :: {:ok, RiskItem.t()} | {:error, term()}
  @doc """
  Creates risk given server and given attrs.

iex> PrismaticCompliance.RiskContext.create_risk(arg_1, %{})
    {:ok, struct}

iex> PrismaticCompliance.RiskContext.create_risk(arg_2, %{})
    {:ok, struct}

iex> PrismaticCompliance.RiskContext.create_risk(arg_3, %{})
    {:ok, struct}
  """
  def create_risk(server, attrs) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:create_risk, attrs}, 10_000)
  end

  @doc "Retrieves a risk by ID."
  @spec get_risk(server, risk_id) :: {:ok, RiskItem.t()} | {:error, :not_found}
  @doc """
  Gets risk given server and given risk id.

iex> PrismaticCompliance.RiskContext.get_risk(arg_1, "id_1")
    {:ok, result}

iex> PrismaticCompliance.RiskContext.get_risk(arg_2, "id_2")
    {:ok, result}

iex> PrismaticCompliance.RiskContext.get_risk(arg_3, "id_3")
    {:ok, result}
  """
  def get_risk(server, risk_id) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:get_risk, risk_id}, 5_000)
  end

  @doc "Updates a risk's status and adds a status transition."
  @spec update_risk_status(server, risk_id, atom(), map()) :: {:ok, RiskItem.t()} | {:error, term()}
  @doc """
  Updates risk status given server and given risk id and given new status and given transition opts.

iex> PrismaticCompliance.RiskContext.update_risk_status(arg_1, "id_1", arg_1, [])
    {:ok, updated}

iex> PrismaticCompliance.RiskContext.update_risk_status(arg_2, "id_2", arg_2, [])
    {:ok, updated}

iex> PrismaticCompliance.RiskContext.update_risk_status(arg_3, "id_3", arg_3, [])
    {:ok, updated}
  """
  def update_risk_status(server, risk_id, new_status, transition_opts) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:update_risk_status, risk_id, new_status, transition_opts}, 10_000)
  end

  @doc "Updates a risk's assessment with new impact/likelihood scores."
  @spec assess_risk(server, risk_id, map()) :: {:ok, RiskItem.t()} | {:error, term()}
  @doc """
  Executes assess risk.

iex> PrismaticCompliance.RiskContext.assess_risk(arg_1, "id_1", %{})
    result

iex> PrismaticCompliance.RiskContext.assess_risk(arg_2, "id_2", %{})
    result

iex> PrismaticCompliance.RiskContext.assess_risk(arg_3, "id_3", %{})
    result
  """
  def assess_risk(server, risk_id, assessment_attrs) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:assess_risk, risk_id, assessment_attrs}, 10_000)
  end

  @doc "Lists risks with optional filtering."
  @spec list_risks(server, keyword()) :: {:ok, [RiskItem.t()]} | {:error, term()}
  @doc """
  Lists risks given server.

iex> PrismaticCompliance.RiskContext.list_risks(arg_1, arg_1)
    [...]

iex> PrismaticCompliance.RiskContext.list_risks(arg_2, arg_2)
    [...]

iex> PrismaticCompliance.RiskContext.list_risks(arg_3, arg_3)
    [...]
  """
  def list_risks(server, opts \\ []) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:list_risks, opts}, 10_000)
  end

  @doc "Assigns a risk to a user."
  @spec assign_risk(server, risk_id, String.t()) :: {:ok, RiskItem.t()} | {:error, term()}
  @doc """
  Executes assign risk.

iex> PrismaticCompliance.RiskContext.assign_risk(arg_1, "id_1", arg_1)
    result

iex> PrismaticCompliance.RiskContext.assign_risk(arg_2, "id_2", arg_2)
    result

iex> PrismaticCompliance.RiskContext.assign_risk(arg_3, "id_3", arg_3)
    result
  """
  def assign_risk(server, risk_id, assignee) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:assign_risk, risk_id, assignee}, 5_000)
  end

  @doc "Links a risk to an incident."
  @spec link_to_incident(server, risk_id, String.t(), map()) :: {:ok, RiskItem.t()} | {:error, term()}
  @doc """
  Executes link to incident.

iex> PrismaticCompliance.RiskContext.link_to_incident(arg_1, "id_1", "id_1", arg_1)
    result

iex> PrismaticCompliance.RiskContext.link_to_incident(arg_2, "id_2", "id_2", arg_2)
    result

iex> PrismaticCompliance.RiskContext.link_to_incident(arg_3, "id_3", "id_3", arg_3)
    result
  """
  def link_to_incident(server, risk_id, incident_id, link_opts \\ %{}) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:link_to_incident, risk_id, incident_id, link_opts}, 5_000)
  end

  @doc "Adds mitigation action to a risk."
  @spec add_mitigation_action(server, risk_id, map()) :: {:ok, RiskItem.t()} | {:error, term()}
  @doc """
  Adds mitigation action given server and given risk id and given action attrs.

iex> PrismaticCompliance.RiskContext.add_mitigation_action(arg_1, "id_1", %{})
    result

iex> PrismaticCompliance.RiskContext.add_mitigation_action(arg_2, "id_2", %{})
    result

iex> PrismaticCompliance.RiskContext.add_mitigation_action(arg_3, "id_3", %{})
    result
  """
  def add_mitigation_action(server, risk_id, action_attrs) when is_pid(server) or is_atom(server) do
    GenServer.call(server, {:add_mitigation_action, risk_id, action_attrs}, 5_000)
  end

  @doc "Archives old closed risks."
  @spec cleanup_risks(server) :: {:ok, {integer(), integer()}} | {:error, term()}
  @doc """
  Executes cleanup risks.

iex> PrismaticCompliance.RiskContext.cleanup_risks(arg_1)
    result

iex> PrismaticCompliance.RiskContext.cleanup_risks(arg_2)
    result

iex> PrismaticCompliance.RiskContext.cleanup_risks(arg_3)
    result
  """
  def cleanup_risks(server) when is_pid(server) or is_atom(server) do
    GenServer.call(server, :cleanup_risks, 15_000)
  end

  @doc "Gets risk statistics and summary."
  @spec get_risk_statistics(server) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets risk statistics given server.

iex> PrismaticCompliance.RiskContext.get_risk_statistics(arg_1)
    {:ok, result}

iex> PrismaticCompliance.RiskContext.get_risk_statistics(arg_2)
    {:ok, result}

iex> PrismaticCompliance.RiskContext.get_risk_statistics(arg_3)
    {:ok, result}
  """
  def get_risk_statistics(server) when is_pid(server) or is_atom(server) do
    GenServer.call(server, :get_risk_statistics, 5_000)
  end

  # GenServer callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

iex> PrismaticCompliance.RiskContext.init([])
    result

iex> PrismaticCompliance.RiskContext.init([])
    result

iex> PrismaticCompliance.RiskContext.init([])
    result
  """
  def init(opts) do
    state = %{
      risks: %{},
      risk_counter: 0,
      max_risks: Keyword.get(opts, :max_risks, 2000),
      auto_cleanup_days: Keyword.get(opts, :auto_cleanup_days, 90),
      risk_scoring_enabled: Keyword.get(opts, :risk_scoring_enabled, true),
      cross_module_links: %{}
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("RiskContext started with max_risks: #{state.max_risks}")
    {:ok, state}
  end

  @impl true
  def handle_call({:create_risk, attrs}, _from, state) do
    try do
      risk_id = generate_risk_id(state.risk_counter)
      now = DateTime.utc_now()

      # Calculate risk score if enabled
      {impact, likelihood, risk_score} = if state.risk_scoring_enabled do
        impact = Map.get(attrs, :impact, 0.5)
        likelihood = Map.get(attrs, :likelihood, 0.5)
        score = calculate_risk_score(impact, likelihood)
        {impact, likelihood, score}
      else
        {Map.get(attrs, :impact, 0.5), Map.get(attrs, :likelihood, 0.5), 0.0}
      end

      # Create assessment
      assessment = %RiskAssessment{
        impact: impact,
        likelihood: likelihood,
        risk_score: risk_score,
        risk_level: risk_score_to_level(risk_score),
        assessed_by: Map.get(attrs, :assessed_by, "system"),
        assessed_at: now,
        methodology: Map.get(attrs, :methodology, "manual"),
        confidence: Map.get(attrs, :confidence, 0.8)
      }

      # Create initial status transition
      initial_transition = create_status_transition(:draft, :identified, %{
        changed_by: Map.get(attrs, :created_by, "system"),
        changed_at: now,
        reason: "Risk creation"
      })

      # Create risk item
      risk = %RiskItem{
        id: risk_id,
        title: Map.get(attrs, :title, "Untitled Risk"),
        description: Map.get(attrs, :description, ""),
        category: Map.get(attrs, :category, :operational),
        source: Map.get(attrs, :source, "manual"),
        source_data: Map.get(attrs, :source_data, %{}),
        status: :identified,
        current_assessment: assessment,
        assessment_history: [assessment],
        assignee: Map.get(attrs, :assignee),
        created_at: now,
        updated_at: now,
        closed_at: nil,
        mitigation_actions: [],
        status_transitions: [initial_transition],
        regulatory_context: Map.get(attrs, :regulatory_context)
      }

      new_risks = Map.put(state.risks, risk_id, risk)
      new_state = %{state |
        risks: new_risks,
        risk_counter: state.risk_counter + 1
      }

      Logger.info("Created risk #{risk_id}: #{risk.title}")
      {:reply, {:ok, risk}, new_state}
    rescue
      error ->
        Logger.error("Failed to create risk: #{Exception.message(error)}")
        {:reply, {:error, :creation_failed}, state}
    end
  end

  @impl true
  def handle_call({:get_risk, risk_id}, _from, state) do
    case Map.get(state.risks, risk_id) do
      nil ->
        {:reply, {:error, :not_found}, state}
      risk ->
        {:reply, {:ok, risk}, state}
    end
  end

  @impl true
  def handle_call({:update_risk_status, risk_id, new_status, transition_opts}, _from, state) do
    case Map.get(state.risks, risk_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      risk ->
        try do
          # Validate status transition
          case validate_status_transition(risk.status, new_status, :risk) do
            {:ok, _} ->
              # Create status transition
              transition = create_status_transition(risk.status, new_status, %{
                changed_by: Map.get(transition_opts, :changed_by, "system"),
                changed_at: DateTime.utc_now(),
                reason: Map.get(transition_opts, :reason, "Status update"),
                metadata: Map.get(transition_opts, :metadata, %{})
              })

              # Update risk
              closed_at = if new_status == :closed and risk.status != :closed do
                DateTime.utc_now()
              else
                risk.closed_at
              end

              updated_risk = %{risk |
                status: new_status,
                updated_at: DateTime.utc_now(),
                closed_at: closed_at,
                status_transitions: [transition | risk.status_transitions]
              }

              new_risks = Map.put(state.risks, risk_id, updated_risk)
              new_state = %{state | risks: new_risks}

              Logger.info("Updated risk #{risk_id}: #{risk.status} -> #{new_status}")
              {:reply, {:ok, updated_risk}, new_state}

            {:error, reason} ->
              Logger.warning("Invalid status transition for risk #{risk_id}: #{reason}")
              {:reply, {:error, {:invalid_transition, reason}}, state}
          end
        rescue
          error ->
            Logger.error("Failed to update risk status #{risk_id}: #{Exception.message(error)}")
            {:reply, {:error, :update_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:assess_risk, risk_id, assessment_attrs}, _from, state) do
    case Map.get(state.risks, risk_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      risk ->
        try do
          now = DateTime.utc_now()

          # Calculate new risk score
          impact = Map.get(assessment_attrs, :impact, risk.current_assessment.impact)
          likelihood = Map.get(assessment_attrs, :likelihood, risk.current_assessment.likelihood)
          risk_score = if state.risk_scoring_enabled do
            calculate_risk_score(impact, likelihood)
          else
            Map.get(assessment_attrs, :risk_score, risk.current_assessment.risk_score)
          end

          # Create new assessment
          new_assessment = %RiskAssessment{
            impact: impact,
            likelihood: likelihood,
            risk_score: risk_score,
            risk_level: risk_score_to_level(risk_score),
            assessed_by: Map.get(assessment_attrs, :assessed_by, "system"),
            assessed_at: now,
            methodology: Map.get(assessment_attrs, :methodology, risk.current_assessment.methodology),
            confidence: Map.get(assessment_attrs, :confidence, risk.current_assessment.confidence),
            notes: Map.get(assessment_attrs, :notes)
          }

          # Update risk with new assessment
          updated_risk = %{risk |
            current_assessment: new_assessment,
            assessment_history: [new_assessment | risk.assessment_history],
            updated_at: now
          }

          new_risks = Map.put(state.risks, risk_id, updated_risk)
          new_state = %{state | risks: new_risks}

          Logger.info("Updated risk assessment #{risk_id}: impact=#{impact}, likelihood=#{likelihood}, score=#{risk_score}")
          {:reply, {:ok, updated_risk}, new_state}
        rescue
          error ->
            Logger.error("Failed to assess risk #{risk_id}: #{Exception.message(error)}")
            {:reply, {:error, :assessment_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:list_risks, opts}, _from, state) do
    try do
      risks = state.risks
              |> Map.values()
              |> apply_risk_filters(opts)
              |> sort_risks(opts)
              |> limit_risks(opts)

      {:reply, {:ok, risks}, state}
    rescue
      error ->
        Logger.error("Failed to list risks: #{Exception.message(error)}")
        {:reply, {:error, :list_failed}, state}
    end
  end

  @impl true
  def handle_call({:assign_risk, risk_id, assignee}, _from, state) do
    case Map.get(state.risks, risk_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      risk ->
        # Create status transition for assignment
        transition = create_status_transition(risk.status, risk.status, %{
          changed_by: "system",
          changed_at: DateTime.utc_now(),
          reason: "Risk assigned to #{assignee}",
          metadata: %{previous_assignee: risk.assignee, new_assignee: assignee}
        })

        updated_risk = %{risk |
          assignee: assignee,
          updated_at: DateTime.utc_now(),
          status_transitions: [transition | risk.status_transitions]
        }

        new_risks = Map.put(state.risks, risk_id, updated_risk)
        new_state = %{state | risks: new_risks}

        Logger.info("Assigned risk #{risk_id} to #{assignee}")
        {:reply, {:ok, updated_risk}, new_state}
    end
  end

  @impl true
  def handle_call({:link_to_incident, risk_id, incident_id, link_opts}, _from, state) do
    case Map.get(state.risks, risk_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      risk ->
        try do
          # Create cross-module link
          {:ok, link} = create_cross_module_link(
            :risk_context,
            risk_id,
            :incident_context,
            incident_id,
            :risk_to_incident,
            Map.merge(%{
              strength: 1.0,
              created_by: "system"
            }, link_opts)
          )

          # Store link
          new_links = Map.put(state.cross_module_links, link.id, link)

          # Create status transition
          transition = create_status_transition(risk.status, risk.status, %{
            changed_by: "system",
            changed_at: DateTime.utc_now(),
            reason: "Risk linked to incident #{incident_id}",
            metadata: %{incident_id: incident_id, link_id: link.id}
          })

          updated_risk = %{risk |
            updated_at: DateTime.utc_now(),
            status_transitions: [transition | risk.status_transitions]
          }

          new_risks = Map.put(state.risks, risk_id, updated_risk)
          new_state = %{state | risks: new_risks, cross_module_links: new_links}

          Logger.info("Linked risk #{risk_id} to incident #{incident_id} (link: #{link.id})")
          {:reply, {:ok, updated_risk}, new_state}
        rescue
          error ->
            Logger.error("Failed to link risk #{risk_id} to incident #{incident_id}: #{Exception.message(error)}")
            {:reply, {:error, :link_failed}, state}
        end
    end
  end

  @impl true
  def handle_call({:add_mitigation_action, risk_id, action_attrs}, _from, state) do
    case Map.get(state.risks, risk_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      risk ->
        action = %{
          id: "action_#{System.unique_integer([:positive])}",
          description: Map.get(action_attrs, :description, ""),
          action_type: Map.get(action_attrs, :action_type, :preventive),
          status: Map.get(action_attrs, :status, :planned),
          assigned_to: Map.get(action_attrs, :assigned_to),
          due_date: Map.get(action_attrs, :due_date),
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now(),
          metadata: Map.get(action_attrs, :metadata, %{})
        }

        # Create status transition
        transition = create_status_transition(risk.status, risk.status, %{
          changed_by: Map.get(action_attrs, :created_by, "system"),
          changed_at: DateTime.utc_now(),
          reason: "Mitigation action added: #{action.description}",
          metadata: %{action_id: action.id}
        })

        updated_risk = %{risk |
          mitigation_actions: [action | risk.mitigation_actions],
          updated_at: DateTime.utc_now(),
          status_transitions: [transition | risk.status_transitions]
        }

        new_risks = Map.put(state.risks, risk_id, updated_risk)
        new_state = %{state | risks: new_risks}

        Logger.info("Added mitigation action to risk #{risk_id}: #{action.description}")
        {:reply, {:ok, updated_risk}, new_state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticCompliance.RiskContext.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticCompliance.RiskContext.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticCompliance.RiskContext.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:cleanup_risks, _from, state) do
    try do
      cutoff_time = DateTime.add(DateTime.utc_now(), -state.auto_cleanup_days, :day)

      {kept_risks, archived_count} =
        Enum.reduce(state.risks, {%{}, 0}, fn {id, risk}, {kept, archived} ->
          if risk.status == :closed and
             risk.closed_at &&
             DateTime.compare(risk.closed_at, cutoff_time) == :lt do
            # Archive this risk (remove from memory)
            {kept, archived + 1}
          else
            # Keep this risk
            {Map.put(kept, id, risk), archived}
          end
        end)

      new_state = %{state | risks: kept_risks}
      total_remaining = map_size(kept_risks)

      Logger.info("Cleaned up #{archived_count} closed risks, #{total_remaining} remaining")
      {:reply, {:ok, {archived_count, total_remaining}}, new_state}
    rescue
      error ->
        Logger.error("Failed to cleanup risks: #{Exception.message(error)}")
        {:reply, {:error, :cleanup_failed}, state}
    end
  end

  @impl true
  def handle_call(:get_risk_statistics, _from, state) do
    try do
      risks = Map.values(state.risks)

      stats = %{
        total_risks: length(risks),
        by_status: count_by_status(risks),
        by_category: count_by_category(risks),
        by_risk_level: count_by_risk_level(risks),
        average_risk_score: calculate_average_risk_score(risks),
        high_risk_count: count_high_risks(risks),
        overdue_mitigations: count_overdue_mitigations(risks),
        recent_risks: count_recent_risks(risks, 7) # Last 7 days
      }

      {:reply, {:ok, stats}, state}
    rescue
      error ->
        Logger.error("Failed to get risk statistics: #{Exception.message(error)}")
        {:reply, {:error, :statistics_failed}, state}
    end
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

iex> PrismaticCompliance.RiskContext.handle_info(:value, %{})
    result

iex> PrismaticCompliance.RiskContext.handle_info(:value, %{})
    result

iex> PrismaticCompliance.RiskContext.handle_info(:value, %{})
    result
  """
  def handle_info(:periodic_cleanup, state) do
    # Perform cleanup without blocking caller
    caller_pid = self()
    spawn_link(fn ->
      try do
        GenServer.call(caller_pid, :cleanup_risks, 15_000)
      rescue
        error ->
          Logger.warning("Periodic cleanup failed: #{Exception.message(error)}")
      end
    end)

    # Schedule next cleanup
    schedule_cleanup()

    {:noreply, state}
  end

  # Private functions

  defp generate_risk_id(counter) do
    date_prefix = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string() |> String.replace("-", "")
    "RISK-#{date_prefix}-#{String.pad_leading(to_string(counter), 4, "0")}"
  end

  defp calculate_risk_score(impact, likelihood) when impact >= 0 and impact <= 1.0 and
                                                   likelihood >= 0 and likelihood <= 1.0 do
    impact * likelihood
  end
  defp calculate_risk_score(_, _), do: 0.0

  defp risk_score_to_level(score) when score >= 0.9, do: :extreme
  defp risk_score_to_level(score) when score >= 0.7, do: :very_high
  defp risk_score_to_level(score) when score >= 0.5, do: :high
  defp risk_score_to_level(score) when score >= 0.3, do: :medium
  defp risk_score_to_level(score) when score >= 0.1, do: :low
  defp risk_score_to_level(_), do: :very_low

  defp create_status_transition(from_status, to_status, opts) do
    %StatusTransition{
      from_status: from_status,
      to_status: to_status,
      changed_by: Map.get(opts, :changed_by, "system"),
      changed_at: Map.get(opts, :changed_at, DateTime.utc_now()),
      reason: Map.get(opts, :reason),
      metadata: Map.get(opts, :metadata, %{})
    }
  end

  defp validate_status_transition(from_status, to_status, entity_type) do
    valid_transitions = get_valid_transitions(entity_type)
    if {from_status, to_status} in valid_transitions do
      {:ok, :valid}
    else
      {:error, "Invalid transition from #{from_status} to #{to_status} for #{entity_type}"}
    end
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

  defp create_cross_module_link(source_module, source_id, target_module, target_id, link_type, opts) do
    link = %CrossModuleLink{
      id: "link_" <> Base.encode32(:crypto.strong_rand_bytes(8), padding: false),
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

  defp apply_risk_filters(risks, opts) do
    risks
    |> filter_by_status(Keyword.get(opts, :status))
    |> filter_by_category(Keyword.get(opts, :category))
    |> filter_by_risk_level(Keyword.get(opts, :risk_level))
    |> filter_by_assignee(Keyword.get(opts, :assignee))
    |> filter_by_date_range(Keyword.get(opts, :created_after), Keyword.get(opts, :created_before))
  end

  defp filter_by_status(risks, nil), do: risks
  defp filter_by_status(risks, status), do: Enum.filter(risks, &(&1.status == status))

  defp filter_by_category(risks, nil), do: risks
  defp filter_by_category(risks, category), do: Enum.filter(risks, &(&1.category == category))

  defp filter_by_risk_level(risks, nil), do: risks
  defp filter_by_risk_level(risks, risk_level), do: Enum.filter(risks, &(&1.current_assessment.risk_level == risk_level))

  defp filter_by_assignee(risks, nil), do: risks
  defp filter_by_assignee(risks, assignee), do: Enum.filter(risks, &(&1.assignee == assignee))

  defp filter_by_date_range(risks, nil, nil), do: risks
  defp filter_by_date_range(risks, created_after, created_before) do
    Enum.filter(risks, fn risk ->
      after_check = if created_after, do: DateTime.compare(risk.created_at, created_after) != :lt, else: true
      before_check = if created_before, do: DateTime.compare(risk.created_at, created_before) != :gt, else: true
      after_check and before_check
    end)
  end

  defp sort_risks(risks, opts) do
    sort_by = Keyword.get(opts, :sort_by, :created_at)
    sort_order = Keyword.get(opts, :sort_order, :desc)

    case sort_by do
      :created_at ->
        Enum.sort(risks, fn a, b ->
          compare_result = DateTime.compare(a.created_at, b.created_at)
          if sort_order == :desc, do: compare_result == :gt, else: compare_result == :lt
        end)

      :risk_score ->
        Enum.sort(risks, fn a, b ->
          score_a = a.current_assessment.risk_score
          score_b = b.current_assessment.risk_score
          if sort_order == :desc, do: score_a > score_b, else: score_a < score_b
        end)

      :status ->
        status_order = [:draft, :identified, :assessed, :mitigating, :monitored, :accepted, :closed]
        Enum.sort(risks, fn a, b ->
          a_index = Enum.find_index(status_order, &(&1 == a.status)) || 999
          b_index = Enum.find_index(status_order, &(&1 == b.status)) || 999
          if sort_order == :desc, do: a_index > b_index, else: a_index < b_index
        end)

      _ ->
        risks
    end
  end

  defp limit_risks(risks, opts) do
    limit = Keyword.get(opts, :limit, 100)
    offset = Keyword.get(opts, :offset, 0)

    risks
    |> Enum.drop(offset)
    |> Enum.take(limit)
  end

  defp count_by_status(risks) do
    Enum.reduce(risks, %{}, fn risk, acc ->
      Map.update(acc, risk.status, 1, &(&1 + 1))
    end)
  end

  defp count_by_category(risks) do
    Enum.reduce(risks, %{}, fn risk, acc ->
      Map.update(acc, risk.category, 1, &(&1 + 1))
    end)
  end

  defp count_by_risk_level(risks) do
    Enum.reduce(risks, %{}, fn risk, acc ->
      level = risk.current_assessment.risk_level
      Map.update(acc, level, 1, &(&1 + 1))
    end)
  end

  defp calculate_average_risk_score(risks) do
    case risks do
      [] -> 0.0
      _ ->
        total_score = Enum.reduce(risks, 0.0, fn risk, acc ->
          acc + risk.current_assessment.risk_score
        end)
        total_score / length(risks)
    end
  end

  defp count_high_risks(risks) do
    Enum.count(risks, fn risk ->
      risk.current_assessment.risk_level in [:high, :very_high, :extreme]
    end)
  end

  defp count_overdue_mitigations(risks) do
    now = DateTime.utc_now()
    Enum.reduce(risks, 0, fn risk, acc ->
      overdue_count = Enum.count(risk.mitigation_actions, fn action ->
        action.status in [:planned, :in_progress] and
        action.due_date &&
        DateTime.compare(now, action.due_date) == :gt
      end)
      acc + overdue_count
    end)
  end

  defp count_recent_risks(risks, days) do
    cutoff_time = DateTime.add(DateTime.utc_now(), -days, :day)
    Enum.count(risks, fn risk ->
      DateTime.compare(risk.created_at, cutoff_time) == :gt
    end)
  end

  defp schedule_cleanup do
    # Clean up every 24 hours
    Process.send_after(self(), :periodic_cleanup, :timer.hours(24))
  end
end