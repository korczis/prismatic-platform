defmodule Prismatic.Milestones.FakeGitLabClient do
  @moduledoc """
  In-memory stand-in for the GitLab adapter API used by the milestone
  projection (`find_milestone_by_title/2`, `list_milestones/1`, `create_milestone/2`,
  `update_milestone/3`, `create_issue_raw/2`, `update_issue_raw/3`,
  `get_issue_raw/2`, `list_issues_raw/2`, `create_issue_link/4`,
  `list_issue_links/2`).

  State lives in an `Agent` started per test; every call is recorded in
  `calls/1` so tests can assert exactly which mutations happened. Pass
  `client_opts: [agent: pid]` to the projection.
  """

  use Agent

  @type state :: %{
          next_iid: pos_integer(),
          milestones: [map()],
          issues: %{pos_integer() => map()},
          links: %{pos_integer() => [map()]},
          calls: [tuple()],
          fail: %{atom() => term()}
        }

  @doc "Starts an empty fake project."
  @spec start_link(keyword()) :: Agent.on_start()
  def start_link(opts \\ []) do
    Agent.start_link(fn ->
      %{
        next_iid: 1,
        milestones: [],
        issues: %{},
        links: %{},
        calls: [],
        fail: Keyword.get(opts, :fail, %{})
      }
    end)
  end

  @doc "Seeds an existing issue (returns the stored map)."
  @spec seed_issue(pid(), map()) :: map()
  def seed_issue(agent, attrs) do
    Agent.get_and_update(agent, fn state ->
      iid = state.next_iid

      issue =
        Map.merge(
          %{
            id: 1000 + iid,
            iid: iid,
            title: "",
            description: "",
            labels: [],
            state: "opened",
            milestone: nil,
            web_url: "https://gitlab.example/issues/#{iid}",
            updated_at: "2026-08-31T00:00:00Z"
          },
          attrs
        )

      {issue, %{state | next_iid: iid + 1, issues: Map.put(state.issues, iid, issue)}}
    end)
  end

  @doc "Seeds an existing milestone."
  @spec seed_milestone(pid(), map()) :: map()
  def seed_milestone(agent, attrs) do
    Agent.get_and_update(agent, fn state ->
      milestone =
        Map.merge(
          %{
            id: 500 + length(state.milestones),
            iid: length(state.milestones) + 1,
            description: "",
            due_date: nil,
            state: "active",
            web_url: "https://gitlab.example/m"
          },
          attrs
        )

      {milestone, %{state | milestones: state.milestones ++ [milestone]}}
    end)
  end

  @doc "Recorded calls, oldest first."
  @spec calls(pid()) :: [tuple()]
  def calls(agent), do: agent |> Agent.get(& &1.calls) |> Enum.reverse()

  @doc "Current issues by iid."
  @spec issues(pid()) :: %{pos_integer() => map()}
  def issues(agent), do: Agent.get(agent, & &1.issues)

  @doc "Current milestones."
  @spec milestones(pid()) :: [map()]
  def milestones(agent), do: Agent.get(agent, & &1.milestones)

  # -- adapter API ---------------------------------------------------------------

  @doc false
  def find_milestone_by_title(title, opts) do
    with_state(opts, {:find_milestone_by_title, title}, fn state ->
      {{:ok, Enum.find(state.milestones, &(&1.title == title))}, state}
    end)
  end

  @doc false
  def list_milestones(opts) do
    search = Keyword.get(opts, :search)
    state = Keyword.get(opts, :state, "active")

    with_state(opts, {:list_milestones, search, state}, fn st ->
      found =
        Enum.filter(st.milestones, fn m ->
          (state == "all" or Map.get(m, :state) == state) and
            (is_nil(search) or String.contains?("#{m.title}\n#{m.description}", search))
        end)

      {{:ok, found}, st}
    end)
  end

  @doc false
  def create_milestone(attrs, opts) do
    with_state(opts, {:create_milestone, attrs}, fn state ->
      milestone =
        Map.merge(
          %{
            id: 500 + length(state.milestones),
            iid: length(state.milestones) + 1,
            state: "active",
            web_url: "https://gitlab.example/m",
            description: nil,
            due_date: nil
          },
          attrs
        )

      {{:ok, milestone}, %{state | milestones: state.milestones ++ [milestone]}}
    end)
  end

  @doc false
  def update_milestone(id, attrs, opts) do
    with_state(opts, {:update_milestone, id, attrs}, fn state ->
      case Enum.find_index(state.milestones, &(&1.id == id)) do
        nil ->
          {{:error, :not_found}, state}

        index ->
          updated = Map.merge(Enum.at(state.milestones, index), Map.drop(attrs, [:state_event]))

          {{:ok, updated},
           %{state | milestones: List.replace_at(state.milestones, index, updated)}}
      end
    end)
  end

  @doc false
  def create_issue_raw(attrs, opts) do
    with_state(opts, {:create_issue_raw, attrs}, fn state ->
      iid = state.next_iid
      milestone = Enum.find(state.milestones, &(&1.id == Map.get(attrs, :milestone_id)))

      issue = %{
        id: 1000 + iid,
        iid: iid,
        title: attrs.title,
        description: attrs.description,
        labels: Enum.sort(Map.get(attrs, :labels, [])),
        state: "opened",
        milestone: milestone && Map.take(milestone, [:id, :iid, :title]),
        web_url: "https://gitlab.example/issues/#{iid}",
        updated_at: "2026-08-31T00:00:00Z"
      }

      {{:ok, issue}, %{state | next_iid: iid + 1, issues: Map.put(state.issues, iid, issue)}}
    end)
  end

  @doc false
  def update_issue_raw(iid, attrs, opts) do
    with_state(opts, {:update_issue_raw, iid, attrs}, fn state ->
      case Map.fetch(state.issues, iid) do
        :error ->
          {{:error, :not_found}, state}

        {:ok, issue} ->
          updated =
            issue
            |> Map.merge(Map.take(attrs, [:title, :description]))
            |> Map.put(:labels, next_labels(issue, attrs))
            |> Map.put(:state, next_state(issue, attrs))
            |> Map.put(:milestone, next_milestone(state, issue, attrs))

          {{:ok, updated}, %{state | issues: Map.put(state.issues, iid, updated)}}
      end
    end)
  end

  defp next_labels(issue, attrs) do
    issue.labels
    |> Kernel.++(Map.get(attrs, :add_labels, []))
    |> Kernel.--(Map.get(attrs, :remove_labels, []))
    |> then(fn labels -> if Map.has_key?(attrs, :labels), do: attrs.labels, else: labels end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp next_state(issue, attrs) do
    case Map.get(attrs, :state_event) do
      "close" -> "closed"
      "reopen" -> "opened"
      _other -> issue.state
    end
  end

  defp next_milestone(state, issue, attrs) do
    case Map.fetch(attrs, :milestone_id) do
      {:ok, id} ->
        state.milestones
        |> Enum.find(&(&1.id == id))
        |> then(&(&1 && Map.take(&1, [:id, :iid, :title])))

      :error ->
        issue.milestone
    end
  end

  @doc false
  def get_issue_raw(iid, opts) do
    with_state(opts, {:get_issue_raw, iid}, fn state ->
      case Map.fetch(state.issues, iid) do
        {:ok, issue} -> {{:ok, issue}, state}
        :error -> {{:error, :not_found}, state}
      end
    end)
  end

  @doc false
  def list_issues_raw(params, opts) do
    with_state(opts, {:list_issues_raw, params}, fn state ->
      issues =
        state.issues
        |> Map.values()
        |> Enum.sort_by(& &1.iid)
        |> Enum.filter(fn issue ->
          milestone_ok =
            is_nil(params[:milestone]) or
              (not is_nil(issue.milestone) and issue.milestone.title == params[:milestone])

          search_ok =
            is_nil(params[:search]) or String.contains?(issue.description || "", params[:search])

          milestone_ok and search_ok
        end)

      {{:ok, issues}, state}
    end)
  end

  @doc false
  def create_issue_link(iid, target_iid, link_type, opts) do
    with_state(opts, {:create_issue_link, iid, target_iid, link_type}, fn state ->
      existing = Map.get(state.links, iid, [])

      if Enum.any?(existing, &(&1.iid == target_iid)) do
        {{:ok, :already_linked}, state}
      else
        link = %{
          iid: target_iid,
          link_type: link_type,
          state: "opened",
          title: get_in(state.issues, [target_iid, :title])
        }

        reverse = %{
          iid: iid,
          link_type: link_type,
          state: "opened",
          title: get_in(state.issues, [iid, :title])
        }

        links =
          state.links
          |> Map.update(iid, [link], &(&1 ++ [link]))
          |> Map.update(target_iid, [reverse], &(&1 ++ [reverse]))

        {{:ok, link}, %{state | links: links}}
      end
    end)
  end

  @doc false
  def list_issue_links(iid, opts) do
    with_state(opts, {:list_issue_links, iid}, fn state ->
      {{:ok, Map.get(state.links, iid, [])}, state}
    end)
  end

  defp with_state(opts, call, fun) do
    agent = Keyword.fetch!(opts, :agent)
    name = elem(call, 0)

    Agent.get_and_update(agent, fn state ->
      state = %{state | calls: [call | state.calls]}

      case Map.get(state.fail, name) do
        nil -> fun.(state)
        reason -> {{:error, reason}, state}
      end
    end)
  end
end
