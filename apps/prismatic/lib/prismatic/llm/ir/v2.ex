# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Prismatic.LLM.IR.V2 do
  @moduledoc """
  LLM Intermediate Representation (IR) Version 0.2 - Society Integration

  Extends v0.1 with Society-layer support for agent coordination, real-time progress
  tracking, and policy enforcement. Designed for per-case investigation "rooms" with
  multi-agent collaboration.

  ## Key Enhancements in v0.2

  - **roles**: Agent assignment and responsibilities (coordinator, analysts, specialists)
  - **progress**: Real-time execution state tracking (queued/running/completed)
  - **policy**: GDPR compliance, data retention, ethical guidelines
  - **society_id**: Links IR to Society.Instance GenServer
  - **case_id**: Links IR to investigation case

  ## Architecture

  - **Declarative DAG**: Steps and connections define investigation workflow
  - **Agent Coordination**: Roles map agents to specific investigation tasks
  - **Progress Tracking**: Real-time status updates via Phoenix.PubSub
  - **Policy Enforcement**: GDPR consent, geographic restrictions, data retention

  ## Usage

      # Create new IR v0.2 plan
      {:ok, ir} = IR.V2.new(%{
        society_id: "uuid",
        case_id: "uuid",
        title: "M&A Due Diligence - REDACTED s.r.o.",
        steps: [
          %{id: "ares_lookup", agent: "ares", action: "company_profile"},
          %{id: "ownership_analysis", agent: "ares", action: "ownership_structure"}
        ],
        connections: [
          %{from: "ares_lookup", to: "ownership_analysis"}
        ],
        roles: %{
          coordinator: "mendel_agent",
          analysts: ["ares", "justice_cz"],
          specialists: %{legal: "legal_analyst"}
        },
        policy: %{
          gdpr_consent: true,
          data_retention_days: 90,
          geographic_restrictions: ["CZ", "EU"]
        }
      })

      # Validate IR structure
      :ok = IR.V2.validate(ir)

      # Execute IR plan
      {:ok, result} = IR.V2.execute(ir)

  ## JSON-RPC Integration

  Compatible with MCP JSON-RPC 2.0 protocol for inter-instance coordination.

  ## References

  - LLM-IR v0.1: `Prismatic.LLM.IR.V1`
  - Society.Instance: `Prismatic.Catch.Society.Instance`
  - MCP Tools: `Prismatic.MCP.Tools`
  """

  @type step_id :: String.t()
  @type agent_id :: String.t()
  @type domain :: String.t()

  @type step :: %{
          id: step_id(),
          agent: agent_id(),
          action: String.t(),
          parameters: map(),
          timeout_seconds: pos_integer(),
          retry_count: non_neg_integer(),
          dependencies: [step_id()]
        }

  @type connection :: %{
          from: step_id(),
          to: step_id(),
          condition: String.t() | nil
        }

  @type roles :: %{
          coordinator: agent_id(),
          analysts: [agent_id()],
          specialists: %{domain() => agent_id()}
        }

  @type progress_status :: :queued | :running | :completed | :failed | :cancelled

  @type progress :: %{
          status: progress_status(),
          current_step: step_id() | nil,
          completed_steps: [step_id()],
          failed_steps: [step_id()],
          started_at: DateTime.t() | nil,
          updated_at: DateTime.t(),
          completion_percentage: float()
        }

  @type policy :: %{
          gdpr_consent: boolean(),
          data_retention_days: pos_integer(),
          geographic_restrictions: [String.t()],
          ethical_guidelines: [String.t()],
          data_classification: String.t()
        }

  @type t :: %__MODULE__{
          version: String.t(),
          society_id: String.t(),
          case_id: String.t(),
          title: String.t(),
          description: String.t(),
          steps: [step()],
          connections: [connection()],
          roles: roles(),
          progress: progress(),
          policy: policy(),
          metadata: map(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @enforce_keys [:version, :society_id, :case_id, :title]
  defstruct version: "0.2",
            society_id: nil,
            case_id: nil,
            title: nil,
            description: "",
            steps: [],
            connections: [],
            roles: %{coordinator: nil, analysts: [], specialists: %{}},
            progress: %{
              status: :queued,
              current_step: nil,
              completed_steps: [],
              failed_steps: [],
              started_at: nil,
              updated_at: nil,
              completion_percentage: 0.0
            },
            policy: %{
              gdpr_consent: false,
              data_retention_days: 90,
              geographic_restrictions: [],
              ethical_guidelines: [],
              data_classification: "internal"
            },
            metadata: %{},
            created_at: nil,
            updated_at: nil

  @doc """
  Creates a new LLM-IR v0.2 plan with validation.

  ## Arguments

  - `attrs` - Map with required fields: society_id, case_id, title

  ## Returns

  - `{:ok, %IR.V2{}}` - Valid IR plan
  - `{:error, reason}` - Validation failure

  ## Examples

      iex> IR.V2.new(%{
      ...>   society_id: "123",
      ...>   case_id: "456",
      ...>   title: "M&A Due Diligence",
      ...>   steps: [%{id: "ares", agent: "ares", action: "lookup"}]
      ...> })
      {:ok, %IR.V2{version: "0.2", ...}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, term()}
  def new(attrs) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Merge provided policy with defaults
    default_pol = default_policy()
    provided_policy = Map.get(attrs, :policy, %{})
    merged_policy = Map.merge(default_pol, provided_policy)

    ir = %__MODULE__{
      version: "0.2",
      society_id: Map.fetch!(attrs, :society_id),
      case_id: Map.fetch!(attrs, :case_id),
      title: Map.fetch!(attrs, :title),
      description: Map.get(attrs, :description, ""),
      steps: Map.get(attrs, :steps, []),
      connections: Map.get(attrs, :connections, []),
      roles: Map.get(attrs, :roles, %{coordinator: nil, analysts: [], specialists: %{}}),
      progress: initialize_progress(now),
      policy: merged_policy,
      metadata: Map.get(attrs, :metadata, %{}),
      created_at: now,
      updated_at: now
    }

    case validate(ir) do
      :ok -> {:ok, ir}
      error -> error
    end
  end

  @doc """
  Validates LLM-IR v0.2 structure and constraints.

  ## Validation Rules

  - Required fields: version, society_id, case_id, title
  - Version must be "0.2"
  - Steps must have unique IDs
  - Connections must reference existing steps
  - Policy must have valid GDPR consent
  - Roles must reference agents in steps

  ## Returns

  - `:ok` - Valid IR
  - `{:error, reason}` - Validation failure
  """
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = ir) do
    with :ok <- validate_version(ir),
         :ok <- validate_required_fields(ir),
         :ok <- validate_steps(ir),
         :ok <- validate_connections(ir),
         :ok <- validate_roles(ir),
         :ok <- validate_policy(ir) do
      :ok
    end
  end

  @doc """
  Updates progress state for an IR plan.

  Broadcasts progress updates via Phoenix.PubSub to society topic.

  ## Examples

      iex> IR.V2.update_progress(ir, :running, current_step: "ares_lookup")
      {:ok, %IR.V2{progress: %{status: :running, current_step: "ares_lookup"}}}
  """
  @spec update_progress(t(), progress_status(), keyword()) :: {:ok, t()} | {:error, term()}
  def update_progress(%__MODULE__{} = ir, status, opts \\ []) do
    current_step = Keyword.get(opts, :current_step)
    completed_step = Keyword.get(opts, :completed_step)
    failed_step = Keyword.get(opts, :failed_step)

    progress =
      ir.progress
      |> Map.put(:status, status)
      |> Map.put(:updated_at, DateTime.utc_now() |> DateTime.truncate(:second))
      |> maybe_update_current_step(current_step)
      |> maybe_add_completed_step(completed_step)
      |> maybe_add_failed_step(failed_step)
      |> calculate_completion_percentage(ir.steps)

    updated_ir = %{
      ir
      | progress: progress,
        updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Broadcast progress update to Society
    broadcast_progress_update(updated_ir)

    {:ok, updated_ir}
  end

  @doc """
  Assigns agent to specific role in IR plan.

  ## Examples

      iex> IR.V2.assign_role(ir, :coordinator, "mendel_agent")
      {:ok, %IR.V2{roles: %{coordinator: "mendel_agent"}}}

      iex> IR.V2.assign_role(ir, :analyst, "ares")
      {:ok, %IR.V2{roles: %{analysts: ["ares"]}}}

      iex> IR.V2.assign_role(ir, :specialist, "legal_analyst", domain: "legal")
      {:ok, %IR.V2{roles: %{specialists: %{legal: "legal_analyst"}}}}
  """
  @spec assign_role(t(), atom(), agent_id(), keyword()) :: {:ok, t()} | {:error, term()}
  def assign_role(ir, role_type, agent_id, opts \\ [])

  @spec assign_role(term(), term(), term(), term()) :: term()
  def assign_role(%__MODULE__{} = ir, :coordinator, agent_id, _opts) do
    updated_roles = Map.put(ir.roles, :coordinator, agent_id)

    {:ok,
     %{ir | roles: updated_roles, updated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  @spec assign_role(term(), term(), term(), term()) :: term()
  def assign_role(ir, :analyst, agent_id, _opts) do
    updated_analysts = [agent_id | ir.roles.analysts] |> Enum.uniq()
    updated_roles = Map.put(ir.roles, :analysts, updated_analysts)

    {:ok,
     %{ir | roles: updated_roles, updated_at: DateTime.utc_now() |> DateTime.truncate(:second)}}
  end

  # Valid specialist domains - explicit whitelist for memory safety
  @valid_domains ~w(legal financial technical operational compliance risk audit security privacy regulatory)a

  @spec assign_role(term(), term(), term(), term()) :: term()
  def assign_role(ir, :specialist, agent_id, opts) do
    domain = Keyword.get(opts, :domain)

    if domain do
      # Safe domain atom conversion with whitelist validation
      domain_atom =
        cond do
          is_atom(domain) ->
            if domain in @valid_domains do
              domain
            else
              nil
            end

          is_binary(domain) ->
            try do
              # Only convert if atom already exists
              candidate = String.to_existing_atom(domain)
              if candidate in @valid_domains, do: candidate, else: nil
            rescue
              ArgumentError -> nil
            end

          true ->
            nil
        end

      if domain_atom do
        updated_specialists = Map.put(ir.roles.specialists, domain_atom, agent_id)
        updated_roles = Map.put(ir.roles, :specialists, updated_specialists)

        {:ok,
         %{
           ir
           | roles: updated_roles,
             updated_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}
      else
        {:error, {:invalid_domain, domain, allowed: @valid_domains}}
      end
    else
      {:error, :domain_required_for_specialist}
    end
  end

  @spec assign_role(term(), term(), term(), term()) :: term()
  def assign_role(_ir, role_type, _agent_id, _opts) do
    {:error, {:invalid_role_type, role_type}}
  end

  @doc """
  Converts IR to JSON-serializable map for storage and transmission.

  ## Examples

      iex> IR.V2.to_json(ir)
      %{
        "version" => "0.2",
        "society_id" => "123",
        "title" => "M&A Due Diligence",
        "steps" => [...],
        "roles" => %{...},
        "progress" => %{...}
      }
  """
  @spec to_json(t()) :: map()
  def to_json(%__MODULE__{} = ir) do
    %{
      "version" => ir.version,
      "society_id" => ir.society_id,
      "case_id" => ir.case_id,
      "title" => ir.title,
      "description" => ir.description,
      "steps" => Enum.map(ir.steps, &step_to_json/1),
      "connections" => Enum.map(ir.connections, &connection_to_json/1),
      "roles" => roles_to_json(ir.roles),
      "progress" => progress_to_json(ir.progress),
      "policy" => policy_to_json(ir.policy),
      "metadata" => ir.metadata,
      "created_at" => DateTime.to_iso8601(ir.created_at),
      "updated_at" => DateTime.to_iso8601(ir.updated_at)
    }
  end

  @doc """
  Parses JSON map to IR v0.2 struct.

  ## Examples

      iex> IR.V2.from_json(%{"version" => "0.2", ...})
      {:ok, %IR.V2{...}}
  """
  @spec from_json(map()) :: {:ok, t()} | {:error, term()}
  def from_json(json) when is_map(json) do
    try do
      ir = %__MODULE__{
        version: json["version"],
        society_id: json["society_id"],
        case_id: json["case_id"],
        title: json["title"],
        description: json["description"] || "",
        steps: Enum.map(json["steps"] || [], &step_from_json/1),
        connections: Enum.map(json["connections"] || [], &connection_from_json/1),
        roles: roles_from_json(json["roles"] || %{}),
        progress: progress_from_json(json["progress"] || %{}),
        policy: policy_from_json(json["policy"] || %{}),
        metadata: json["metadata"] || %{},
        created_at: parse_datetime(json["created_at"]),
        updated_at: parse_datetime(json["updated_at"])
      }

      case validate(ir) do
        :ok -> {:ok, ir}
        error -> error
      end
    rescue
      e -> {:error, {:json_parse_error, Exception.message(e)}}
    end
  end

  ## Private Functions

  defp initialize_progress(now) do
    %{
      status: :queued,
      current_step: nil,
      completed_steps: [],
      failed_steps: [],
      started_at: nil,
      updated_at: now,
      completion_percentage: 0.0
    }
  end

  defp default_policy do
    %{
      gdpr_consent: false,
      data_retention_days: 90,
      geographic_restrictions: [],
      ethical_guidelines: ["respect_privacy", "verify_consent", "legal_compliance"],
      data_classification: "internal"
    }
  end

  defp validate_version(%{version: "0.2"}), do: :ok
  defp validate_version(%{version: v}), do: {:error, {:invalid_version, v}}

  defp validate_required_fields(ir) do
    cond do
      is_nil(ir.society_id) or ir.society_id == "" ->
        {:error, :society_id_required}

      is_nil(ir.case_id) or ir.case_id == "" ->
        {:error, :case_id_required}

      is_nil(ir.title) or ir.title == "" ->
        {:error, :title_required}

      true ->
        :ok
    end
  end

  defp validate_steps(ir) do
    step_ids = Enum.map(ir.steps, & &1.id)
    # Convert O(n) length comparison to O(1) using MapSet size
    step_ids_set = MapSet.new(step_ids)

    if Enum.count(step_ids) == MapSet.size(step_ids_set) do
      :ok
    else
      unique_ids = Enum.uniq(step_ids)
      duplicates = step_ids -- unique_ids
      {:error, {:duplicate_step_ids, duplicates}}
    end
  end

  defp validate_connections(ir) do
    step_ids = MapSet.new(ir.steps, & &1.id)

    invalid_connections =
      Enum.filter(ir.connections, fn conn ->
        not MapSet.member?(step_ids, conn.from) or not MapSet.member?(step_ids, conn.to)
      end)

    if Enum.empty?(invalid_connections) do
      :ok
    else
      {:error, {:invalid_connections, invalid_connections}}
    end
  end

  defp validate_roles(ir) do
    # If no steps defined, skip role validation (roles can be assigned later)
    if Enum.empty?(ir.steps) do
      :ok
    else
      agent_ids = MapSet.new(ir.steps, & &1.agent)

      # Validate coordinator
      coordinator_valid =
        is_nil(ir.roles.coordinator) or MapSet.member?(agent_ids, ir.roles.coordinator)

      # Validate analysts
      analysts_valid = Enum.all?(ir.roles.analysts, &MapSet.member?(agent_ids, &1))

      # Validate specialists
      specialists_valid =
        Enum.all?(Map.values(ir.roles.specialists), &MapSet.member?(agent_ids, &1))

      cond do
        not coordinator_valid -> {:error, {:invalid_coordinator, ir.roles.coordinator}}
        not analysts_valid -> {:error, :invalid_analysts}
        not specialists_valid -> {:error, :invalid_specialists}
        true -> :ok
      end
    end
  end

  defp validate_policy(ir) do
    policy = ir.policy

    cond do
      not Map.has_key?(policy, :gdpr_consent) ->
        {:error, :gdpr_consent_required}

      not is_boolean(policy.gdpr_consent) ->
        {:error, :gdpr_consent_must_be_boolean}

      not Map.has_key?(policy, :data_retention_days) ->
        {:error, :data_retention_days_required}

      policy.data_retention_days < 1 ->
        {:error, :invalid_data_retention_days}

      true ->
        :ok
    end
  end

  defp maybe_update_current_step(progress, nil), do: progress
  defp maybe_update_current_step(progress, step_id), do: Map.put(progress, :current_step, step_id)

  defp maybe_add_completed_step(progress, nil), do: progress

  defp maybe_add_completed_step(progress, step_id) do
    updated_completed = [step_id | progress.completed_steps] |> Enum.uniq()
    Map.put(progress, :completed_steps, updated_completed)
  end

  defp maybe_add_failed_step(progress, nil), do: progress

  defp maybe_add_failed_step(progress, step_id) do
    updated_failed = [step_id | progress.failed_steps] |> Enum.uniq()
    Map.put(progress, :failed_steps, updated_failed)
  end

  defp calculate_completion_percentage(progress, steps) do
    total_steps = Enum.count(steps)

    if total_steps > 0 do
      completed_count = Enum.count(progress.completed_steps)
      percentage = completed_count / total_steps * 100.0
      Map.put(progress, :completion_percentage, Float.round(percentage, 2))
    else
      Map.put(progress, :completion_percentage, 0.0)
    end
  end

  defp broadcast_progress_update(ir) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "society:#{ir.society_id}",
      {:ir_progress_update, ir.society_id, ir.progress}
    )
  end

  defp step_to_json(step) do
    %{
      "id" => step.id,
      "agent" => step.agent,
      "action" => step.action,
      "parameters" => step.parameters || %{},
      "timeout_seconds" => Map.get(step, :timeout_seconds, 300),
      "retry_count" => Map.get(step, :retry_count, 0),
      "dependencies" => Map.get(step, :dependencies) || []
    }
  end

  defp connection_to_json(conn) do
    %{
      "from" => conn.from,
      "to" => conn.to,
      "condition" => Map.get(conn, :condition)
    }
  end

  defp roles_to_json(roles) do
    %{
      "coordinator" => roles.coordinator,
      "analysts" => roles.analysts,
      "specialists" => roles.specialists
    }
  end

  defp progress_to_json(progress) do
    %{
      "status" => to_string(progress.status),
      "current_step" => progress.current_step,
      "completed_steps" => progress.completed_steps,
      "failed_steps" => progress.failed_steps,
      "started_at" => progress.started_at && DateTime.to_iso8601(progress.started_at),
      "updated_at" => progress.updated_at && DateTime.to_iso8601(progress.updated_at),
      "completion_percentage" => progress.completion_percentage
    }
  end

  defp policy_to_json(policy) do
    %{
      "gdpr_consent" => policy.gdpr_consent,
      "data_retention_days" => policy.data_retention_days,
      "geographic_restrictions" => policy.geographic_restrictions,
      "ethical_guidelines" => policy.ethical_guidelines,
      "data_classification" => policy.data_classification
    }
  end

  defp step_from_json(json) do
    %{
      id: json["id"],
      agent: json["agent"],
      action: json["action"],
      parameters: json["parameters"] || %{},
      timeout_seconds: json["timeout_seconds"] || 300,
      retry_count: json["retry_count"] || 0,
      dependencies: json["dependencies"] || []
    }
  end

  defp connection_from_json(json) do
    %{
      from: json["from"],
      to: json["to"],
      condition: json["condition"]
    }
  end

  defp roles_from_json(json) do
    specialists = json["specialists"] || %{}

    %{
      coordinator: json["coordinator"],
      analysts: json["analysts"] || [],
      specialists:
        if is_map(specialists) do
          atomize_keys(specialists)
        else
          %{}
        end
    }
  end

  # Memory Safety: Known IR status atoms - exhaustive whitelist
  @known_statuses MapSet.new([
                    :queued,
                    :pending,
                    :running,
                    :completed,
                    :failed,
                    :cancelled,
                    :paused
                  ])

  defp progress_from_json(json) do
    %{
      status: safe_to_status_atom(json["status"] || "queued"),
      current_step: json["current_step"],
      completed_steps: json["completed_steps"] || [],
      failed_steps: json["failed_steps"] || [],
      started_at: parse_datetime(json["started_at"]),
      updated_at: parse_datetime(json["updated_at"]),
      completion_percentage: json["completion_percentage"] || 0.0
    }
  end

  # Memory Safety: Status atom whitelist with proper error handling
  defp safe_to_status_atom(status_str) when is_binary(status_str) do
    # ZERO:SAFE - check existence before converting
    status_atom = String.to_existing_atom(status_str)

    if MapSet.member?(@known_statuses, status_atom) do
      status_atom
    else
      require Logger

      Logger.error("IR V2: Unknown status rejected",
        status: status_str,
        error_id: "IR_UNKNOWN_STATUS",
        fallback: :queued,
        action: "Add status to @known_statuses whitelist if legitimate"
      )

      # Safe fallback
      :queued
    end
  end

  defp safe_to_status_atom(status) when is_atom(status), do: status
  defp safe_to_status_atom(_), do: :queued

  defp policy_from_json(json) do
    %{
      gdpr_consent: json["gdpr_consent"] || false,
      data_retention_days: json["data_retention_days"] || 90,
      geographic_restrictions: json["geographic_restrictions"] || [],
      ethical_guidelines: json["ethical_guidelines"] || [],
      data_classification: json["data_classification"] || "internal"
    }
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(iso8601) when is_binary(iso8601) do
    case DateTime.from_iso8601(iso8601) do
      {:ok, dt, _offset} -> dt
      _ -> nil
    end
  end

  defp atomize_keys(map) when is_map(map) do
    # Memory Safety: Only convert known domain keys to atoms
    Map.new(map, fn {k, v} ->
      key_atom = safe_to_domain_atom(k)
      {key_atom, v}
    end)
  end

  # Memory Safety: Domain atom whitelist for JSON deserialization
  defp safe_to_domain_atom(key_str) when is_binary(key_str) do
    # ZERO:SAFE - check existence before converting
    key_atom = String.to_existing_atom(key_str)

    if MapSet.member?(MapSet.new(@valid_domains), key_atom) do
      key_atom
    else
      require Logger

      Logger.warning("IR V2: Unknown domain key kept as string",
        domain_key: key_str,
        error_id: "IR_UNKNOWN_DOMAIN_KEY",
        action: "Add domain to @valid_domains whitelist if legitimate"
      )

      # Keep as string - will fail validation later if invalid
      key_str
    end
  end

  defp safe_to_domain_atom(key) when is_atom(key), do: key
  defp safe_to_domain_atom(key), do: key
end
