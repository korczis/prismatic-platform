defmodule Prismatic.Milestones.GitLab.ProjectionTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Decision
  alias Prismatic.Milestones.{FakeGitLabClient, Marker, Render, Spec, Validation, Validator}
  alias Prismatic.Milestones.GitLab.{Projection, Reconcile}

  @fixture Path.expand("../../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)
  @now ~U[2026-08-31 02:00:00Z]

  setup do
    {:ok, map} = YamlElixir.read_from_file(@fixture)
    {:ok, spec} = Spec.new(map)
    {:ok, agent} = FakeGitLabClient.start_link()

    %{
      spec: spec,
      agent: agent,
      opts: [client: FakeGitLabClient, client_opts: [agent: agent], now: @now]
    }
  end

  defp accept_all(spec) do
    decisions =
      Enum.map(spec.decisions, fn %Decision{} = decision -> %{decision | status: :accepted} end)

    %{spec | decisions: decisions}
  end

  defp types(ops), do: Enum.map(ops, & &1.type)
  defp count(ops, type), do: Enum.count(ops, &(&1.type == type))

  describe "preview/2" do
    test "renders titles, labels, bodies and links without a client", %{spec: spec} do
      preview = Projection.preview(spec)
      assert %Validation{} = preview.validation
      assert preview.milestone.title == "ARES adapter rate limiting"
      assert preview.milestone.due_date == ~D[2026-10-15]

      assert Marker.decode(preview.milestone.description) ==
               {:ok, %{spec: "ares-rate-limiting", issue: nil, rev: 1}}

      assert length(preview.issues) == 6

      tb = Enum.find(preview.issues, &(&1.key == "token-bucket"))
      assert tb.labels == ["type/feat", "scope/osint", "priority/P1"]
      assert tb.description =~ "## Dependencies"

      adr = Enum.find(preview.issues, &(&1.key == "adr"))
      refute "blocked" in adr.labels

      assert {"token-bucket", "adr"} in preview.links
      assert length(preview.links) == 6
    end
  end

  describe "plan/3" do
    test "refuses an invalid spec unless allowed" do
      {:ok, broken} = Spec.new(%{key: "k"})
      assert {:error, {:invalid_spec, %Validation{}}} = Projection.plan(broken, nil)
      assert {:ok, ops, _} = Projection.plan(broken, nil, allow_invalid: true)
      assert types(ops) == [:create_milestone]
    end

    test "on an empty project plans one milestone, every issue and deferred links", %{spec: spec} do
      {:ok, ops, validation} = Projection.plan(spec, nil)
      assert Validation.valid?(validation)
      assert count(ops, :create_milestone) == 1
      assert count(ops, :create_issue) == 6
      assert count(ops, :link) == 6
      assert Enum.all?(ops, fn op -> op.type != :link or not Map.has_key?(op.payload, :iid) end)
    end
  end

  describe "apply/2" do
    test "creates everything, links dependencies, writes the cache and is idempotent", %{
      spec: spec,
      agent: agent,
      opts: opts
    } do
      dir = Path.join(System.tmp_dir!(), "projection-#{System.unique_integer([:positive])}")
      on_exit(fn -> File.rm_rf!(dir) end)
      cache_path = Path.join(dir, "ares.gitlab.json")

      assert {:ok, %{ops: ops, state: state, cache: cache}} =
               Projection.apply(spec, opts ++ [cache_path: cache_path])

      assert count(ops, :create_milestone) == 1
      assert count(ops, :create_issue) == 6
      assert count(ops, :link) >= 6
      assert Enum.count(ops, &(&1.type == :link and &1.outcome == :linked)) == 6

      # second pass rewired dependency lines to real iids
      tb = state.issues["token-bucket"]
      assert tb.description =~ "- requires `adr` #1 —"
      assert tb.milestone.id == state.milestone.id
      assert File.exists?(cache_path)
      assert cache.issues["e2e"].iid == 6
      assert cache.milestone.title == spec.title

      issues = FakeGitLabClient.issues(agent)
      assert map_size(issues) == 6
      assert issues[2].labels == Enum.sort(["type/feat", "scope/osint", "priority/P1"])

      assert Marker.decode(FakeGitLabClient.milestones(agent) |> hd() |> Map.get(:description)) ==
               {:ok, %{spec: "ares-rate-limiting", issue: nil, rev: 1}}

      # retry: nothing is created twice, links are already there
      calls_before = length(FakeGitLabClient.calls(agent))
      assert {:ok, %{ops: second}} = Projection.apply(spec, opts)
      assert count(second, :create_issue) == 0
      assert count(second, :create_milestone) == 0
      assert count(second, :update_issue) == 0
      assert Enum.all?(second, fn op -> op.type != :link or op.outcome == :already_linked end)
      assert map_size(FakeGitLabClient.issues(agent)) == 6

      # the retry read GitLab but wrote nothing
      mutating =
        FakeGitLabClient.calls(agent)
        |> Enum.drop(calls_before)
        |> Enum.map(&elem(&1, 0))
        |> Enum.filter(
          &(&1 in [
              :create_milestone,
              :update_milestone,
              :create_issue_raw,
              :update_issue_raw,
              :create_issue_link
            ])
        )

      assert mutating == []
    end

    test "a spec revision bump updates managed regions but preserves human text outside them", %{
      spec: spec,
      agent: agent,
      opts: opts
    } do
      {:ok, _} = Projection.apply(spec, opts)
      issues = FakeGitLabClient.issues(agent)
      adr = issues[1]

      FakeGitLabClient.update_issue_raw(
        1,
        %{description: "HUMAN INTRO\n" <> adr.description <> "\nHUMAN OUTRO"},
        agent: agent
      )

      bumped = %{
        spec
        | metadata: Map.put(spec.metadata, :revision, 2),
          intent: Map.put(spec.intent, :outcome, "new outcome")
      }

      {:ok, %{ops: ops}} = Projection.apply(bumped, opts)
      assert count(ops, :update_issue) >= 1

      updated = FakeGitLabClient.issues(agent)[1].description
      assert String.starts_with?(updated, "HUMAN INTRO\n")
      assert String.ends_with?(updated, "\nHUMAN OUTRO")
      assert Marker.decode(updated) == {:ok, %{spec: "ares-rate-limiting", issue: "adr", rev: 2}}
    end

    test "a human edit inside the managed region at the current revision is skipped, not overwritten",
         %{spec: spec, agent: agent, opts: opts} do
      {:ok, _} = Projection.apply(spec, opts)
      original = FakeGitLabClient.issues(agent)[1].description

      hand_edited =
        String.replace(original, "ADR captures D-001", "ADR captures D-001 (human clarification)")

      FakeGitLabClient.update_issue_raw(1, %{description: hand_edited}, agent: agent)

      {:ok, %{ops: ops}} = Projection.apply(spec, opts)
      skip = Enum.find(ops, &(&1.type == :skip and &1.key == "adr"))
      assert skip.reason =~ "human edit inside managed region"
      assert FakeGitLabClient.issues(agent)[1].description == hand_edited

      {:ok, %{ops: forced}} = Projection.apply(spec, opts ++ [force_managed: true])
      assert Enum.any?(forced, &(&1.type == :update_issue and &1.key == "adr"))
      refute FakeGitLabClient.issues(agent)[1].description =~ "human clarification"
    end

    test "a title renamed in GitLab at the current revision is kept; labels are reconciled", %{
      spec: spec,
      agent: agent,
      opts: opts
    } do
      {:ok, _} = Projection.apply(spec, opts)

      FakeGitLabClient.update_issue_raw(
        1,
        %{title: "renamed by reviewer", add_labels: ["priority/P0", "human/extra"]},
        agent: agent
      )

      {:ok, %{ops: ops}} = Projection.apply(spec, opts)

      assert Enum.any?(
               ops,
               &(&1.type == :skip and &1.key == "adr" and &1.reason =~ "title changed in GitLab")
             )

      relabel = Enum.find(ops, &(&1.type == :relabel_issue and &1.key == "adr"))
      assert relabel.payload.remove_labels == ["priority/P0"]
      assert "human/extra" in FakeGitLabClient.issues(agent)[1].labels
      assert FakeGitLabClient.issues(agent)[1].title == "renamed by reviewer"
    end

    test "done state from GitLab drives readiness; a human blocked label is read, never removed",
         %{spec: spec, agent: agent, opts: opts} do
      spec = accept_all(spec)
      {:ok, _} = Projection.apply(spec, opts)
      FakeGitLabClient.update_issue_raw(1, %{state_event: "close"}, agent: agent)
      FakeGitLabClient.update_issue_raw(3, %{add_labels: ["blocked"]}, agent: agent)

      {:ok, %{ops: ops}} = Projection.apply(spec, opts)
      refute Enum.any?(ops, &(&1.type == :relabel_issue))
      assert "blocked" in FakeGitLabClient.issues(agent)[3].labels

      {:ok, state} = Reconcile.fetch(spec, Keyword.take(opts, [:client, :client_opts]))
      assert Reconcile.done(state) == MapSet.new(["adr"])
      key3 = Enum.find_value(state.issues, fn {key, issue} -> issue.iid == 3 && key end)
      assert Reconcile.blocked(state) == %{key3 => :blocked_label}

      validation =
        Validator.validate(spec, done: Reconcile.done(state), blocked: Reconcile.blocked(state))

      assert "token-bucket" in validation.ready
      assert Map.has_key?(validation.blocked, key3)
    end

    test "a milestone renamed in GitLab is found by its marker; the spec title wins after a bump",
         %{spec: spec, agent: agent, opts: opts} do
      {:ok, %{state: state}} = Projection.apply(spec, opts)

      {:ok, _} =
        FakeGitLabClient.update_milestone(state.milestone.id, %{title: "renamed by a human"},
          agent: agent
        )

      {:ok, %{ops: ops, state: again}} = Projection.apply(spec, opts)
      assert count(ops, :create_milestone) == 0
      assert again.milestone.id == state.milestone.id
      assert Enum.any?(ops, &(&1.type == :skip and &1.reason =~ "milestone: title changed"))
      assert [%{title: "renamed by a human"}] = FakeGitLabClient.milestones(agent)

      bumped = %{spec | metadata: Map.put(spec.metadata, :revision, 2)}
      {:ok, %{ops: ops}} = Projection.apply(bumped, opts)
      assert Enum.any?(ops, &(&1.type == :update_milestone and &1.payload[:title] == spec.title))
      assert [%{title: title}] = FakeGitLabClient.milestones(agent)
      assert title == spec.title
    end

    test "a milestone with the spec title but another spec's marker is never adopted",
         %{spec: spec, agent: agent, opts: opts} do
      FakeGitLabClient.seed_milestone(agent, %{
        title: spec.title,
        description: Marker.wrap("x", %{spec: "other", issue: nil, rev: 1})
      })

      assert {:error, {:milestone_title_taken, _title, _iid}} = Projection.apply(spec, opts)
      assert FakeGitLabClient.issues(agent) == %{}
    end

    test "an issue outside the milestone is reported as drift and then attached",
         %{spec: spec, agent: agent, opts: opts} do
      milestone =
        FakeGitLabClient.seed_milestone(agent, %{
          title: spec.title,
          description: Render.milestone_full_description(spec)
        })

      adr = Spec.issue(spec, "adr")

      FakeGitLabClient.seed_issue(agent, %{
        title: adr.title,
        description: Render.issue_description(spec, adr),
        milestone: nil
      })

      {:ok, state} = Reconcile.fetch(spec, Keyword.take(opts, [:client, :client_opts]))
      assert Enum.any?(state.drift, &(&1.key == "adr" and &1.kind == :milestone_mismatch))

      {:ok, %{ops: ops}} = Projection.apply(spec, opts)

      assert Enum.any?(
               ops,
               &(&1.type == :update_issue and &1.key == "adr" and
                   &1.payload[:milestone_id] == milestone.id)
             )

      assert FakeGitLabClient.issues(agent)[1].milestone.id == milestone.id
    end

    @tag :tmp_dir
    test "a second apply of the same spec from this checkout is refused while the lock exists",
         %{spec: spec, opts: opts, tmp_dir: dir} do
      cache_path = Path.join(dir, "ares.gitlab.json")
      File.write!(cache_path <> ".lock", "pid 1")
      opts = Keyword.put(opts, :cache_path, cache_path)

      assert {:error, {:sync_in_progress, _lock}} = Projection.apply(spec, opts)

      File.rm!(cache_path <> ".lock")
      assert {:ok, _} = Projection.apply(spec, opts)
      refute File.exists?(cache_path <> ".lock")
      assert File.exists?(cache_path)
    end

    test "an adapter failure halts the run and reports the failing operation", %{spec: spec} do
      {:ok, agent} =
        FakeGitLabClient.start_link(fail: %{create_issue_raw: {:api_error, 403, "forbidden"}})

      opts = [client: FakeGitLabClient, client_opts: [agent: agent], now: @now]

      assert {:error, {:op_failed, failed, done_ops}} = Projection.apply(spec, opts)
      assert failed.type == :create_issue
      assert failed.outcome == {:error, {:api_error, 403, "forbidden"}}
      assert types(done_ops) == [:create_milestone]
      assert map_size(FakeGitLabClient.issues(agent)) == 0
    end

    test "describe/1 gives a one-line summary" do
      assert Projection.describe(%{
               type: :create_issue,
               key: "a",
               reason: "new",
               outcome: {:created, 3}
             }) == "create_issue a: new → {:created, 3}"

      assert Projection.describe(%{type: :noop, key: nil, reason: "up to date"}) ==
               "noop: up to date"
    end
  end

  test "rendered bodies are byte-stable across renders (idempotency precondition)", %{spec: spec} do
    a = Render.issue_description(spec, Spec.issue(spec, "e2e"))
    b = Render.issue_description(spec, Spec.issue(spec, "e2e"))
    assert a == b
  end
end
