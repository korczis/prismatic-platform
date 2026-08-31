defmodule Prismatic.MilestonesTest do
  use ExUnit.Case, async: true

  alias Prismatic.Milestones
  alias Prismatic.Milestones.{FakeGitLabClient, Spec, Validation}
  alias Prismatic.Milestones.GitLab.Reconcile.State

  @fixture Path.expand("../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  setup do
    {:ok, spec, path} = Milestones.load(@fixture)
    {:ok, agent} = FakeGitLabClient.start_link()

    %{
      spec: spec,
      path: path,
      agent: agent,
      client: [client: FakeGitLabClient, client_opts: [agent: agent]]
    }
  end

  test "load/1 and validate/2", %{spec: spec} do
    assert %Spec{key: "ares-rate-limiting"} = spec
    assert %Validation{} = validation = Milestones.validate(spec)
    assert validation.ready == ["adr"]
  end

  test "status/2 without remote reports local readiness and an execution plan for ready issues",
       %{spec: spec} do
    {:ok, status} = Milestones.status(spec, executors: [Prismatic.AIBridge.Provider.MockClaude])
    assert status.remote == nil
    assert Map.keys(status.execution) == ["adr"]
    assert status.execution["adr"].verdict == :eligible
    assert status.cache == nil
  end

  test "status/2 with remote folds GitLab state into readiness", %{
    spec: spec,
    agent: agent,
    client: client
  } do
    {:ok, _} = Milestones.sync(spec, nil, client)
    FakeGitLabClient.update_issue_raw(1, %{state_event: "close"}, agent: agent)

    {:ok, status} = Milestones.status(spec, [remote: true] ++ client)
    assert %State{} = status.remote
    assert status.validation.done == ["adr"]
    assert status.validation.ready == ["token-bucket"]
  end

  test "plan/2 is a dry run and sync/3 writes the cache next to the spec", %{
    spec: spec,
    agent: agent,
    client: client
  } do
    {:ok, ops, validation, %State{milestone: nil}} = Milestones.plan(spec, client)
    assert Validation.valid?(validation)
    assert Enum.any?(ops, &(&1.type == :create_milestone))
    assert FakeGitLabClient.issues(agent) == %{}

    dir = Path.join(System.tmp_dir!(), "milestones-facade-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    spec_path = Path.join(dir, "ares.milestone.yaml")
    File.cp!(@fixture, spec_path)

    {:ok, %{cache: cache}} = Milestones.sync(spec, spec_path, client)
    assert File.exists?(Path.join(dir, "ares.gitlab.json"))
    assert map_size(cache.issues) == 6
    assert map_size(FakeGitLabClient.issues(agent)) == 6
  end

  test "preview/2 delegates to the projection", %{spec: spec} do
    assert %{milestone: %{title: "ARES adapter rate limiting"}, issues: issues} =
             Milestones.preview(spec)

    assert length(issues) == 6
  end
end
