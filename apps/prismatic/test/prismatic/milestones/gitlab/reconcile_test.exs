defmodule Prismatic.Milestones.GitLab.ReconcileTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones.{FakeGitLabClient, Marker, Render, Spec}
  alias Prismatic.Milestones.GitLab.Reconcile
  alias Prismatic.Milestones.GitLab.Reconcile.State

  doctest Reconcile

  @fixture Path.expand("../../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  setup do
    {:ok, map} = YamlElixir.read_from_file(@fixture)
    {:ok, spec} = Spec.new(map)
    {:ok, agent} = FakeGitLabClient.start_link()
    %{spec: spec, agent: agent, opts: [client: FakeGitLabClient, client_opts: [agent: agent]]}
  end

  test "empty project: no milestone, no issues, no drift", %{spec: spec, opts: opts} do
    assert {:ok, %State{milestone: nil, issues: issues, drift: [], statuses: %{}}} =
             Reconcile.fetch(spec, opts)

    assert issues == %{}
    assert Reconcile.done(%State{}) == MapSet.new()
  end

  test "matches remote issues by marker, falls back to title, derives statuses and drift", %{
    spec: spec,
    agent: agent,
    opts: opts
  } do
    milestone =
      FakeGitLabClient.seed_milestone(agent, %{
        title: spec.title,
        description: Render.milestone_description(spec)
      })

    adr = Spec.issue(spec, "adr")
    tb = Spec.issue(spec, "token-bucket")

    # 1. marker match, closed -> done; human note outside the region is fine
    FakeGitLabClient.seed_issue(agent, %{
      title: adr.title,
      description: "human note\n" <> Render.issue_description(spec, adr),
      state: "closed",
      milestone: Map.take(milestone, [:id, :iid, :title])
    })

    # 2. marker match, human edit INSIDE the managed region at the same revision, human block
    edited =
      Render.issue_description(spec, tb)
      |> String.replace("A reusable token bucket", "A hand-edited sentence")

    FakeGitLabClient.seed_issue(agent, %{
      title: "renamed by a human",
      description: edited,
      labels: ["status/blocked", "blocked", "status/in-progress"],
      milestone: Map.take(milestone, [:id, :iid, :title])
    })

    # 3. legacy issue: no marker, matched by exact title inside the milestone
    FakeGitLabClient.seed_issue(agent, %{
      title: Spec.issue(spec, "docs").title,
      description: "legacy body",
      milestone: Map.take(milestone, [:id, :iid, :title])
    })

    # 4. unrelated issue in the milestone
    FakeGitLabClient.seed_issue(agent, %{
      title: "something a human added",
      description: "",
      milestone: Map.take(milestone, [:id, :iid, :title])
    })

    # 5. issue carrying a marker for ANOTHER spec must be ignored
    FakeGitLabClient.seed_issue(agent, %{
      title: "other",
      description: Marker.wrap("x", %{spec: "other-spec", issue: "adr", rev: 1})
    })

    assert {:ok, state} = Reconcile.fetch(spec, opts)
    assert state.milestone.id == milestone.id
    assert Map.keys(state.issues) |> Enum.sort() == ["adr", "docs", "token-bucket"]
    assert state.statuses == %{"adr" => :done, "token-bucket" => :blocked, "docs" => :open}
    assert Reconcile.done(state) == MapSet.new(["adr"])
    assert Reconcile.blocked(state) == %{"token-bucket" => :blocked_label}
    assert Reconcile.iids(state) == %{"adr" => 1, "token-bucket" => 2, "docs" => 3}

    kinds = state.drift |> Enum.map(&{&1.key, &1.kind}) |> Enum.sort()
    assert {"token-bucket", :title_changed} in kinds
    assert {"token-bucket", :managed_region_edited} in kinds
    assert {"docs", :legacy_body} in kinds
    assert {nil, :unmatched_remote_issue} in kinds
    refute {"adr", :managed_region_edited} in kinds
    assert length(state.unmatched) == 1
  end

  test "a remote revision ahead of the spec is reported", %{spec: spec, agent: agent, opts: opts} do
    adr = Spec.issue(spec, "adr")
    newer = Marker.wrap("future body", %{spec: spec.key, issue: "adr", rev: 5})
    FakeGitLabClient.seed_issue(agent, %{title: adr.title, description: newer})

    assert {:ok, state} = Reconcile.fetch(spec, opts)

    assert [%{key: "adr", kind: :revision_ahead}] =
             Enum.filter(state.drift, &(&1.kind == :revision_ahead))
  end

  test "client errors propagate", %{spec: spec} do
    {:ok, agent} =
      FakeGitLabClient.start_link(fail: %{list_issues_raw: {:api_error, 500, "boom"}})

    assert {:error, {:api_error, 500, "boom"}} =
             Reconcile.fetch(spec, client: FakeGitLabClient, client_opts: [agent: agent])
  end

  test "match/2 never assigns two remote issues to one key" do
    {:ok, spec} = Spec.new(%{key: "k", title: "t", issues: [%{key: "a", title: "A"}]})
    body = Marker.wrap("x", %{spec: "k", issue: "a", rev: 1})

    {matched, unmatched} =
      Reconcile.match(spec, [
        %{iid: 1, title: "A", description: body},
        %{iid: 2, title: "A", description: body}
      ])

    assert Map.keys(matched) == ["a"]
    assert [%{iid: 2}] = unmatched
  end

  test "match/2 never title-matches an issue whose marker belongs to another spec" do
    {:ok, spec} = Spec.new(%{key: "k", title: "t", issues: [%{key: "a", title: "A"}]})
    foreign = Marker.wrap("x", %{spec: "other-spec", issue: "a", rev: 1})
    milestone_marker = Marker.wrap("x", %{spec: "k", issue: nil, rev: 1})

    {matched, unmatched} =
      Reconcile.match(spec, [
        %{iid: 1, title: "A", description: foreign},
        %{iid: 2, title: "A", description: milestone_marker},
        %{iid: 3, title: "A", description: "legacy body without a marker"}
      ])

    assert %{"a" => %{iid: 3}} = matched
    assert Enum.map(unmatched, & &1.iid) == [1, 2]
  end

  test "status/done on an open issue is completed, not done: dependents stay blocked", %{
    spec: spec,
    agent: agent,
    opts: opts
  } do
    adr = Spec.issue(spec, "adr")

    FakeGitLabClient.seed_issue(agent, %{
      title: adr.title,
      description: Render.issue_description(spec, adr),
      state: "opened",
      labels: ["status/done"]
    })

    {:ok, state} = Reconcile.fetch(spec, opts)
    assert state.statuses["adr"] == :completed
    assert Reconcile.done(state) == MapSet.new()
  end
end
