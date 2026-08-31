# DOCS:NO_DOCTEST_OK - Reads GitLab through the adapter; covered by test/prismatic/milestones/gitlab/reconcile_test.exs
defmodule Prismatic.Milestones.GitLab.Reconcile do
  @moduledoc """
  Reads GitLab (the system of record) back into the planning plane.

  For a spec, `fetch/2` locates the milestone by title and every issue that
  carries the spec's correlation marker (or, for legacy issues, an exact
  title match inside the milestone), then derives a status per issue from
  GitLab state and labels and records drift between GitLab and the spec:

    * `:title_changed` — the remote title differs from the spec title
    * `:managed_region_edited` — a human edited inside the generated block at
      the current spec revision (projection will not overwrite it)
    * `:legacy_body` — the remote description has no marker yet
    * `:revision_ahead` — the remote marker is newer than the local spec
    * `:unmatched_remote_issue` — an issue in the milestone that no spec key
      claims (possible human-added or superseded work)

  Nothing here writes to GitLab.
  """

  alias Prismatic.Milestones.{Marker, Render, Spec, Telemetry}

  @default_client Prismatic.Issues.Adapters.GitLab
  @max_pages 100
  # Labels are owned by humans and executors; the projection never writes a
  # readiness label (a derived `blocked` label read back as a signal would
  # freeze readiness forever). A human blocks an issue with `blocked` or
  # `status/blocked`. GITL policy names (`status/review`, `status/todo`) and
  # the older `status/in-review` form are both understood.
  #
  # `:done` is reserved for closed issues: readiness of dependents must rest on
  # a closed issue, not on a label. An open issue labelled `status/done` is
  # reported as `:completed` (claimed done, awaiting verification and closure).
  @block_labels ["blocked", "status/blocked"]
  @status_labels %{
    "status/todo" => :open,
    "status/in-progress" => :in_progress,
    "status/review" => :review,
    "status/in-review" => :review,
    "status/ready-for-verification" => :verifying,
    "status/done" => :completed
  }

  defmodule State do
    @moduledoc "Reconciled remote state for one spec."

    @type t :: %__MODULE__{
            spec_key: String.t(),
            milestone: map() | nil,
            issues: %{String.t() => map()},
            statuses: %{String.t() => atom()},
            drift: [map()],
            unmatched: [map()],
            fetched_at: DateTime.t() | nil
          }

    defstruct spec_key: nil,
              milestone: nil,
              issues: %{},
              statuses: %{},
              drift: [],
              unmatched: [],
              fetched_at: nil
  end

  @doc """
  Fetches and matches remote state.

  Options: `:client` (module with the adapter API, default
  `Prismatic.Issues.Adapters.GitLab`), `:client_opts` (passed to every client
  call), `:now`.
  """
  @spec fetch(Spec.t(), keyword()) :: {:ok, State.t()} | {:error, term()}
  def fetch(%Spec{} = spec, opts \\ []) do
    client = Keyword.get(opts, :client, @default_client)
    client_opts = Keyword.get(opts, :client_opts, [])

    now = Keyword.get_lazy(opts, :now, fn -> DateTime.utc_now() end)

    Telemetry.span(:reconcile, %{key: spec.key}, fn ->
      result =
        with {:ok, milestone} <- find_milestone(client, client_opts, spec),
             {:ok, remote_issues} <- remote_issues(client, client_opts, spec, milestone) do
          {:ok, build_state(spec, milestone, remote_issues, now)}
        end

      {result, %{matched: result_count(result)}}
    end)
  end

  defp build_state(spec, milestone, remote_issues, now) do
    {matched, unmatched} = match(spec, remote_issues)

    %State{
      spec_key: spec.key,
      milestone: milestone,
      issues: matched,
      statuses: Map.new(matched, fn {key, issue} -> {key, status(issue)} end),
      drift: drift(spec, milestone, matched) ++ Enum.map(unmatched, &unmatched_drift/1),
      unmatched: unmatched,
      fetched_at: now
    }
  end

  @doc "Keys whose remote issue is done (closed)."
  @spec done(State.t()) :: MapSet.t(String.t())
  def done(%State{statuses: statuses}) do
    statuses |> Enum.filter(fn {_key, status} -> status == :done end) |> MapSet.new(&elem(&1, 0))
  end

  @doc "Keys a human blocked explicitly in GitLab (`blocked` or `status/blocked` label)."
  @spec blocked(State.t()) :: %{String.t() => atom()}
  def blocked(%State{statuses: statuses}) do
    statuses
    |> Enum.filter(fn {_key, status} -> status == :blocked end)
    |> Map.new(fn {key, _} -> {key, :blocked_label} end)
  end

  @doc "`key => iid` for every matched issue."
  @spec iids(State.t()) :: %{String.t() => pos_integer()}
  def iids(%State{issues: issues}), do: Map.new(issues, fn {key, issue} -> {key, issue.iid} end)

  @doc """
  Derives the planning status of a remote issue.

  ## Examples

      iex> Prismatic.Milestones.GitLab.Reconcile.status(%{state: "closed", labels: []})
      :done
      iex> Prismatic.Milestones.GitLab.Reconcile.status(%{state: "opened", labels: ["status/blocked", "blocked"]})
      :blocked
      iex> Prismatic.Milestones.GitLab.Reconcile.status(%{state: "opened", labels: ["blocked"]})
      :blocked
      iex> Prismatic.Milestones.GitLab.Reconcile.status(%{state: "opened", labels: ["status/in-review"]})
      :review

      iex> Prismatic.Milestones.GitLab.Reconcile.status(%{state: "opened", labels: ["status/done"]})
      :completed
      iex> Prismatic.Milestones.GitLab.Reconcile.status(%{state: "opened", labels: []})
      :open

  """
  @spec status(map()) ::
          :done | :blocked | :in_progress | :review | :verifying | :completed | :open
  def status(%{state: "closed"}), do: :done

  def status(issue) do
    labels = Map.get(issue, :labels) || []

    if Enum.any?(labels, &(&1 in @block_labels)),
      do: :blocked,
      else: Enum.find_value(labels, :open, &Map.get(@status_labels, &1))
  end

  @doc """
  Matches remote issues to spec keys: marker first; exact title only for
  issues that carry no marker at all (legacy adoption). An issue whose marker
  belongs to another spec (or to a milestone description) is never matched by
  title, so two specs sharing a title cannot capture each other's issues.
  Returns `{matched_by_key, unmatched_remote_issues}`.
  """
  @spec match(Spec.t(), [map()]) :: {%{String.t() => map()}, [map()]}
  def match(%Spec{} = spec, remote_issues) do
    titles = Map.new(spec.issues, &{&1.title, &1.key})
    keys = MapSet.new(spec.issues, & &1.key)

    Enum.reduce(remote_issues, {%{}, []}, fn issue, {matched, unmatched} ->
      key =
        case Marker.decode(Map.get(issue, :description)) do
          {:ok, %{spec: spec_key, issue: issue_key}}
          when spec_key == spec.key and is_binary(issue_key) ->
            issue_key

          {:ok, _foreign_or_milestone_marker} ->
            nil

          :error ->
            Map.get(titles, Map.get(issue, :title))
        end

      cond do
        is_nil(key) or not MapSet.member?(keys, key) -> {matched, unmatched ++ [issue]}
        Map.has_key?(matched, key) -> {matched, unmatched ++ [issue]}
        true -> {Map.put(matched, key, issue), unmatched}
      end
    end)
  end

  # -- private ------------------------------------------------------------------

  defp remote_issues(client, client_opts, spec, milestone) do
    # Completeness matters more than latency here: an incomplete listing
    # would let the projection create twins, so the page budget is generous
    # and the adapter fails closed when even that is exceeded.
    list_opts = Keyword.put_new(client_opts, :max_pages, @max_pages)

    by_marker =
      client.list_issues_raw(
        %{search: "prismatic-milestone:begin", in: "description", state: "all"},
        list_opts
      )

    by_milestone =
      case milestone do
        nil -> {:ok, []}
        %{title: title} -> client.list_issues_raw(%{milestone: title, state: "all"}, list_opts)
      end

    case {by_marker, by_milestone} do
      {{:ok, marked}, {:ok, in_milestone}} ->
        marked = Enum.filter(marked, &marker_belongs?(&1, spec.key))
        {:ok, Enum.uniq_by(marked ++ in_milestone, &Map.get(&1, :iid))}

      {{:error, reason}, _other} ->
        {:error, reason}

      {_other, {:error, reason}} ->
        {:error, reason}
    end
  end

  defp marker_belongs?(issue, spec_key) do
    match?({:ok, %{spec: ^spec_key}}, Marker.decode(Map.get(issue, :description)))
  end

  # Milestone identity, in order: the milestone carrying this spec's marker
  # (`issue: nil`) — found by exact title first, then by a description search,
  # so a milestone renamed in GitLab is still ours; a milestone with the spec
  # title and no marker at all is adopted (legacy); a milestone with the spec
  # title but another spec's marker is a hard error, because GitLab rejects a
  # second milestone with the same title and silently updating it would let
  # one spec overwrite another.
  defp find_milestone(client, client_opts, spec) do
    title = Render.milestone_title(spec)

    with {:ok, by_title} <- client.find_milestone_by_title(title, client_opts) do
      cond do
        by_title && milestone_marker?(by_title, spec.key) ->
          {:ok, by_title}

        by_title && Marker.decode(Map.get(by_title, :description)) == :error ->
          {:ok, by_title}

        by_title ->
          {:error, {:milestone_title_taken, title, Map.get(by_title, :iid)}}

        true ->
          find_milestone_by_marker(client, client_opts, spec.key)
      end
    end
  end

  defp find_milestone_by_marker(client, client_opts, spec_key) do
    search = ~s("spec":#{Jason.encode!(spec_key)},"issue":null)
    opts = Keyword.merge(client_opts, search: search, state: "all", per_page: 100)

    with {:ok, milestones} <- client.list_milestones(opts) do
      {:ok, Enum.find(milestones, &milestone_marker?(&1, spec_key))}
    end
  end

  defp milestone_marker?(milestone, spec_key) do
    match?(
      {:ok, %{spec: ^spec_key, issue: nil}},
      Marker.decode(Map.get(milestone, :description))
    )
  end

  defp milestone_mismatch(_key, _remote, nil), do: []

  defp milestone_mismatch(key, remote, %{id: id}) do
    case Map.get(remote, :milestone) do
      %{id: ^id} ->
        []

      other ->
        detail =
          if other,
            do: "issue sits in milestone #{inspect(other[:title])}",
            else: "issue has no milestone"

        [%{key: key, kind: :milestone_mismatch, detail: detail}]
    end
  end

  defp drift(%Spec{} = spec, milestone, matched) do
    revision = Spec.revision(spec)
    iids = Map.new(matched, fn {key, issue} -> {key, issue.iid} end)

    milestone_drift =
      case milestone do
        nil ->
          []

        remote ->
          body_drift(
            nil,
            remote,
            Render.milestone_description(spec, iids: iids),
            revision,
            spec.title
          )
      end

    issue_drift =
      Enum.flat_map(matched, fn {key, remote} ->
        issue = Spec.issue(spec, key)
        expected = Render.issue_description(spec, issue, iids: iids)

        body_drift(key, remote, expected, revision, issue.title) ++
          milestone_mismatch(key, remote, milestone)
      end)

    milestone_drift ++ issue_drift
  end

  defp body_drift(key, remote, expected, revision, spec_title) do
    description = Map.get(remote, :description)
    remote_title = Map.get(remote, :title)

    title =
      if remote_title != spec_title,
        do: [%{key: key, kind: :title_changed, detail: remote_title}],
        else: []

    body =
      case Marker.decode(description) do
        :error ->
          [%{key: key, kind: :legacy_body, detail: "no correlation marker"}]

        {:ok, %{rev: rev}} when rev > revision ->
          [%{key: key, kind: :revision_ahead, detail: "remote rev #{rev} > spec rev #{revision}"}]

        {:ok, %{rev: ^revision}} ->
          if Marker.managed_region_edited?(description, expected),
            do: [%{key: key, kind: :managed_region_edited, detail: "edited at rev #{revision}"}],
            else: []

        {:ok, _older} ->
          []
      end

    title ++ body
  end

  defp unmatched_drift(issue) do
    %{
      key: nil,
      kind: :unmatched_remote_issue,
      detail: "##{Map.get(issue, :iid)} #{Map.get(issue, :title)}"
    }
  end

  defp result_count({:ok, %State{issues: issues}}), do: map_size(issues)
  defp result_count(_error), do: 0
end
