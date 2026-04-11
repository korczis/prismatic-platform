defmodule Prismatic.Autonomous.GitLabIntegration do
  @moduledoc """
  GitLab Integration for Autonomous Coordinator.

  Provides seamless integration between the AutonomousCoordinator and GitLab for:
  - Issue creation when problems are detected
  - Issue tracking and updates during healing
  - Merge request creation for evolution changes
  - Pipeline status monitoring
  - Session tracking with GitLab issues

  ## Configuration

  ```elixir
  config :prismatic, Prismatic.Autonomous.GitLabIntegration,
    enabled: true,
    project_id: "korczis/prismatic-platform",
    token: System.get_env("GITLAB_TOKEN"),
    base_url: "https://gitlab.com/api/v4",
    labels: ["autonomous", "autoheal", "autoevolve"],
    assignee: nil
  ```

  ## Integration Points

  1. **Issue Tracking**: Creates GitLab issues for detected problems
  2. **Session Tracking**: Links Claude Code sessions to GitLab issues
  3. **Evolution Tracking**: Documents evolution cycles in issues
  4. **Pipeline Integration**: Monitors CI/CD pipeline status

  ## Usage

  ```elixir
  # Create issue for detected problem
  {:ok, issue} = GitLabIntegration.create_healing_issue(%{
    title: "AutoHeal: Compilation warnings detected",
    description: "Detected 5 compilation warnings in prismatic_web",
    severity: :medium,
    health_score: 75
  })

  # Update issue with healing progress
  :ok = GitLabIntegration.update_issue_progress(issue.iid, %{
    status: :in_progress,
    fixes_applied: 3,
    remaining: 2
  })

  # Close issue when healed
  :ok = GitLabIntegration.close_issue(issue.iid, %{
    resolution: :healed,
    duration_ms: 15_000,
    improvements: ["Fixed 5 warnings", "Added @impl annotations"]
  })
  ```
  """

  use GenServer
  require Logger

  @vsn "1.0.0"

  @default_base_url "https://gitlab.com/api/v4"
  @default_labels ["autonomous", "platform-health"]
  @request_timeout 30_000

  @type issue_severity :: :low | :medium | :high | :critical
  @type issue_status :: :open | :in_progress | :resolved | :closed

  @type gitlab_config :: %{
          enabled: boolean(),
          project_id: String.t(),
          token: String.t() | nil,
          base_url: String.t(),
          labels: [String.t()],
          assignee: String.t() | nil
        }

  @type issue_params :: %{
          title: String.t(),
          description: String.t(),
          severity: issue_severity(),
          health_score: non_neg_integer(),
          labels: [String.t()] | nil
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the GitLab Integration GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Check if GitLab integration is available and configured.
  """
  @spec available?() :: boolean()
  def available? do
    case GenServer.call(__MODULE__, :check_availability, 15_000) do
      {:ok, true} -> true
      _ -> false
    end
  catch
    :exit, _ -> false
  end

  @doc """
  Create a new issue for a healing event.
  """
  @spec create_healing_issue(issue_params()) :: {:ok, map()} | {:error, term()}
  def create_healing_issue(params) do
    GenServer.call(__MODULE__, {:create_healing_issue, params}, @request_timeout)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  @doc """
  Create a new issue for an evolution event.
  """
  @spec create_evolution_issue(issue_params()) :: {:ok, map()} | {:error, term()}
  def create_evolution_issue(params) do
    GenServer.call(__MODULE__, {:create_evolution_issue, params}, @request_timeout)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  @doc """
  Update an existing issue with progress.
  """
  @spec update_issue_progress(integer(), map()) :: :ok | {:error, term()}
  def update_issue_progress(issue_iid, progress) do
    GenServer.call(__MODULE__, {:update_issue_progress, issue_iid, progress}, @request_timeout)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  @doc """
  Close an issue with resolution details.
  """
  @spec close_issue(integer(), map()) :: :ok | {:error, term()}
  def close_issue(issue_iid, resolution) do
    GenServer.call(__MODULE__, {:close_issue, issue_iid, resolution}, @request_timeout)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  @doc """
  Get status of recent autonomous issues.
  """
  @spec get_autonomous_issues(keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_autonomous_issues(opts \\ []) do
    GenServer.call(__MODULE__, {:get_autonomous_issues, opts}, @request_timeout)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  @doc """
  Create a session tracking issue for the current Claude Code session.
  """
  @spec create_session_issue(map()) :: {:ok, map()} | {:error, term()}
  def create_session_issue(session_info) do
    GenServer.call(__MODULE__, {:create_session_issue, session_info}, @request_timeout)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  @doc """
  Get integration status and metrics.
  """
  @spec get_status() :: {:ok, map()} | {:error, term()}
  def get_status do
    GenServer.call(__MODULE__, :get_status, 15_000)
  catch
    :exit, _ -> {:error, :gitlab_not_available}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl GenServer
  def init(opts) do
    Logger.info("[GitLabIntegration] Initializing GitLab integration")

    config = load_config(opts)

    state = %{
      config: config,
      available: false,
      last_check: nil,
      metrics: %{
        issues_created: 0,
        issues_closed: 0,
        issues_updated: 0,
        api_calls: 0,
        api_errors: 0
      },
      cache: %{
        issues: [],
        last_refresh: nil
      }
    }

    # Check availability after init
    send(self(), :check_availability)

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:check_availability, _from, state) do
    config = Map.get(state, :config, %{})
    available = check_gitlab_availability(config)
    {:reply, {:ok, available}, %{state | available: available, last_check: DateTime.utc_now()}}
  end

  @impl GenServer
  def handle_call({:create_healing_issue, params}, _from, state) do
    config = Map.get(state, :config, %{})
    metrics = Map.get(state, :metrics, %{})

    if Map.get(state, :available, false) and Map.get(config, :enabled, false) do
      case do_create_issue(config, :healing, params) do
        {:ok, issue} ->
          new_metrics = Map.update!(metrics, :issues_created, &(&1 + 1))
          {:reply, {:ok, issue}, %{state | metrics: new_metrics}}

        {:error, reason} = error ->
          new_metrics = Map.update!(metrics, :api_errors, &(&1 + 1))
          Logger.warning("[GitLabIntegration] Failed to create healing issue: #{inspect(reason)}")
          {:reply, error, %{state | metrics: new_metrics}}
      end
    else
      {:reply, {:error, :gitlab_not_available}, state}
    end
  end

  @impl GenServer
  def handle_call({:create_evolution_issue, params}, _from, state) do
    config = Map.get(state, :config, %{})
    metrics = Map.get(state, :metrics, %{})

    if Map.get(state, :available, false) and Map.get(config, :enabled, false) do
      case do_create_issue(config, :evolution, params) do
        {:ok, issue} ->
          new_metrics = Map.update!(metrics, :issues_created, &(&1 + 1))
          {:reply, {:ok, issue}, %{state | metrics: new_metrics}}

        {:error, reason} = error ->
          new_metrics = Map.update!(metrics, :api_errors, &(&1 + 1))

          Logger.warning(
            "[GitLabIntegration] Failed to create evolution issue: #{inspect(reason)}"
          )

          {:reply, error, %{state | metrics: new_metrics}}
      end
    else
      {:reply, {:error, :gitlab_not_available}, state}
    end
  end

  @impl GenServer
  def handle_call({:update_issue_progress, issue_iid, progress}, _from, state) do
    config = Map.get(state, :config, %{})
    metrics = Map.get(state, :metrics, %{})

    if Map.get(state, :available, false) and Map.get(config, :enabled, false) do
      case do_update_issue(config, issue_iid, progress) do
        :ok ->
          new_metrics = Map.update!(metrics, :issues_updated, &(&1 + 1))
          {:reply, :ok, %{state | metrics: new_metrics}}

        {:error, reason} = error ->
          new_metrics = Map.update!(metrics, :api_errors, &(&1 + 1))
          Logger.warning("[GitLabIntegration] Failed to update issue: #{inspect(reason)}")
          {:reply, error, %{state | metrics: new_metrics}}
      end
    else
      {:reply, {:error, :gitlab_not_available}, state}
    end
  end

  @impl GenServer
  def handle_call({:close_issue, issue_iid, resolution}, _from, state) do
    config = Map.get(state, :config, %{})
    metrics = Map.get(state, :metrics, %{})

    if Map.get(state, :available, false) and Map.get(config, :enabled, false) do
      case do_close_issue(config, issue_iid, resolution) do
        :ok ->
          new_metrics =
            metrics
            |> Map.update!(:issues_closed, &(&1 + 1))
            |> Map.update!(:issues_updated, &(&1 + 1))

          {:reply, :ok, %{state | metrics: new_metrics}}

        {:error, reason} = error ->
          new_metrics = Map.update!(metrics, :api_errors, &(&1 + 1))
          Logger.warning("[GitLabIntegration] Failed to close issue: #{inspect(reason)}")
          {:reply, error, %{state | metrics: new_metrics}}
      end
    else
      {:reply, {:error, :gitlab_not_available}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_autonomous_issues, opts}, _from, state) do
    config = Map.get(state, :config, %{})
    metrics = Map.get(state, :metrics, %{})
    cache = Map.get(state, :cache, %{})

    if Map.get(state, :available, false) and Map.get(config, :enabled, false) do
      case do_get_issues(config, opts) do
        {:ok, issues} ->
          new_metrics = Map.update!(metrics, :api_calls, &(&1 + 1))
          new_cache = Map.merge(cache, %{issues: issues, last_refresh: DateTime.utc_now()})
          {:reply, {:ok, issues}, %{state | metrics: new_metrics, cache: new_cache}}

        {:error, reason} = error ->
          new_metrics = Map.update!(metrics, :api_errors, &(&1 + 1))
          Logger.warning("[GitLabIntegration] Failed to get issues: #{inspect(reason)}")
          {:reply, error, %{state | metrics: new_metrics}}
      end
    else
      {:reply, {:error, :gitlab_not_available}, state}
    end
  end

  @impl GenServer
  def handle_call({:create_session_issue, session_info}, _from, state) do
    config = Map.get(state, :config, %{})
    metrics = Map.get(state, :metrics, %{})

    if Map.get(state, :available, false) and Map.get(config, :enabled, false) do
      case do_create_session_issue(config, session_info) do
        {:ok, issue} ->
          new_metrics = Map.update!(metrics, :issues_created, &(&1 + 1))
          {:reply, {:ok, issue}, %{state | metrics: new_metrics}}

        {:error, reason} = error ->
          new_metrics = Map.update!(metrics, :api_errors, &(&1 + 1))
          Logger.warning("[GitLabIntegration] Failed to create session issue: #{inspect(reason)}")
          {:reply, error, %{state | metrics: new_metrics}}
      end
    else
      {:reply, {:error, :gitlab_not_available}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    config = Map.get(state, :config, %{})
    cache = Map.get(state, :cache, %{})

    status = %{
      available: Map.get(state, :available, false),
      enabled: Map.get(config, :enabled, false),
      project_id: Map.get(config, :project_id, ""),
      last_check: Map.get(state, :last_check, nil),
      metrics: Map.get(state, :metrics, %{}),
      cache_size: length(Map.get(cache, :issues, [])),
      cache_age:
        case Map.get(cache, :last_refresh) do
          nil -> nil
          last_refresh -> DateTime.diff(DateTime.utc_now(), last_refresh, :second)
        end
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_info(:check_availability, state) do
    config = Map.get(state, :config, %{})
    available = check_gitlab_availability(config)
    {:noreply, %{state | available: available, last_check: DateTime.utc_now()}}
  end

  @impl GenServer
  def handle_info(msg, state) do
    Logger.debug("[GitLabIntegration] Received unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp load_config(opts) do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %{
      enabled: Keyword.get(opts, :enabled, Keyword.get(app_config, :enabled, true)),
      project_id:
        Keyword.get(
          opts,
          :project_id,
          Keyword.get(app_config, :project_id, "korczis/prismatic-platform")
        ),
      token:
        Keyword.get(opts, :token, Keyword.get(app_config, :token, System.get_env("GITLAB_TOKEN"))),
      base_url:
        Keyword.get(opts, :base_url, Keyword.get(app_config, :base_url, @default_base_url)),
      labels: Keyword.get(opts, :labels, Keyword.get(app_config, :labels, @default_labels)),
      assignee: Keyword.get(opts, :assignee, Keyword.get(app_config, :assignee, nil))
    }
  end

  defp check_gitlab_availability(config) do
    if Map.get(config, :enabled) and Map.get(config, :token) do
      # Check if we can reach GitLab API
      case http_get(config, "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}") do
        {:ok, %{status: 200}} -> true
        _ -> false
      end
    else
      false
    end
  end

  defp do_create_issue(config, type, params) do
    labels =
      Map.get(config, :labels, []) ++
        [
          "autonomous-#{type}",
          "severity-#{Map.get(params, :severity, "unknown")}",
          "health-#{Map.get(params, :health_score, 0)}"
        ]

    body = %{
      title: format_issue_title(type, params),
      description: format_issue_description(type, params),
      labels: Enum.join(labels, ",")
    }

    body =
      if Map.get(config, :assignee) do
        Map.put(body, :assignee_ids, [Map.get(config, :assignee)])
      else
        body
      end

    case http_post(
           config,
           "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}/issues",
           body
         ) do
      {:ok, %{status: 201, body: issue}} ->
        {:ok, issue}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_update_issue(config, issue_iid, progress) do
    note = format_progress_note(progress)

    case http_post(
           config,
           "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}/issues/#{issue_iid}/notes",
           %{body: note}
         ) do
      {:ok, %{status: 201}} -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:api_error, status, body}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp do_close_issue(config, issue_iid, resolution) do
    note = format_resolution_note(resolution)

    # Add closing note
    http_post(
      config,
      "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}/issues/#{issue_iid}/notes",
      %{body: note}
    )

    # Close the issue
    case http_put(
           config,
           "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}/issues/#{issue_iid}",
           %{state_event: "close"}
         ) do
      {:ok, %{status: 200}} -> :ok
      {:ok, %{status: status, body: body}} -> {:error, {:api_error, status, body}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp do_get_issues(config, opts) do
    limit = Keyword.get(opts, :limit, 20)
    state = Keyword.get(opts, :state, "opened")
    labels = Keyword.get(opts, :labels, "autonomous")

    query =
      URI.encode_query(%{
        state: state,
        labels: labels,
        per_page: limit,
        order_by: "created_at",
        sort: "desc"
      })

    case http_get(
           config,
           "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}/issues?#{query}"
         ) do
      {:ok, %{status: 200, body: issues}} -> {:ok, issues}
      {:ok, %{status: status, body: body}} -> {:error, {:api_error, status, body}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp do_create_session_issue(config, session_info) do
    labels = Map.get(config, :labels, []) ++ ["session-tracking", "claude-code"]

    body = %{
      title:
        "[Session] #{Map.get(session_info, :title, "Claude Code Session")} - #{Date.utc_today()}",
      description: format_session_description(session_info),
      labels: Enum.join(labels, ",")
    }

    case http_post(
           config,
           "/projects/#{URI.encode_www_form(Map.get(config, :project_id))}/issues",
           body
         ) do
      {:ok, %{status: 201, body: issue}} -> {:ok, issue}
      {:ok, %{status: status, body: body}} -> {:error, {:api_error, status, body}}
      {:error, reason} -> {:error, reason}
    end
  end

  defp format_issue_title(:healing, params) do
    severity_emoji =
      case Map.get(params, :severity) do
        :critical -> "🔴"
        :high -> "🟠"
        :medium -> "🟡"
        :low -> "🟢"
        _ -> "⚪"
      end

    "#{severity_emoji} [AutoHeal] #{Map.get(params, :title, "Unknown Issue")}"
  end

  defp format_issue_title(:evolution, params) do
    "🧬 [AutoEvolve] #{Map.get(params, :title, "Evolution Event")}"
  end

  defp format_issue_description(type, params) do
    """
    ## Autonomous #{String.capitalize(to_string(type))} Event

    **Detected**: #{DateTime.utc_now()}
    **Health Score**: #{Map.get(params, :health_score, 0)}/100
    **Severity**: #{Map.get(params, :severity, "unknown")}

    ### Description

    #{Map.get(params, :description, "No description provided")}

    ### Autonomous Coordinator Status

    - Type: #{type}
    - Auto-triggered: true
    - Human intervention: not required

    ---
    *This issue was automatically created by the Prismatic Autonomous Coordinator.*
    """
  end

  defp format_progress_note(progress) do
    """
    ## Progress Update

    **Status**: #{Map.get(progress, :status, "in_progress")}
    **Fixes Applied**: #{Map.get(progress, :fixes_applied, 0)}
    **Remaining**: #{Map.get(progress, :remaining, "unknown")}
    **Timestamp**: #{DateTime.utc_now()}

    #{if Map.get(progress, :details), do: "### Details\n#{Map.get(progress, :details, "")}", else: ""}
    """
  end

  defp format_resolution_note(resolution) do
    """
    ## Resolution

    **Status**: #{Map.get(resolution, :resolution, "resolved")}
    **Duration**: #{Map.get(resolution, :duration_ms, 0)}ms
    **Timestamp**: #{DateTime.utc_now()}

    ### Improvements
    #{Enum.map_join(Map.get(resolution, :improvements, []), "\n", &"- #{&1}")}

    ---
    *Automatically resolved by Prismatic Autonomous Coordinator.*
    """
  end

  defp format_session_description(session_info) do
    """
    ## Claude Code Session Tracking

    **Started**: #{Map.get(session_info, :started_at, DateTime.utc_now())}
    **Type**: #{Map.get(session_info, :type, "development")}
    **Authority**: #{Map.get(session_info, :authority, "standard")}

    ### Objectives

    #{Map.get(session_info, :objectives, "Session objectives will be updated as work progresses.")}

    ### Progress

    - [ ] Session started
    - [ ] Work in progress
    - [ ] Session completed

    ---
    *Tracked by Prismatic Autonomous Coordinator.*
    """
  end

  # HTTP helpers using Finch or fallback
  defp http_get(config, path) do
    url = "#{Map.get(config, :base_url)}#{path}"
    headers = [{"PRIVATE-TOKEN", Map.get(config, :token)}, {"Content-Type", "application/json"}]

    try do
      case Finch.build(:get, url, headers) |> Finch.request(Prismatic.Finch) do
        {:ok, %Finch.Response{status: status, body: body}} ->
          {:ok, %{status: status, body: Jason.decode!(body)}}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e -> {:error, {:http_error, e}}
    end
  end

  defp http_post(config, path, body) do
    url = "#{Map.get(config, :base_url)}#{path}"
    headers = [{"PRIVATE-TOKEN", Map.get(config, :token)}, {"Content-Type", "application/json"}]
    encoded_body = Jason.encode!(body)

    try do
      case Finch.build(:post, url, headers, encoded_body) |> Finch.request(Prismatic.Finch) do
        {:ok, %Finch.Response{status: status, body: resp_body}} ->
          {:ok, %{status: status, body: Jason.decode!(resp_body)}}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e -> {:error, {:http_error, e}}
    end
  end

  defp http_put(config, path, body) do
    url = "#{Map.get(config, :base_url)}#{path}"
    headers = [{"PRIVATE-TOKEN", Map.get(config, :token)}, {"Content-Type", "application/json"}]
    encoded_body = Jason.encode!(body)

    try do
      case Finch.build(:put, url, headers, encoded_body) |> Finch.request(Prismatic.Finch) do
        {:ok, %Finch.Response{status: status, body: resp_body}} ->
          {:ok, %{status: status, body: Jason.decode!(resp_body)}}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      e -> {:error, {:http_error, e}}
    end
  end
end
