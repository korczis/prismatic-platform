# DOCS:NO_DOCTEST_OK - Mutates GitLab through the adapter; covered by test/prismatic/milestones/gitlab/projection_test.exs
defmodule Prismatic.Milestones.GitLab.Projection do
  @moduledoc """
  Projects a validated milestone specification into GitLab.

  Three levels, each strictly weaker than the next:

    * `preview/2` — rendered titles, labels and descriptions; no network
    * `plan/3` — the operations that would bring GitLab in line with the
      spec, computed from a reconciled remote state; no mutation
    * `apply/2` — executes a plan operation by operation through the
      canonical adapter and writes the projection cache

  Idempotency comes from the correlation marker: an issue that already
  carries the spec's marker is updated, never duplicated, so a retry after a
  network failure converges. Human text outside the managed region is always
  preserved; a human edit inside the region at the current spec revision is
  reported as `:skip` and left alone.

  Dependencies are projected twice: as a machine-readable `## Dependencies`
  block inside each issue body (canonical, works on every GitLab tier) and as
  `relates_to` issue links (navigation only; `blocks` links are a paid
  feature this project does not have).
  """

  alias Prismatic.Milestones.{
    Finding,
    IssueSpec,
    Marker,
    Render,
    Spec,
    Telemetry,
    Validation,
    Validator
  }

  alias Prismatic.Milestones.GitLab.{Cache, Reconcile}
  alias Prismatic.Milestones.GitLab.Reconcile.State

  @default_client Prismatic.Issues.Adapters.GitLab
  @managed_label_prefixes ["type/", "scope/", "priority/"]

  @typedoc "One planned operation."
  @type op :: %{
          type:
            :create_milestone
            | :update_milestone
            | :create_issue
            | :update_issue
            | :relabel_issue
            | :link
            | :skip
            | :noop,
          key: String.t() | nil,
          reason: String.t(),
          payload: map()
        }

  @doc """
  Renders everything that would be sent to GitLab, without touching it.
  """
  @spec preview(Spec.t(), keyword()) :: %{
          validation: Validation.t(),
          milestone: map(),
          issues: [map()],
          links: [{String.t(), String.t()}]
        }
  def preview(%Spec{} = spec, opts \\ []) do
    validation = Keyword.get_lazy(opts, :validation, fn -> Validator.validate(spec) end)
    iids = Keyword.get(opts, :iids, %{})

    %{
      validation: validation,
      milestone: %{
        title: Render.milestone_title(spec),
        due_date: spec.due_date,
        description: Render.milestone_full_description(spec, validation: validation, iids: iids)
      },
      issues:
        Enum.map(spec.issues, fn issue ->
          %{
            key: issue.key,
            title: Render.issue_title(issue),
            labels: IssueSpec.gitlab_labels(issue),
            description: Render.issue_description(spec, issue, validation: validation, iids: iids)
          }
        end),
      links: Prismatic.Milestones.Graph.edges(validation.graph)
    }
  end

  @doc """
  Computes the operations needed to bring GitLab in line with the spec.

  Refuses an invalid spec (`{:error, {:invalid_spec, validation}}`) unless
  `allow_invalid: true` is passed. `remote` is the reconciled state (or `nil`
  when nothing exists yet).
  """
  @spec plan(Spec.t(), State.t() | nil, keyword()) ::
          {:ok, [op()], Validation.t()} | {:error, {:invalid_spec, Validation.t()}}
  def plan(%Spec{} = spec, remote, opts \\ []) do
    remote = remote || %State{spec_key: spec.key}
    done = Reconcile.done(remote)
    blocked = Reconcile.blocked(remote)
    validation = Validator.validate(spec, done: done, blocked: blocked)

    if Validation.valid?(validation) or Keyword.get(opts, :allow_invalid, false) do
      iids = Reconcile.iids(remote)
      revision = Spec.revision(spec)
      force = Keyword.get(opts, :force_managed, false)

      milestone_ops = milestone_ops(spec, remote, validation, iids, revision, force)

      issue_ops =
        Enum.flat_map(
          spec.issues,
          &issue_ops(spec, &1, remote, validation, iids, revision, force)
        )

      link_ops = link_ops(validation, iids)

      {:ok, milestone_ops ++ issue_ops ++ link_ops, validation}
    else
      {:error, {:invalid_spec, validation}}
    end
  end

  @doc """
  Reconciles, plans and executes against GitLab.

  Options: `:client`, `:client_opts`, `:cache_path` (`nil` disables the cache
  write), `:force_managed`, `:now`. Returns the executed operations with
  their outcomes, the final reconciled state and the cache map.
  """
  @spec apply(Spec.t(), keyword()) ::
          {:ok, %{ops: [map()], state: State.t(), cache: Cache.t()}} | {:error, term()}
  def apply(%Spec{} = spec, opts \\ []) do
    client = Keyword.get(opts, :client, @default_client)
    client_opts = Keyword.get(opts, :client_opts, [])
    now = Keyword.get_lazy(opts, :now, fn -> DateTime.utc_now() end)

    Telemetry.span(:sync, %{key: spec.key}, fn ->
      result =
        with_lock(Keyword.get(opts, :cache_path), fn ->
          run_apply(spec, client, client_opts, now, opts)
        end)

      {result, %{ok: match?({:ok, _}, result)}}
    end)
  end

  defp run_apply(spec, client, client_opts, now, opts) do
    with {:ok, remote} <-
           Reconcile.fetch(spec, client: client, client_opts: client_opts, now: now),
         {:ok, ops, _validation} <- plan(spec, remote, opts),
         {:ok, results, remote} <- execute(ops, spec, remote, client, client_opts, opts),
         deferred = deferred_edges(results),
         {:ok, second_pass, remote} <-
           second_pass(spec, remote, client, client_opts, opts, deferred) do
      cache =
        build_and_write_cache(spec, remote, client_opts, now, Keyword.get(opts, :cache_path))

      {:ok, %{ops: results ++ second_pass, state: remote, cache: cache}}
    end
  end

  # Two applies of one spec from the same checkout are serialised with an
  # exclusive lock file next to the cache (`<key>.gitlab.json.lock`). This
  # does not protect against concurrent applies from different machines —
  # GitLab offers no conditional create — which is why the docs say
  # "sequential retries converge", not "concurrency-safe".
  defp with_lock(nil, fun), do: fun.()

  defp with_lock(cache_path, fun) do
    lock = cache_path <> ".lock"
    File.mkdir_p!(Path.dirname(lock))

    case File.open(lock, [:write, :exclusive]) do
      {:ok, io} ->
        IO.write(io, "pid #{System.pid()} at #{DateTime.utc_now()}\n")
        File.close(io)

        try do
          fun.()
        after
          File.rm(lock)
        end

      {:error, :eexist} ->
        {:error, {:sync_in_progress, lock}}

      {:error, reason} ->
        {:error, {:lock_failed, lock, reason}}
    end
  end

  defp build_and_write_cache(spec, remote, client_opts, now, cache_path) do
    cache =
      Cache.build(
        spec.key,
        Spec.revision(spec),
        project(client_opts),
        remote.milestone,
        remote.issues,
        now
      )

    if cache_path, do: Cache.write(cache_path, cache)
    cache
  end

  @doc "Human-readable one-line summary of an operation."
  @spec describe(op() | map()) :: String.t()
  def describe(%{type: type, key: key, reason: reason} = op) do
    target = if key, do: " #{key}", else: ""
    outcome = if Map.has_key?(op, :outcome), do: " → #{inspect(op.outcome)}", else: ""
    "#{type}#{target}: #{reason}#{outcome}"
  end

  # -- planning -----------------------------------------------------------------

  defp milestone_ops(spec, %State{milestone: nil}, validation, iids, _revision, _force) do
    [
      %{
        type: :create_milestone,
        key: nil,
        reason: "no milestone titled #{inspect(spec.title)}",
        payload: %{
          title: Render.milestone_title(spec),
          description:
            Render.milestone_full_description(spec, validation: validation, iids: iids),
          due_date: spec.due_date && Date.to_iso8601(spec.due_date)
        }
      }
    ]
  end

  defp milestone_ops(spec, %State{milestone: remote}, validation, iids, revision, force) do
    milestone_update_ops(spec, remote, validation, iids, revision, force, "")
  end

  # The milestone description has two managed regions: the specification
  # region (respects human edits at the current revision) and the status
  # region (derived state, always regenerated). Both fold into one update.
  defp milestone_update_ops(spec, remote, validation, iids, revision, force, prefix) do
    spec_region = Render.milestone_description(spec, validation: validation, iids: iids)
    status_region = Render.milestone_status(spec, validation: validation, iids: iids)
    existing = Map.get(remote, :description)

    {base, reasons, skips} =
      case body_decision(existing, spec_region, revision, force) do
        {:skip, reason} -> {existing, [], ["milestone: " <> reason]}
        :unchanged -> {existing, [], []}
        {:update, description, reason} -> {description, [reason], []}
      end

    {composed, reasons} =
      if Marker.status_region_stale?(base, status_region),
        do: {Marker.merge_status(base, status_region), reasons ++ ["status refreshed"]},
        else: {base, reasons}

    {title, title_skips} = milestone_title_change(spec, remote, revision)
    {due, due_changed?} = due_change(spec, remote)
    update = milestone_update_op(remote.id, composed, reasons, {due, due_changed?}, title, prefix)

    skip_ops =
      Enum.map(
        skips ++ title_skips,
        &%{type: :skip, key: nil, reason: "#{prefix}#{&1}", payload: %{}}
      )

    noop =
      if update == [] and skip_ops == [],
        do: [%{type: :noop, key: nil, reason: "milestone up to date", payload: %{}}],
        else: []

    skip_ops ++ update ++ noop
  end

  defp due_change(spec, remote) do
    due = spec.due_date && Date.to_iso8601(spec.due_date)
    {due, due != nil and due != to_iso(Map.get(remote, :due_date))}
  end

  # Same policy as issue titles: a rename in GitLab at the current revision is
  # kept and reported as drift; once the spec revision advances, the spec wins.
  defp milestone_title_change(spec, remote, revision) do
    remote_title = Map.get(remote, :title)

    cond do
      remote_title == spec.title ->
        {nil, []}

      match?({:ok, %{rev: rev}} when rev < revision, Marker.decode(Map.get(remote, :description))) ->
        {spec.title, []}

      true ->
        {nil, ["milestone: title changed in GitLab (#{inspect(remote_title)}); spec unchanged"]}
    end
  end

  defp milestone_update_op(_id, _composed, [], {_due, false}, nil, _prefix), do: []

  defp milestone_update_op(id, composed, reasons, {due, due_changed?}, title, prefix) do
    payload =
      %{id: id}
      |> maybe_put(:description, composed, reasons != [])
      |> maybe_put(:due_date, due, due_changed?)
      |> maybe_put(:title, title, not is_nil(title))

    all_reasons =
      reasons ++
        if(due_changed?, do: ["due date"], else: []) ++
        if(title, do: ["title follows spec revision"], else: [])

    [
      %{
        type: :update_milestone,
        key: nil,
        reason: prefix <> Enum.join(all_reasons, "; "),
        payload: payload
      }
    ]
  end

  defp maybe_put(map, _key, _value, false), do: map
  defp maybe_put(map, key, value, true), do: Map.put(map, key, value)

  defp issue_ops(
         spec,
         issue,
         %State{issues: remote_issues} = state,
         validation,
         iids,
         revision,
         force
       ) do
    rendered = Render.issue_description(spec, issue, validation: validation, iids: iids)
    labels = IssueSpec.gitlab_labels(issue)

    case Map.get(remote_issues, issue.key) do
      nil ->
        [
          %{
            type: :create_issue,
            key: issue.key,
            reason: "no issue carries marker #{spec.key}/#{issue.key}",
            payload: %{title: Render.issue_title(issue), description: rendered, labels: labels}
          }
        ]

      remote ->
        body =
          case body_decision(Map.get(remote, :description), rendered, revision, force) do
            {:skip, reason} ->
              [%{type: :skip, key: issue.key, reason: reason, payload: %{iid: remote.iid}}]

            :unchanged ->
              []

            {:update, description, reason} ->
              [
                %{
                  type: :update_issue,
                  key: issue.key,
                  reason: reason,
                  payload: %{iid: remote.iid, description: description}
                }
              ]
          end

        body ++
          title_ops(issue, remote, revision) ++
          label_ops(issue, remote, labels) ++
          milestone_assignment_op(issue.key, remote, state.milestone)
    end
  end

  # An existing issue that is not attached to the spec's milestone (created
  # before the milestone existed, detached by a human, or left behind by a
  # rename) is attached; nothing else about it changes.
  defp milestone_assignment_op(_key, _remote_issue, nil), do: []

  defp milestone_assignment_op(key, remote_issue, %{id: id} = milestone) do
    case Map.get(remote_issue, :milestone) do
      %{id: ^id} ->
        []

      _other ->
        [
          %{
            type: :update_issue,
            key: key,
            reason: "attach to milestone #{inspect(Map.get(milestone, :title))}",
            payload: %{iid: remote_issue.iid, milestone_id: id}
          }
        ]
    end
  end

  defp title_ops(issue, remote, revision) do
    remote_title = Map.get(remote, :title)

    cond do
      remote_title == issue.title ->
        []

      # The spec moved on since the remote was rendered: the spec wins.
      match?({:ok, %{rev: rev}} when rev < revision, Marker.decode(Map.get(remote, :description))) ->
        [
          %{
            type: :update_issue,
            key: issue.key,
            reason: "title follows spec revision #{revision}",
            payload: %{iid: remote.iid, title: issue.title}
          }
        ]

      true ->
        [
          %{
            type: :skip,
            key: issue.key,
            reason: "title changed in GitLab (#{inspect(remote_title)}); spec unchanged",
            payload: %{iid: remote.iid}
          }
        ]
    end
  end

  defp label_ops(issue, remote, wanted) do
    current = Map.get(remote, :labels) || []
    managed_current = Enum.filter(current, &managed_label?/1)
    add = wanted -- current
    remove = managed_current -- wanted

    if add == [] and remove == [] do
      []
    else
      [
        %{
          type: :relabel_issue,
          key: issue.key,
          reason: "labels add #{inspect(add)} remove #{inspect(remove)}",
          payload: %{iid: remote.iid, add_labels: add, remove_labels: remove}
        }
      ]
    end
  end

  defp link_ops(validation, iids) do
    validation.graph
    |> Prismatic.Milestones.Graph.edges()
    |> Enum.map(fn {from, to} ->
      case {Map.get(iids, from), Map.get(iids, to)} do
        {nil, _} ->
          %{
            type: :link,
            key: from,
            reason: "link after #{from} exists",
            payload: %{from: from, to: to}
          }

        {_, nil} ->
          %{
            type: :link,
            key: from,
            reason: "link after #{to} exists",
            payload: %{from: from, to: to}
          }

        {a, b} ->
          %{
            type: :link,
            key: from,
            reason: "relates_to ##{b}",
            payload: %{from: from, to: to, iid: a, target_iid: b}
          }
      end
    end)
  end

  defp body_decision(existing, rendered, revision, force) do
    case Marker.decode(existing) do
      :error when existing in [nil, ""] ->
        {:update, rendered, "empty description"}

      :error ->
        {:update, Marker.merge(existing, rendered),
         "legacy body without marker; region placed above it"}

      {:ok, %{rev: ^revision}} ->
        same_revision_decision(existing, rendered, revision, force)

      {:ok, %{rev: rev}} when rev > revision ->
        {:skip,
         "remote revision #{rev} is newer than the spec (#{revision}); update the spec first"}

      {:ok, _older} ->
        {:update, Marker.merge(existing, rendered), "spec revision advanced to #{revision}"}
    end
  end

  # Same spec revision: a byte-identical region is a no-op; a region that differs
  # only by issue references is our own earlier render; anything else is a
  # human edit that only --force-managed may overwrite.
  defp same_revision_decision(existing, rendered, revision, force) do
    edited? = Marker.managed_region_edited?(existing, rendered)

    cond do
      edited? and force ->
        {:update, Marker.merge(existing, rendered),
         "managed region overwritten (--force-managed)"}

      edited? ->
        {:skip,
         "human edit inside managed region at spec revision #{revision}; bump the revision or use --force-managed"}

      Marker.managed_region_stale?(existing, rendered) ->
        {:update, Marker.merge(existing, rendered), "issue references refreshed"}

      true ->
        :unchanged
    end
  end

  # Only the GITL taxonomy labels are managed; readiness is never projected as
  # a label (see `Reconcile`: `blocked` is a human signal), it lives in the
  # milestone's status region and in `mix milestone.inspect`.
  defp managed_label?(label) do
    Enum.any?(@managed_label_prefixes, &String.starts_with?(label, &1))
  end

  defp to_iso(nil), do: nil
  defp to_iso(%Date{} = date), do: Date.to_iso8601(date)
  defp to_iso(binary) when is_binary(binary), do: binary

  # -- execution ----------------------------------------------------------------

  defp execute(ops, spec, remote, client, client_opts, opts) do
    ops
    |> Enum.reduce_while({:ok, [], remote}, fn op, {:ok, acc, remote} ->
      case run(op, spec, remote, client, client_opts, opts) do
        {:ok, outcome, remote} ->
          Telemetry.projection_op(op.type, %{key: spec.key, issue: op.key})
          {:cont, {:ok, acc ++ [Map.put(op, :outcome, outcome)], remote}}

        {:error, reason} ->
          {:halt, {:error, {:op_failed, Map.put(op, :outcome, {:error, reason}), acc}}}
      end
    end)
  end

  defp run(
         %{type: :create_milestone, payload: payload},
         _spec,
         remote,
         client,
         client_opts,
         _opts
       ) do
    with {:ok, milestone} <- client.create_milestone(payload, client_opts) do
      {:ok, {:created, milestone.id}, %{remote | milestone: milestone}}
    end
  end

  defp run(
         %{type: :update_milestone, payload: payload},
         _spec,
         remote,
         client,
         client_opts,
         _opts
       ) do
    {id, attrs} = Map.pop(payload, :id)

    with {:ok, milestone} <- client.update_milestone(id, attrs, client_opts) do
      {:ok, :updated, %{remote | milestone: milestone}}
    end
  end

  defp run(
         %{type: :create_issue, key: key, payload: payload},
         _spec,
         remote,
         client,
         client_opts,
         _opts
       ) do
    attrs = Map.put(payload, :milestone_id, remote.milestone && remote.milestone.id)

    with {:ok, issue} <- client.create_issue_raw(attrs, client_opts) do
      {:ok, {:created, issue.iid}, %{remote | issues: Map.put(remote.issues, key, issue)}}
    end
  end

  defp run(
         %{type: :update_issue, key: key, payload: payload},
         _spec,
         remote,
         client,
         client_opts,
         _opts
       ) do
    {iid, attrs} = Map.pop(payload, :iid)

    with {:ok, issue} <- client.update_issue_raw(iid, attrs, client_opts) do
      {:ok, :updated, %{remote | issues: Map.put(remote.issues, key, issue)}}
    end
  end

  defp run(
         %{type: :relabel_issue, key: key, payload: payload},
         _spec,
         remote,
         client,
         client_opts,
         _opts
       ) do
    {iid, attrs} = Map.pop(payload, :iid)
    attrs = Map.reject(attrs, fn {_k, v} -> v == [] end)

    with {:ok, issue} <- client.update_issue_raw(iid, attrs, client_opts) do
      {:ok, :relabeled, %{remote | issues: Map.put(remote.issues, key, issue)}}
    end
  end

  defp run(
         %{type: :link, payload: %{from: from, to: to}},
         _spec,
         remote,
         client,
         client_opts,
         _opts
       ) do
    iid = remote.issues |> Map.get(from, %{}) |> Map.get(:iid)
    target = remote.issues |> Map.get(to, %{}) |> Map.get(:iid)

    if is_nil(iid) or is_nil(target) do
      {:ok, :deferred, remote}
    else
      with {:ok, outcome} <- ensure_link(client, client_opts, iid, target),
           do: {:ok, outcome, remote}
    end
  end

  defp run(%{type: type}, _spec, remote, _client, _client_opts, _opts)
       when type in [:skip, :noop] do
    {:ok, type, remote}
  end

  defp ensure_link(client, client_opts, iid, target) do
    with {:ok, links} <- client.list_issue_links(iid, client_opts),
         false <- Enum.any?(links, &(Map.get(&1, :iid) == target)) do
      # The adapter maps GitLab's 409 to `{:ok, :already_linked}` (a race with
      # another writer); report it as such, never as a fresh link.
      case client.create_issue_link(iid, target, "relates_to", client_opts) do
        {:ok, :already_linked} -> {:ok, :already_linked}
        {:ok, _link} -> {:ok, :linked}
        {:error, reason} -> {:error, reason}
      end
    else
      true -> {:ok, :already_linked}
      {:error, reason} -> {:error, reason}
    end
  end

  # After creation every iid is known: re-render bodies so dependency lines
  # point at real `#iid`s, attach issues that were created before the
  # milestone existed, and link the edges deferred in the first pass. Bodies
  # whose managed region already matches are left untouched.
  defp deferred_edges(results) do
    results
    |> Enum.filter(&(&1.type == :link and &1.outcome == :deferred))
    |> Enum.map(&{&1.payload.from, &1.payload.to})
  end

  defp second_pass(spec, remote, client, client_opts, opts, deferred) do
    validation =
      Validator.validate(spec, done: Reconcile.done(remote), blocked: Reconcile.blocked(remote))

    iids = Reconcile.iids(remote)
    revision = Spec.revision(spec)
    force = Keyword.get(opts, :force_managed, false)

    issue_updates =
      Enum.flat_map(spec.issues, fn issue ->
        second_pass_issue_op(
          spec,
          issue,
          Map.get(remote.issues, issue.key),
          validation,
          iids,
          revision,
          force,
          remote.milestone
        )
      end)

    milestone_update =
      case remote.milestone do
        nil ->
          []

        milestone ->
          spec
          |> milestone_update_ops(milestone, validation, iids, revision, force, "second pass: ")
          |> Enum.reject(&(&1.type in [:noop, :skip]))
      end

    links =
      validation
      |> link_ops(iids)
      |> Enum.filter(
        &({&1.payload.from, &1.payload.to} in deferred and Map.has_key?(&1.payload, :iid))
      )

    execute(issue_updates ++ milestone_update ++ links, spec, remote, client, client_opts, opts)
  end

  defp second_pass_issue_op(_spec, _issue, nil, _validation, _iids, _revision, _force, _ms),
    do: []

  defp second_pass_issue_op(
         spec,
         issue,
         remote_issue,
         validation,
         iids,
         revision,
         force,
         milestone
       ) do
    rendered = Render.issue_description(spec, issue, validation: validation, iids: iids)

    body =
      case body_decision(Map.get(remote_issue, :description), rendered, revision, force) do
        {:update, description, reason} ->
          [
            %{
              type: :update_issue,
              key: issue.key,
              reason: "second pass: " <> reason,
              payload: %{iid: remote_issue.iid, description: description}
            }
          ]

        _other ->
          []
      end

    body ++ milestone_assignment_op(issue.key, remote_issue, milestone)
  end

  defp project(client_opts) do
    config = Keyword.get(client_opts, :config, %{})

    Map.get(config, :project_id) ||
      :prismatic
      |> Application.get_env(Prismatic.Issues.Adapters.GitLab, [])
      |> Keyword.get(:project_id)
  end

  @doc false
  @spec finding_lines(Validation.t()) :: [String.t()]
  def finding_lines(%Validation{findings: findings}) do
    Enum.map(findings, &"#{Finding.label(&1.code)} #{&1.path}: #{&1.message}")
  end
end
