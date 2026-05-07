defmodule Prismatic.Issues do
  @moduledoc """
  AIAD Issue Tracking System - Automatic extraction, management, and synchronization.

  ## Overview

  The Prismatic Issues module provides comprehensive issue tracking capabilities:

  - **Automatic Extraction**: Extract issues from text, specs, prompts
  - **State Machine**: Automatic state transitions with dependencies
  - **Pipeline Integration**: Trigger pipelines on status changes
  - **External Sync**: Bidirectional sync with GitHub, GitLab, Jira, Linear
  - **Telemetry**: Full observability with metrics and events
  - **Webhooks**: HTTP callbacks for external integrations

  ## Quick Start

      # Start the issue tracking system
      {:ok, _} = Prismatic.Issues.start()

      # Extract issues from text
      {:ok, issues} = Prismatic.Issues.extract(text)

      # Start working on an issue
      {:ok, issue} = Prismatic.Issues.start_issue("L1.2.3")

      # Update progress
      {:ok, issue} = Prismatic.Issues.update_progress("L1.2.3", 75)

      # Complete an issue
      {:ok, issue} = Prismatic.Issues.complete_issue("L1.2.3")

      # Sync to GitHub
      {:ok, results} = Prismatic.Issues.sync(:github)

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────┐
  │                    Prismatic.Issues                          │
  ├─────────────────────────────────────────────────────────────┤
  │                                                              │
  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐       │
  │  │  Extractor   │  │   Tracker    │  │  Pipeline    │       │
  │  │              │  │  (GenServer) │  │ Integration  │       │
  │  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘       │
  │         │                 │                 │                │
  │         └────────┬────────┴────────┬────────┘                │
  │                  │                 │                         │
  │           ┌──────▼───────┐  ┌──────▼───────┐                 │
  │           │   Adapters   │  │   Webhook    │                 │
  │           │ (GitHub, etc)│  │   (HTTP)     │                 │
  │           └──────────────┘  └──────────────┘                 │
  │                                                              │
  │  ┌──────────────────────────────────────────────────────┐   │
  │  │                    Telemetry                          │   │
  │  └──────────────────────────────────────────────────────┘   │
  └─────────────────────────────────────────────────────────────┘
  ```

  ## Modules

  - `Prismatic.Issues.Issue` - Issue schema and state machine
  - `Prismatic.Issues.Extractor` - Text to issues extraction
  - `Prismatic.Issues.Tracker` - GenServer-based tracking
  - `Prismatic.Issues.PipelineIntegration` - Pipeline triggers
  - `Prismatic.Issues.Adapters.*` - External system adapters
  - `Prismatic.Issues.Telemetry` - Metrics and events
  - `Prismatic.Issues.Webhook` - HTTP webhooks

  ## Configuration

      config :prismatic, Prismatic.Issues,
        auto_start: true,
        extraction_mode: :hybrid,
        external_systems: [
          github: [enabled: true, owner: "org", repo: "repo"]
        ],
        webhooks: [
          enabled: true,
          url: "https://hooks.example.com"
        ],
        telemetry: [
          enabled: true
        ]

  ## Mix Tasks

      mix issues extract spec.md    # Extract issues from file
      mix issues list               # List all issues
      mix issues start L1.2.3       # Start working on issue
      mix issues progress L1.2.3 75 # Update progress
      mix issues complete L1.2.3    # Complete issue
      mix issues sync github        # Sync to GitHub
      mix issues report             # Generate report

  ## AIAD Integration

  Agent: `issue-tracking-specialist`
  Command: `/issues`
  Pipeline: `issue-*.pipe`
  """

  alias Prismatic.Issues.{Issue, PipelineIntegration, Telemetry, Tracker, Webhook}

  @doc """
  Starts the issue tracking system.

  Starts all necessary processes:
  - Tracker (GenServer)
  - PipelineIntegration
  - Webhook (if enabled)
  - Attaches telemetry handlers
  """
  @spec start(keyword()) :: {:ok, [pid()]} | {:error, term()}
  def start(opts \\ []) do
    children = [
      {Tracker, opts},
      {PipelineIntegration, opts}
    ]

    # Add webhook if enabled
    children =
      if Application.get_env(:prismatic, Webhook, [])[:enabled] do
        children ++ [{Webhook, opts}]
      else
        children
      end

    # Attach telemetry
    Telemetry.attach()

    # Start processes
    results =
      Enum.map(children, fn {module, child_opts} ->
        case module.start_link(child_opts) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          error -> error
        end
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if errors == [] do
      pids = Enum.map(results, fn {:ok, pid} -> pid end)
      {:ok, pids}
    else
      {:error, errors}
    end
  end

  @doc """
  Extracts issues from text.

  ## Options

  - `:mode` - Extraction mode (:pattern, :llm, :hybrid). Default: :hybrid
  - `:source` - Source identifier for tracking
  - `:auto_start` - Auto-start first issue. Default: false

  ## Examples

      {:ok, issues} = Prismatic.Issues.extract("1. Task one\\n2. Task two")
      {:ok, issues} = Prismatic.Issues.extract(File.read!("spec.md"), mode: :hybrid)
  """
  @spec extract(String.t(), keyword()) :: {:ok, [Issue.t()]} | {:error, term()}
  def extract(text, opts \\ []) do
    Tracker.create_from_text(text, opts)
  end

  @doc """
  Creates a single issue.
  """
  @spec create_issue(map()) :: {:ok, Issue.t()} | {:error, term()}
  def create_issue(attrs) do
    Tracker.create_issue(attrs)
  end

  @doc """
  Gets an issue by ID or hierarchical ID.
  """
  @spec get_issue(String.t()) :: {:ok, Issue.t()} | {:error, :not_found}
  def get_issue(id) do
    if Issue.valid_hierarchical_id?(id) do
      Tracker.get_by_hierarchical_id(id)
    else
      Tracker.get_issue(id)
    end
  end

  @doc """
  Lists issues with optional filters.

  ## Filters

  - `:status` - Filter by status
  - `:priority` - Filter by priority
  - `:labels` - Filter by labels
  - `:assignee` - Filter by assignee
  """
  @spec list_issues(keyword()) :: [Issue.t()]
  def list_issues(filters \\ []) do
    Tracker.list_issues(filters)
  end

  @doc """
  Starts working on an issue (transitions to in_progress).
  """
  @spec start_issue(String.t()) :: {:ok, Issue.t()} | {:error, term()}
  def start_issue(id) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.start_issue(issue.id)
    end
  end

  @doc """
  Updates issue progress percentage.
  """
  @spec update_progress(String.t(), non_neg_integer()) :: {:ok, Issue.t()} | {:error, term()}
  def update_progress(id, percent) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.update_progress(issue.id, percent)
    end
  end

  @doc """
  Completes an issue.
  """
  @spec complete_issue(String.t()) :: {:ok, Issue.t()} | {:error, term()}
  def complete_issue(id) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.complete_issue(issue.id)
    end
  end

  @doc """
  Blocks an issue with specified blockers.
  """
  @spec block_issue(String.t(), [String.t()]) :: {:ok, Issue.t()} | {:error, term()}
  def block_issue(id, blocker_ids) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.block_issue(issue.id, blocker_ids)
    end
  end

  @doc """
  Adds a comment to an issue.
  """
  @spec add_comment(String.t(), String.t(), keyword()) :: {:ok, Issue.t()} | {:error, term()}
  def add_comment(id, comment, opts \\ []) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.add_comment(issue.id, comment, opts)
    end
  end

  @doc """
  Updates issue fields.
  """
  @spec update_issue(String.t(), map()) :: {:ok, Issue.t()} | {:error, term()}
  def update_issue(id, updates) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.update_issue(issue.id, updates)
    end
  end

  @doc """
  Transitions issue via event.

  ## Events

  - `:start` - todo → in_progress
  - `:block` - in_progress → blocked
  - `:unblock` - blocked → ready
  - `:submit_review` - in_progress → review
  - `:approve` - review → done
  - `:reject` - review → in_progress
  - `:complete` - in_progress → done
  - `:cancel` - any → cancelled
  - `:reopen` - cancelled → todo
  """
  @spec transition_issue(String.t(), atom()) :: {:ok, Issue.t()} | {:error, term()}
  def transition_issue(id, event) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.transition_issue(issue.id, event)
    end
  end

  @doc """
  Syncs issues to external system.

  ## Systems

  - `:github` - GitHub Issues
  - `:gitlab` - GitLab Issues
  - `:jira` - Jira Issues
  - `:linear` - Linear Issues
  """
  @spec sync(atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def sync(system, opts \\ []) do
    Tracker.sync_to_external(system, opts)
  end

  @doc """
  Gets tracker statistics.
  """
  @spec stats() :: map()
  def stats do
    Tracker.stats()
  end

  @doc """
  Subscribes to issue events.
  """
  @spec subscribe(String.t() | :all) :: :ok
  def subscribe(issue_id_or_all \\ :all) do
    Tracker.subscribe(issue_id_or_all)
  end

  @doc """
  Unsubscribes from issue events.
  """
  @spec unsubscribe(String.t() | :all) :: :ok
  def unsubscribe(issue_id_or_all \\ :all) do
    Tracker.unsubscribe(issue_id_or_all)
  end

  @doc """
  Triggers a pipeline for an issue.
  """
  @spec trigger_pipeline(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  def trigger_pipeline(id, pipeline_id) do
    with {:ok, issue} <- get_issue(id) do
      Tracker.trigger_pipeline(issue.id, pipeline_id)
    end
  end

  @doc """
  Sends a webhook for an issue event.
  """
  @spec send_webhook(atom(), Issue.t() | map(), map()) :: :ok | {:error, term()}
  def send_webhook(event, issue_or_data, metadata \\ %{}) do
    Webhook.send(event, issue_or_data, metadata)
  end

  @doc """
  Gets list of telemetry events.
  """
  @spec telemetry_events() :: [list()]
  def telemetry_events do
    Telemetry.events()
  end
end
