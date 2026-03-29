defmodule Prismatic.Societies do
  @moduledoc """
  The Societies context.

  Manages agent societies in the Prismatic system, including creation, coordination,
  task orchestration, and multi-agent collaboration workflows.

  ## Key Features

  - **Society Management** - Create, configure, and manage agent societies
  - **Task Orchestration** - Coordinate complex tasks across multiple agents
  - **Runtime Coordination** - Real-time society supervision and monitoring
  - **Blackboard Integration** - Shared knowledge space for agent collaboration
  - **Chat Integration** - IRC-style communication channels within societies
  - **Investigation Lifecycle** - End-to-end investigation workflows
  - **Telemetry & Analytics** - Comprehensive monitoring and performance tracking

  ## Society Types

  - `:osint` - OSINT investigation societies
  - `:threat` - Threat analysis societies
  - `:compliance` - Compliance monitoring societies
  - `:custom` - Custom society types

  ## Usage Examples

      # Create a new OSINT society
      {:ok, society} = Societies.create_society(%{
        name: "OSINT Alpha Team",
        type: :osint,
        description: "Primary OSINT investigation unit"
      })

      # Add agents to society
      {:ok, _member} = Societies.add_member(society, "osint-analyst-001", :specialist)
      {:ok, _member} = Societies.add_member(society, "data-collector-001", :worker)

      # Start an investigation
      {:ok, investigation_id} = Societies.start_investigation(society.id, %{
        topic: "Corporate due diligence",
        target: "Example Corp",
        scope: ["financial", "legal", "operational"]
      })

      # Monitor investigation progress
      {:ok, status} = Societies.get_investigation_status(investigation_id)

  """

  require Logger

  import Ecto.Query, warn: false
  alias Prismatic.Repo

  alias Prismatic.Societies.Schema.{
    Society,
    SocietyMember,
    SocietyTask,
    SocietyRun,
    SocietyArtifact
  }

  alias Prismatic.Societies.Runtime.{
    SocietyRegistry,
    SocietySupervisor,
    Coordinator
  }

  ## Society Management

  @doc """
  Returns the list of societies.

  ## Examples

      iex> list_societies()
      [%Society{}, ...]

  """
  @spec list_societies() :: [Society.t()]
  def list_societies do
    Repo.all(from(s in Society, limit: 1000))
  end

  @doc """
  Returns the list of active societies.
  """
  @spec list_active_societies() :: [Society.t()]
  def list_active_societies do
    from(s in Society, where: s.status in [:active, :idle], limit: 1000)
    |> Repo.all()
  end

  @doc """
  Gets a single society.

  Raises `Ecto.NoResultsError` if the Society does not exist.

  ## Examples

      iex> get_society!(123)
      %Society{}

      iex> get_society!(456)
      ** (Ecto.NoResultsError)

  """
  @spec get_society!(binary()) :: Society.t()
  def get_society!(id), do: Repo.get!(Society, id)

  @doc """
  Gets a society by ID (safe version).

  ## Examples

      iex> get_society("valid-id")
      {:ok, %Society{}}

      iex> get_society("nonexistent")
      {:error, :not_found}

  """
  @spec get_society(binary()) :: {:ok, Society.t()} | {:error, :not_found}
  def get_society(id) do
    case Repo.get(Society, id) do
      nil -> {:error, :not_found}
      society -> {:ok, society}
    end
  end

  @doc """
  Gets a society by name.

  ## Examples

      iex> get_society_by_name("OSINT Alpha")
      %Society{}

      iex> get_society_by_name("nonexistent")
      nil

  """
  @spec get_society_by_name(String.t()) :: Society.t() | nil
  def get_society_by_name(name) do
    Repo.get_by(Society, name: name)
  end

  @doc """
  Creates a society.

  ## Examples

      iex> create_society(%{name: "OSINT Team", type: :osint})
      {:ok, %Society{}}

      iex> create_society(%{name: ""})
      {:error, %Ecto.Changeset{}}

  """
  @spec create_society(map()) :: {:ok, Society.t()} | {:error, Ecto.Changeset.t()}
  def create_society(attrs \\ %{}) do
    %Society{}
    |> Society.changeset(attrs)
    |> Repo.insert()
    |> case do
      {:ok, society} = result ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :society, :created],
          %{count: 1},
          %{society_id: society.id, type: society.type}
        )

        # Publish event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "societies",
          {:society_created, society}
        )

        result

      error ->
        error
    end
  end

  @doc """
  Updates a society.

  ## Examples

      iex> update_society(society, %{name: "new name"})
      {:ok, %Society{}}

      iex> update_society(society, %{name: ""})
      {:error, %Ecto.Changeset{}}

  """
  @spec update_society(Society.t(), map()) :: {:ok, Society.t()} | {:error, Ecto.Changeset.t()}
  def update_society(%Society{} = society, attrs) do
    society
    |> Society.changeset(attrs)
    |> Repo.update()
    |> case do
      {:ok, updated_society} = result ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :society, :updated],
          %{count: 1},
          %{society_id: society.id}
        )

        # Publish event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "societies",
          {:society_updated, updated_society}
        )

        result

      error ->
        error
    end
  end

  @doc """
  Deletes a society.

  ## Examples

      iex> delete_society(society)
      {:ok, %Society{}}

      iex> delete_society(society)
      {:error, %Ecto.Changeset{}}

  """
  @spec delete_society(Society.t()) :: {:ok, Society.t()} | {:error, Ecto.Changeset.t()}
  def delete_society(%Society{} = society) do
    # Stop runtime if running
    stop_runtime(society.id)

    Repo.delete(society)
    |> case do
      {:ok, deleted_society} = result ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :society, :deleted],
          %{count: 1},
          %{society_id: society.id}
        )

        # Publish event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "societies",
          {:society_deleted, deleted_society}
        )

        result

      error ->
        error
    end
  end

  ## Member Management

  @doc """
  Adds a member to a society.

  ## Examples

      iex> add_member(society, "agent-001", :specialist)
      {:ok, %SocietyMember{}}

  """
  @spec add_member(Society.t(), String.t(), atom()) ::
          {:ok, SocietyMember.t()} | {:error, Ecto.Changeset.t()}
  @spec add_member(term(), term(), term()) :: term()
  def add_member(%Society{} = society, agent_id, role) do
    allowed_roles = [:leader, :specialist, :worker, :advisor, :observer]

    unless role in allowed_roles do
      {:error,
       "Invalid role: #{inspect(role)}. Allowed roles: #{Enum.map_join(allowed_roles, ", ", &inspect/1)}"}
    else
      # Check for existing member
      case Repo.get_by(SocietyMember, society_id: society.id, agent_id: agent_id) do
        %SocietyMember{} = _existing ->
          {:error, "Agent #{agent_id} is already a member of society #{society.id}"}

        nil ->
          %SocietyMember{}
          |> SocietyMember.changeset(%{
            society_id: society.id,
            agent_id: agent_id,
            role: role,
            joined_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })
          |> Repo.insert()
          |> case do
            {:ok, member} = result ->
              # Emit telemetry
              :telemetry.execute(
                [:prismatic, :societies, :member, :added],
                %{count: 1},
                %{society_id: society.id, agent_id: agent_id, role: role}
              )

              # Publish event
              Phoenix.PubSub.broadcast(
                Prismatic.PubSub,
                "societies:#{society.id}",
                {:member_added, member}
              )

              result

            {:error, %Ecto.Changeset{} = changeset} ->
              errors = changeset.errors
              role_error = Keyword.get(errors, :role)
              agent_id_error = Keyword.get(errors, :agent_id)
              society_id_error = Keyword.get(errors, :society_id)

              cond do
                role_error ->
                  {:error,
                   "Invalid role: #{inspect(role)}. Allowed roles: #{Enum.map_join(allowed_roles, ", ", &inspect/1)}"}

                agent_id_error && society_id_error ->
                  {:error, "Agent #{agent_id} is already a member of society #{society.id}"}

                agent_id_error ->
                  {:error, "Invalid agent_id: #{inspect(agent_id)}. #{elem(agent_id_error, 0)}"}

                true ->
                  {:error, "Failed to add member: #{inspect(errors)}"}
              end

            error ->
              error
          end
      end
    end
  end

  @doc """
  Removes a member from a society.
  """
  @spec remove_member(Society.t(), String.t()) :: {:ok, SocietyMember.t()} | {:error, term()}
  def remove_member(%Society{} = society, agent_id) do
    case Repo.get_by(SocietyMember, society_id: society.id, agent_id: agent_id) do
      nil ->
        {:error, :not_found}

      member ->
        Repo.delete(member)
        |> case do
          {:ok, deleted_member} = result ->
            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :societies, :member, :removed],
              %{count: 1},
              %{society_id: society.id, agent_id: agent_id}
            )

            # Publish event
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "societies:#{society.id}",
              {:member_removed, deleted_member}
            )

            result

          error ->
            error
        end
    end
  end

  @doc """
  Changes a member's role in a society.
  """
  @spec change_role(Society.t(), String.t(), atom()) ::
          {:ok, SocietyMember.t()} | {:error, term()}
  @spec change_role(term(), term(), term()) :: term()
  def change_role(%Society{} = society, agent_id, new_role) do
    case Repo.get_by(SocietyMember, society_id: society.id, agent_id: agent_id) do
      nil ->
        {:error, :not_found}

      member ->
        member
        |> SocietyMember.changeset(%{role: new_role})
        |> Repo.update()
        |> case do
          {:ok, updated_member} = result ->
            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :societies, :member, :role_changed],
              %{count: 1},
              %{society_id: society.id, agent_id: agent_id, new_role: new_role}
            )

            # Publish event
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "societies:#{society.id}",
              {:member_role_changed, updated_member}
            )

            result

          error ->
            error
        end
    end
  end

  @doc """
  Lists members of a society.
  """
  @spec list_members(Society.t()) :: [SocietyMember.t()]
  def list_members(%Society{} = society) do
    from(m in SocietyMember, where: m.society_id == ^society.id, limit: 1000)
    |> Repo.all()
  end

  @doc """
  Gets society members by society ID (convenience function).
  """
  @spec get_society_members(String.t()) :: {:ok, [SocietyMember.t()]} | {:error, term()}
  def get_society_members(society_id) do
    case get_society!(society_id) do
      society -> {:ok, list_members(society)}
    end
  rescue
    e in [Ecto.NoResultsError] ->
      Logger.warning("#{__MODULE__}.get_society_members/1 failed: #{Exception.message(e)}")
      {:error, :not_found}
  end

  @doc """
  Gets all societies that an agent belongs to.
  """
  @spec get_agent_societies(String.t()) :: {:ok, [Society.t()]} | {:error, term()}
  def get_agent_societies(agent_id) do
    societies =
      from(s in Society,
        join: m in SocietyMember,
        on: s.id == m.society_id,
        where: m.agent_id == ^agent_id,
        preload: [:members, :tasks, :relationships],
        limit: 1000
      )
      |> Repo.all()

    {:ok, societies}
  rescue
    e ->
      Logger.warning("#{__MODULE__}.get_agent_societies/1 failed: #{Exception.message(e)}")
      {:error, e}
  end

  ## Task Management

  @doc """
  Creates a task for a society.
  """
  @spec create_task(Society.t(), map()) :: {:ok, SocietyTask.t()} | {:error, Ecto.Changeset.t()}
  def create_task(%Society{} = society, attrs) do
    task_attrs = Map.put(attrs, :society_id, society.id)

    %SocietyTask{}
    |> SocietyTask.changeset(task_attrs)
    |> Repo.insert()
    |> case do
      {:ok, task} = result ->
        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :task, :created],
          %{count: 1},
          %{society_id: society.id, task_id: task.id, priority: task.priority}
        )

        # Publish event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "societies:#{society.id}",
          {:task_created, task}
        )

        result

      error ->
        error
    end
  end

  @doc """
  Lists tasks for a society.
  """
  @spec list_tasks(Society.t(), keyword()) :: [SocietyTask.t()]
  def list_tasks(%Society{} = society, opts \\ []) do
    query = from(t in SocietyTask, where: t.society_id == ^society.id)

    query =
      case Keyword.get(opts, :status) do
        nil -> query
        status -> from(t in query, where: t.status == ^status)
      end

    query =
      case Keyword.get(opts, :limit) do
        nil -> from(t in query, limit: 1000)
        limit -> from(t in query, limit: ^limit)
      end

    query
    |> order_by([t], desc: t.inserted_at)
    |> Repo.all()
  end

  @doc """
  Lists society members by society ID (convenience function).
  """
  @spec list_society_members(String.t()) :: [SocietyMember.t()]
  def list_society_members(society_id) do
    case get_society!(society_id) do
      society -> list_members(society)
    end
  rescue
    e in [Ecto.NoResultsError] ->
      Logger.warning("#{__MODULE__}.list_society_members/1 failed: #{Exception.message(e)}")
      []
  end

  @doc """
  Lists society tasks by society ID (convenience function).
  """
  @spec list_society_tasks(String.t()) :: [SocietyTask.t()]
  def list_society_tasks(society_id) do
    case get_society!(society_id) do
      society -> list_tasks(society)
    end
  rescue
    e in [Ecto.NoResultsError] ->
      Logger.warning("#{__MODULE__}.list_society_tasks/1 failed: #{Exception.message(e)}")
      []
  end

  @doc """
  Lists society runs by society ID.

  Society runs are tracked through the Runtime.Coordinator's active_runs state.
  This function queries the coordinator for historical and active runs.

  ## Examples

      iex> list_society_runs("white_ops_society")
      [
        %{run_id: "run-123", society_id: "white_ops_society", status: :completed, ...},
        %{run_id: "run-124", society_id: "white_ops_society", status: :running, ...}
      ]
  """
  @spec list_society_runs(String.t()) :: [map()]
  def list_society_runs(society_id) do
    # Query Runtime.Coordinator for runs associated with this society
    case Process.whereis(Prismatic.Runtime.Coordinator) do
      nil ->
        # Coordinator not running - return empty
        []

      pid ->
        # Get coordinator state and filter runs by society_id
        state = :sys.get_state(pid)

        state.active_runs
        |> Map.values()
        |> Enum.filter(fn run -> run.society_id == society_id end)
        |> Enum.map(fn run ->
          %{
            run_id: run.id,
            society_id: run.society_id,
            status: run.status,
            started_at: run.started_at,
            metadata: run.metadata
          }
        end)
    end
  end

  @doc """
  Lists society artifacts by society ID.

  Society artifacts are stored in the Runtime.Coordinator's artifacts map,
  organized by run_id. This function retrieves all artifacts for runs
  associated with the given society.

  ## Examples

      iex> list_society_artifacts("white_ops_society")
      [
        %{artifact_id: "art-1", run_id: "run-123", type: :report, data: ...},
        %{artifact_id: "art-2", run_id: "run-124", type: :analysis, data: ...}
      ]
  """
  @spec list_society_artifacts(String.t()) :: [map()]
  def list_society_artifacts(society_id) do
    # Query Runtime.Coordinator for artifacts from this society's runs
    case Process.whereis(Prismatic.Runtime.Coordinator) do
      nil ->
        # Coordinator not running - return empty
        []

      pid ->
        # Get coordinator state
        state = :sys.get_state(pid)

        # Get all run_ids for this society
        society_run_ids =
          state.active_runs
          |> Map.values()
          |> Enum.filter(fn run -> run.society_id == society_id end)
          |> Enum.map(& &1.id)
          |> MapSet.new()

        # Filter artifacts by society run_ids
        state.artifacts
        |> Map.values()
        |> Enum.filter(fn artifact ->
          MapSet.member?(society_run_ids, artifact.run_id)
        end)
        |> Enum.map(fn artifact ->
          %{
            artifact_id: artifact.id,
            run_id: artifact.run_id,
            society_id: society_id,
            type: artifact.type,
            created_at: artifact.created_at,
            metadata: artifact.metadata
          }
        end)
    end
  end

  ## Runtime Management

  @doc """
  Starts the runtime coordinator for a society.

  This starts a GenServer process that coordinates the society's activities,
  manages IRC channel connections, integrates with the Blackboard, and
  handles investigation lifecycles.

  ## Examples

      iex> start_runtime(society_id)
      {:ok, pid}

  """
  @spec start_runtime(binary()) :: {:ok, pid()} | {:error, term()}
  def start_runtime(society_id) do
    case get_society!(society_id) do
      %Society{} = society ->
        # Register and start coordinator
        case SocietyRegistry.register_society(society_id) do
          {:ok, _pid} ->
            # Start coordinator process
            child_spec = {Coordinator, society: society}

            case SocietySupervisor.start_coordinator(child_spec) do
              {:ok, pid} ->
                # Update society status
                update_society(society, %{
                  status: :active,
                  last_active_at: DateTime.utc_now() |> DateTime.truncate(:second)
                })

                # Emit telemetry
                :telemetry.execute(
                  [:prismatic, :societies, :runtime, :started],
                  %{count: 1},
                  %{society_id: society_id}
                )

                {:ok, pid}

              error ->
                error
            end

          error ->
            error
        end

      nil ->
        {:error, :society_not_found}
    end
  end

  @doc """
  Stops the runtime coordinator for a society.
  """
  @spec stop_runtime(binary()) :: :ok
  def stop_runtime(society_id) do
    case SocietyRegistry.lookup_society(society_id) do
      {:ok, pid} ->
        SocietySupervisor.stop_coordinator(pid)
        SocietyRegistry.unregister_society(society_id)

        # Update society status
        case Repo.get(Society, society_id) do
          nil -> :ok
          society -> update_society(society, %{status: :idle})
        end

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :societies, :runtime, :stopped],
          %{count: 1},
          %{society_id: society_id}
        )

        :ok

      {:error, :not_found} ->
        :ok
    end
  end

  @doc """
  Dispatches an event to a society's runtime coordinator.
  """
  @spec dispatch(binary(), map()) :: :ok | {:error, term()}
  def dispatch(society_id, event) do
    case SocietyRegistry.lookup_society(society_id) do
      {:ok, pid} ->
        GenServer.cast(pid, {:dispatch_event, event})
        :ok

      {:error, :not_found} ->
        {:error, :society_not_running}
    end
  end

  ## Investigation Management

  @doc """
  Starts an investigation for a society.

  Creates a new task with investigation-specific parameters and starts
  the investigation workflow through the society's runtime coordinator.

  ## Parameters

  - `society_id` - ID of the society to handle the investigation
  - `params` - Investigation parameters including:
    - `:topic` - Investigation topic/title
    - `:target` - Investigation target (person, company, etc.)
    - `:scope` - List of investigation areas
    - `:priority` - Investigation priority (:critical, :high, :normal, :low)
    - `:deadline` - Optional deadline

  ## Returns

  - `{:ok, investigation_id}` - Investigation started successfully
  - `{:error, reason}` - Failed to start investigation

  ## Examples

      {:ok, investigation_id} = Societies.start_investigation(society_id, %{
        topic: "Corporate Intelligence Gathering",
        target: "Acme Corporation",
        scope: ["financial", "legal", "operational", "personnel"],
        priority: :high
      })

  """
  @spec start_investigation(binary(), map()) :: {:ok, binary()} | {:error, term()}
  def start_investigation(society_id, params) do
    case get_society!(society_id) do
      %Society{} = society ->
        # Create investigation task
        task_attrs = %{
          title: Map.get(params, :topic) || "Investigation",
          description: "Investigation of #{Map.get(params, :target) || "unknown target"}",
          priority: Map.get(params, :priority) || :normal,
          requirements: %{
            type: "investigation",
            target: Map.get(params, :target),
            scope: Map.get(params, :scope) || [],
            deadline: Map.get(params, :deadline)
          }
        }

        case create_task(society, task_attrs) do
          {:ok, task} ->
            # Start investigation through runtime coordinator
            investigation_event = %{
              type: :start_investigation,
              task_id: task.id,
              params: params
            }

            case dispatch(society_id, investigation_event) do
              :ok ->
                {:ok, task.id}

              error ->
                # Clean up task if dispatch failed
                Repo.delete(task)
                error
            end

          error ->
            error
        end

      nil ->
        {:error, :society_not_found}
    end
  end

  @doc """
  Completes an investigation and stores the final report.
  """
  @spec complete_investigation(binary(), map()) :: {:ok, SocietyTask.t()} | {:error, term()}
  def complete_investigation(investigation_id, report) do
    case Repo.get(SocietyTask, investigation_id) do
      nil ->
        {:error, :investigation_not_found}

      task ->
        # Update task with results
        task
        |> SocietyTask.changeset(%{
          status: :completed,
          result: report,
          progress_percentage: 100,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })
        |> Repo.update()
        |> case do
          {:ok, completed_task} = result ->
            # Emit telemetry
            :telemetry.execute(
              [:prismatic, :societies, :investigation, :completed],
              %{count: 1},
              %{society_id: task.society_id, investigation_id: investigation_id}
            )

            # Publish event
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "societies:#{task.society_id}",
              {:investigation_completed, completed_task}
            )

            result

          error ->
            error
        end
    end
  end

  @doc """
  Stores a report artifact for an investigation.
  """
  @spec store_report(binary(), map()) :: {:ok, SocietyArtifact.t()} | {:error, term()}
  def store_report(investigation_id, report_data) do
    # Find the latest run for this investigation
    case from(r in SocietyRun,
           where: r.task_id == ^investigation_id,
           order_by: [desc: r.run_number],
           limit: 1
         )
         |> Repo.one() do
      nil ->
        {:error, :no_run_found}

      run ->
        # Create report artifact
        %SocietyArtifact{}
        |> SocietyArtifact.changeset(%{
          run_id: run.id,
          name: "investigation_report.md",
          type: :report,
          description: "Investigation report",
          content: Map.get(report_data, :content) || "",
          metadata: Map.drop(report_data, [:content])
        })
        |> Repo.insert()
    end
  end

  ## Channel Management (for IRC integration)

  @doc """
  Creates a communication channel for a society.
  """
  @spec create_channel(Society.t(), map()) :: {:ok, map()} | {:error, term()}
  def create_channel(%Society{} = society, attrs) do
    # For now, return a virtual channel structure
    # In full implementation, this would integrate with IRC system
    channel = %{
      id: Ecto.UUID.generate(),
      society_id: society.id,
      slug: Map.get(attrs, :slug) || "general",
      name: Map.get(attrs, :name) || "General",
      kind: Map.get(attrs, :kind, :general),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :channel, :created],
      %{count: 1},
      %{society_id: society.id, channel_slug: channel.slug}
    )

    {:ok, channel}
  end

  @doc """
  Posts a message to a society channel.
  """
  @spec post_message(map(), String.t(), map()) :: {:ok, map()} | {:error, term()}
  def post_message(channel, author, payload) do
    # For now, return a virtual message structure
    # In full implementation, this would integrate with IRC system
    message = %{
      id: Ecto.UUID.generate(),
      channel_id: channel.id,
      author: author,
      payload: payload,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :societies, :message, :posted],
      %{count: 1},
      %{society_id: channel.society_id, channel_id: channel.id}
    )

    # Publish event
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "societies:#{channel.society_id}:channels:#{channel.slug}",
      {:message_posted, message}
    )

    {:ok, message}
  end

  ## Statistics and Monitoring

  @doc """
  Gets comprehensive statistics for all societies.
  """
  @spec get_stats() :: map()
  def get_stats do
    societies = list_societies()
    active_societies = list_active_societies()

    # Get task statistics
    task_stats =
      from(t in SocietyTask,
        select: %{
          total: count(t.id),
          completed: count(t.id) |> filter(t.status == :completed),
          failed: count(t.id) |> filter(t.status == :failed),
          in_progress: count(t.id) |> filter(t.status == :in_progress)
        }
      )
      |> Repo.one()

    # Get member statistics
    member_stats =
      from(m in SocietyMember,
        select: %{
          total: count(m.id),
          active: count(m.id) |> filter(m.status == :active)
        }
      )
      |> Repo.one()

    %{
      total_societies: length(societies),
      active_societies: length(active_societies),
      societies_by_type:
        Enum.group_by(societies, & &1.type)
        |> Enum.map(fn {type, list} -> {type, length(list)} end)
        |> Map.new(),
      task_stats: task_stats || %{total: 0, completed: 0, failed: 0, in_progress: 0},
      member_stats: member_stats || %{total: 0, active: 0},
      runtime_societies: SocietyRegistry.list_running_societies()
    }
  end

  @doc """
  Gets detailed statistics for a specific society.
  """
  @spec get_society_stats(binary()) :: map()
  def get_society_stats(society_id) do
    society = get_society!(society_id)
    members = list_members(society)
    tasks = list_tasks(society)

    %{
      society: society,
      member_count: length(members),
      members_by_role:
        Enum.group_by(members, & &1.role)
        |> Enum.map(fn {role, list} -> {role, length(list)} end)
        |> Map.new(),
      task_count: length(tasks),
      tasks_by_status:
        Enum.group_by(tasks, & &1.status)
        |> Enum.map(fn {status, list} -> {status, length(list)} end)
        |> Map.new(),
      runtime_status:
        case SocietyRegistry.lookup_society(society_id) do
          {:ok, _pid} -> :running
          {:error, :not_found} -> :stopped
        end
    }
  end

  ## Private Helpers

  @doc """
  Returns an `%Ecto.Changeset{}` for tracking society changes.

  ## Examples

      iex> change_society(society)
      %Ecto.Changeset{data: %Society{}}

  """
  @spec change_society(Society.t(), map()) :: Ecto.Changeset.t()
  def change_society(%Society{} = society, attrs \\ %{}) do
    Society.changeset(society, attrs)
  end
end
