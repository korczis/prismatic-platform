defmodule Prismatic.GitLab.MilestoneAutomator do
  @moduledoc """
  Periodic milestone sync, auto-assignment, progress tracking,
  and auto-close for GitLab milestones.

  ## Features

  - Fetches active milestones from GitLab and caches in ETS
  - Auto-assigns issues to milestones based on configurable pattern rules
  - Tracks milestone completion progress (closed / total issues)
  - Auto-closes milestones when all issues are resolved
  - Generates progress reports

  ## Usage

      # Sync milestones from GitLab
      {:ok, milestones} = MilestoneAutomator.sync_milestones()

      # Auto-assign an issue to a milestone
      {:ok, result} = MilestoneAutomator.auto_assign(issue_iid)

      # Get progress for a milestone
      {:ok, progress} = MilestoneAutomator.progress(milestone_id)

      # Check and auto-close completed milestones
      {:ok, closed} = MilestoneAutomator.check_auto_close()

      # Get full report
      {:ok, report} = MilestoneAutomator.report()
  """

  use GenServer
  require Logger

  @ets_table :gitlab_milestones
  @sync_interval :timer.minutes(10)

  @default_rules [
    %{pattern: ~r/perimeter|easm|security.rating/i, milestone_title: "MVP Prismatic Perimeter"},
    %{
      pattern: ~r/sparkline|contract/i,
      milestone_title: "SPARKLINE NEXT Contract Lock"
    },
    %{
      pattern: ~r/vision|image.analysis/i,
      milestone_title: "Vision Analysis Implementation"
    },
    %{
      pattern: ~r/czech.*registry|autocrawl/i,
      milestone_title: "Czech Registry Autocrawler"
    },
    %{pattern: ~r/ai.drift|hr.*decision/i, milestone_title: "AI Drift MVP"},
    %{
      pattern: ~r/hawkeye|owasp|gdpr|rbac/i,
      milestone_title: "Hawkeye Security & Compliance"
    }
  ]

  @type milestone_info :: %{
          id: integer(),
          iid: integer(),
          title: String.t(),
          state: String.t(),
          due_date: Date.t() | nil,
          web_url: String.t() | nil
        }

  @type progress_info :: %{
          milestone: milestone_info(),
          total_issues: non_neg_integer(),
          closed_issues: non_neg_integer(),
          open_issues: non_neg_integer(),
          percent_complete: float()
        }

  @type rule :: %{
          pattern: Regex.t(),
          milestone_title: String.t()
        }

  @type state :: %{
          milestones: %{integer() => milestone_info()},
          rules: [rule()],
          last_sync: DateTime.t() | nil,
          ets_table: atom()
        }

  # --- Client API ---

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Sync milestones from GitLab into local ETS cache.
  """
  @spec sync_milestones() :: {:ok, [milestone_info()]} | {:error, term()}
  def sync_milestones do
    GenServer.call(__MODULE__, :sync_milestones, 30_000)
  end

  @doc """
  Auto-assign an issue to a milestone based on its title matching rules.
  """
  @spec auto_assign(integer(), String.t()) :: {:ok, map()} | {:error, term()}
  def auto_assign(issue_iid, issue_title) do
    GenServer.call(__MODULE__, {:auto_assign, issue_iid, issue_title}, 15_000)
  end

  @doc """
  Get completion progress for a milestone.
  """
  @spec progress(integer()) :: {:ok, progress_info()} | {:error, term()}
  def progress(milestone_id) do
    GenServer.call(__MODULE__, {:progress, milestone_id}, 15_000)
  end

  @doc """
  Check all milestones and auto-close those with 100% completion.
  """
  @spec check_auto_close() :: {:ok, [String.t()]} | {:error, term()}
  def check_auto_close do
    GenServer.call(__MODULE__, :check_auto_close, 30_000)
  end

  @doc """
  Generate a report of all milestones with progress.
  """
  @spec report() :: {:ok, [progress_info()]}
  def report do
    GenServer.call(__MODULE__, :report, 30_000)
  end

  @doc """
  Add a custom auto-assignment rule.
  """
  @spec add_rule(rule()) :: :ok
  def add_rule(rule) do
    GenServer.call(__MODULE__, {:add_rule, rule}, 15_000)
  end

  @doc """
  List current auto-assignment rules.
  """
  @spec list_rules() :: [rule()]
  def list_rules do
    GenServer.call(__MODULE__, :list_rules, 15_000)
  end

  # --- GenServer Callbacks ---

  @impl true
  def init(opts) do
    table = ensure_ets_table()

    rules =
      Keyword.get(opts, :rules) ||
        Application.get_env(:prismatic, __MODULE__, [])
        |> Keyword.get(:rules, @default_rules)

    state = %{
      milestones: %{},
      rules: rules,
      last_sync: nil,
      ets_table: table
    }

    schedule_sync()

    Logger.info("[MilestoneAutomator] Initialized with #{length(rules)} auto-assignment rules")

    {:ok, state}
  end

  @impl true
  def handle_call(:sync_milestones, _from, state) do
    case do_sync_milestones() do
      {:ok, milestones} ->
        milestones_map =
          Map.new(milestones, fn m -> {m.id, m} end)

        Enum.each(milestones, fn m ->
          :ets.insert(@ets_table, {m.id, m})
        end)

        now = DateTime.utc_now() |> DateTime.truncate(:second)
        new_state = %{state | milestones: milestones_map, last_sync: now}

        :telemetry.execute(
          [:prismatic, :gitlab, :milestone, :synced],
          %{count: length(milestones)},
          %{}
        )

        Logger.info("[MilestoneAutomator] Synced #{length(milestones)} milestones")

        {:reply, {:ok, milestones}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:auto_assign, issue_iid, issue_title}, _from, state) do
    matched_rule =
      Enum.find(state.rules, fn rule ->
        Regex.match?(rule.pattern, issue_title)
      end)

    case matched_rule do
      nil ->
        {:reply, {:error, :no_matching_rule}, state}

      rule ->
        milestone = find_milestone_by_title(state.milestones, rule.milestone_title)

        case milestone do
          nil ->
            {:reply, {:error, {:milestone_not_found, rule.milestone_title}}, state}

          milestone ->
            case do_assign_milestone(issue_iid, milestone.id) do
              {:ok, _} ->
                :telemetry.execute(
                  [:prismatic, :gitlab, :milestone, :auto_assigned],
                  %{count: 1},
                  %{issue_iid: issue_iid, milestone_id: milestone.id}
                )

                Logger.info(
                  "[MilestoneAutomator] Assigned issue ##{issue_iid} to milestone '#{milestone.title}'"
                )

                {:reply,
                 {:ok,
                  %{issue_iid: issue_iid, milestone_id: milestone.id, title: milestone.title}},
                 state}

              {:error, reason} ->
                {:reply, {:error, reason}, state}
            end
        end
    end
  end

  @impl true
  def handle_call({:progress, milestone_id}, _from, state) do
    case Map.get(state.milestones, milestone_id) do
      nil ->
        {:reply, {:error, :milestone_not_found}, state}

      milestone ->
        case do_milestone_progress(milestone_id) do
          {:ok, progress} ->
            :telemetry.execute(
              [:prismatic, :gitlab, :milestone, :progress_checked],
              %{percent: progress.percent_complete},
              %{milestone_id: milestone_id}
            )

            {:reply, {:ok, Map.put(progress, :milestone, milestone)}, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call(:check_auto_close, _from, state) do
    closed =
      state.milestones
      |> Map.values()
      |> Enum.filter(fn m -> m.state == "active" end)
      |> Enum.reduce([], fn milestone, acc ->
        case do_milestone_progress(milestone.id) do
          {:ok, %{total_issues: total, closed_issues: closed}}
          when total > 0 and total == closed ->
            case do_close_milestone(milestone.id) do
              {:ok, _} ->
                :telemetry.execute(
                  [:prismatic, :gitlab, :milestone, :auto_closed],
                  %{count: 1},
                  %{milestone_id: milestone.id, title: milestone.title}
                )

                Logger.info("[MilestoneAutomator] Auto-closed milestone '#{milestone.title}'")
                [milestone.title | acc]

              {:error, _} ->
                acc
            end

          _ ->
            acc
        end
      end)

    {:reply, {:ok, closed}, state}
  end

  @impl true
  def handle_call(:report, _from, state) do
    report =
      state.milestones
      |> Map.values()
      |> Enum.sort_by(& &1.title)
      |> Enum.map(fn milestone ->
        case do_milestone_progress(milestone.id) do
          {:ok, progress} ->
            Map.put(progress, :milestone, milestone)

          {:error, _} ->
            %{
              milestone: milestone,
              total_issues: 0,
              closed_issues: 0,
              open_issues: 0,
              percent_complete: 0.0
            }
        end
      end)

    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call({:add_rule, rule}, _from, state) do
    new_state = %{state | rules: state.rules ++ [rule]}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:list_rules, _from, state) do
    {:reply, state.rules, state}
  end

  @impl true
  def handle_info(:sync, state) do
    case do_sync_milestones() do
      {:ok, milestones} ->
        milestones_map = Map.new(milestones, fn m -> {m.id, m} end)

        Enum.each(milestones, fn m ->
          :ets.insert(@ets_table, {m.id, m})
        end)

        schedule_sync()

        {:noreply,
         %{
           state
           | milestones: milestones_map,
             last_sync: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, _reason} ->
        schedule_sync()
        {:noreply, state}
    end
  end

  def handle_info(_msg, state), do: {:noreply, state}

  # --- Private ---

  defp ensure_ets_table do
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

      ref ->
        ref
    end
  end

  defp schedule_sync do
    Process.send_after(self(), :sync, @sync_interval)
  end

  defp find_milestone_by_title(milestones, title) do
    milestones
    |> Map.values()
    |> Enum.find(fn m ->
      String.downcase(m.title) == String.downcase(title)
    end)
  end

  defp do_sync_milestones do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)
    url = "#{config.base_url}/projects/#{project_id}/milestones?state=active&per_page=100"
    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.get(url, headers: headers) do
      {:ok, %{status: 200, body: body}} when is_list(body) ->
        milestones =
          Enum.map(body, fn m ->
            %{
              id: Map.get(m, "id"),
              iid: Map.get(m, "iid"),
              title: Map.get(m, "title"),
              state: Map.get(m, "state"),
              due_date: parse_date(Map.get(m, "due_date")),
              web_url: Map.get(m, "web_url")
            }
          end)

        {:ok, milestones}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_milestone_progress(milestone_id) do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)

    url =
      "#{config.base_url}/projects/#{project_id}/milestones/#{milestone_id}/issues?per_page=100"

    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.get(url, headers: headers) do
      {:ok, %{status: 200, body: issues}} when is_list(issues) ->
        total = length(issues)
        closed = Enum.count(issues, fn i -> Map.get(i, "state") == "closed" end)
        open = total - closed

        percent =
          if total > 0, do: Float.round(closed / total * 100, 1), else: 0.0

        {:ok,
         %{
           total_issues: total,
           closed_issues: closed,
           open_issues: open,
           percent_complete: percent
         }}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_assign_milestone(issue_iid, milestone_id) do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)
    url = "#{config.base_url}/projects/#{project_id}/issues/#{issue_iid}"
    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.put(url, headers: headers, json: %{milestone_id: milestone_id}) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_close_milestone(milestone_id) do
    config = gitlab_config()
    project_id = URI.encode_www_form(config.project_id)
    url = "#{config.base_url}/projects/#{project_id}/milestones/#{milestone_id}"
    headers = [{"Content-Type", "application/json"}, {"PRIVATE-TOKEN", config.token}]

    case Req.put(url, headers: headers, json: %{state_event: "close"}) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, body}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, body}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil

  defp parse_date(str) when is_binary(str) do
    case Date.from_iso8601(str) do
      {:ok, date} -> date
      _ -> nil
    end
  end

  defp parse_date(_), do: nil

  defp gitlab_config do
    app_config =
      Application.get_env(:prismatic, Prismatic.Issues.Adapters.GitLab, [])
      |> Map.new()

    %{
      token: Map.get(app_config, :token) || System.get_env("GITLAB_TOKEN"),
      project_id:
        Map.get(app_config, :project_id) ||
          System.get_env("GITLAB_PROJECT_ID") || "korczis/prismatic-platform",
      base_url:
        Map.get(app_config, :base_url) ||
          System.get_env("GITLAB_BASE_URL") || "https://gitlab.com/api/v4"
    }
  end
end
