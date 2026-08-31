defmodule Mix.Tasks.Milestone.InspectTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Milestone.Inspect
  alias Prismatic.Milestones
  alias Prismatic.Milestones.FakeGitLabClient

  @fixture Path.expand("../../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.IO)
    on_exit(fn -> Mix.shell(previous_shell) end)
    {:ok, agent} = FakeGitLabClient.start_link()
    previous = Application.get_env(:prismatic, Prismatic.Milestones)

    Application.put_env(:prismatic, Prismatic.Milestones,
      gitlab_client: FakeGitLabClient,
      gitlab_client_opts: [agent: agent],
      executors: [Prismatic.AIBridge.Provider.MockClaude]
    )

    on_exit(fn ->
      if previous,
        do: Application.put_env(:prismatic, Prismatic.Milestones, previous),
        else: Application.delete_env(:prismatic, Prismatic.Milestones)
    end)

    %{agent: agent}
  end

  test "local inspection lists issues, graph, readiness, execution and evidence" do
    output = capture_io(fn -> assert :ok = Inspect.run([@fixture]) end)
    assert output =~ "GitLab: not reconciled (pass --remote)"

    assert output =~
             "ready       —      adr — docs(osint): record the ARES rate-limit policy decision"

    assert output =~ "blocked     —      token-bucket"
    assert output =~ "adr: eligible · needs implement, modify_repository · L1 · claude_code"
    assert output =~ "unresolved decisions: D-002"
    assert output =~ "AUTONOMOUS EXECUTION: BLOCKED"
  end

  test "--remote reconciles with GitLab and shows iids, states and drift", %{agent: agent} do
    {:ok, spec, _} = Milestones.load(@fixture)
    {:ok, _} = Milestones.sync(spec, nil, client: FakeGitLabClient, client_opts: [agent: agent])
    FakeGitLabClient.update_issue_raw(1, %{state_event: "close", title: "renamed"}, agent: agent)
    FakeGitLabClient.update_issue_raw(2, %{add_labels: ["status/in-progress"]}, agent: agent)

    output = capture_io(fn -> assert :ok = Inspect.run([@fixture, "--remote"]) end)
    assert output =~ "GitLab: milestone #1 (active)"
    assert output =~ "done        #1     adr"
    assert output =~ "in_progress #2     token-bucket"
    assert output =~ "adr: title_changed — renamed"
  end

  test "--format json is machine readable", %{agent: agent} do
    {:ok, spec, _} = Milestones.load(@fixture)
    {:ok, _} = Milestones.sync(spec, nil, client: FakeGitLabClient, client_opts: [agent: agent])

    output = capture_io(fn -> Inspect.run([@fixture, "--remote", "--format", "json"]) end)
    assert {:ok, decoded} = Jason.decode(output)
    assert decoded["remote"]["milestone"]["iid"] == 1
    assert decoded["remote"]["issues"]["adr"]["iid"] == 1
    assert decoded["execution"]["adr"]["verdict"] == "eligible"
    assert decoded["execution"]["adr"]["specification"]["goal"] =~ "ADR captures D-001"

    assert decoded["execution"]["adr"]["specification"]["extensions"] == %{
             "provider_specific" => %{}
           }
  end

  test "a failing GitLab client is reported, not swallowed" do
    {:ok, agent} =
      FakeGitLabClient.start_link(
        fail: %{find_milestone_by_title: {:api_error, 401, "unauthorized"}}
      )

    Application.put_env(:prismatic, Prismatic.Milestones,
      gitlab_client: FakeGitLabClient,
      gitlab_client_opts: [agent: agent]
    )

    output =
      capture_io(:stderr, fn ->
        assert catch_exit(capture_io(fn -> Inspect.run([@fixture, "--remote"]) end)) ==
                 {:shutdown, 1}
      end)

    assert output =~ "could not reconcile with GitLab"
  end
end
