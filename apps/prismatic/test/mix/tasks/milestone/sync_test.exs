defmodule Mix.Tasks.Milestone.SyncTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Milestone.Sync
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
      gitlab_client_opts: [agent: agent]
    )

    tmp = Path.join(System.tmp_dir!(), "sync-#{System.unique_integer([:positive])}")
    File.mkdir_p!(tmp)
    spec_path = Path.join(tmp, "ares.milestone.yaml")
    File.cp!(@fixture, spec_path)

    on_exit(fn ->
      File.rm_rf!(tmp)

      if previous,
        do: Application.put_env(:prismatic, Prismatic.Milestones, previous),
        else: Application.delete_env(:prismatic, Prismatic.Milestones)
    end)

    %{agent: agent, spec_path: spec_path, tmp: tmp}
  end

  test "default is a dry run that mutates nothing", %{agent: agent, spec_path: spec_path} do
    output = capture_io(fn -> assert :ok = Sync.run([spec_path]) end)
    assert output =~ "Dry run for ares-rate-limiting — nothing was sent to GitLab"
    assert output =~ "create_milestone: no milestone titled"
    assert output =~ "create_issue adr:"
    assert FakeGitLabClient.issues(agent) == %{}
    refute File.exists?(Path.join(Path.dirname(spec_path), "ares.gitlab.json"))
  end

  test "--bodies prints the rendered descriptions", %{spec_path: spec_path} do
    output = capture_io(fn -> Sync.run([spec_path, "--bodies"]) end)
    assert output =~ "===== MILESTONE: ARES adapter rate limiting"
    assert output =~ "===== ISSUE token-bucket:"
    assert output =~ "## Acceptance Criteria"
  end

  test "--apply projects, writes the cache and a second run is idempotent", %{
    agent: agent,
    spec_path: spec_path
  } do
    output = capture_io(fn -> assert :ok = Sync.run([spec_path, "--apply"]) end)
    assert output =~ "Synced ares-rate-limiting to GitLab"
    assert output =~ "Milestone: https://gitlab.example/m"
    assert map_size(FakeGitLabClient.issues(agent)) == 6
    cache_path = Path.join(Path.dirname(spec_path), "ares.gitlab.json")
    assert File.exists?(cache_path)

    second =
      capture_io(fn -> assert :ok = Sync.run([spec_path, "--apply", "--format", "json"]) end)

    assert {:ok, decoded} = Jason.decode(second)
    refute Enum.any?(decoded["operations"], &(&1["type"] == "create_issue"))
    assert map_size(FakeGitLabClient.issues(agent)) == 6
  end

  test "an invalid spec is refused before anything is sent", %{agent: agent, tmp: tmp} do
    broken = Path.join(tmp, "broken.milestone.yaml")
    File.write!(broken, "key: broken\ntitle: Broken\nissues:\n  - key: a\n    requires: [zzz]\n")

    output =
      capture_io(fn -> assert catch_exit(Sync.run([broken, "--apply"])) == {:shutdown, 1} end)

    assert output =~ "UNKNOWN_DEPENDENCY"
    assert FakeGitLabClient.issues(agent) == %{}
  end

  test "a held lock refuses the apply and names the recovery step", %{
    agent: agent,
    spec_path: spec_path
  } do
    lock = Prismatic.Milestones.Spec.Loader.cache_path(spec_path) <> ".lock"
    File.write!(lock, "pid 4242 at 2026-08-31T00:00:00Z\n")

    err =
      capture_io(:stderr, fn ->
        capture_io(fn ->
          assert catch_exit(Sync.run([spec_path, "--apply"])) == {:shutdown, 1}
        end)
      end)

    assert err =~ "holds the lock #{lock} (pid 4242 at 2026-08-31T00:00:00Z)"
    assert err =~ "delete the lock file and retry"
    assert FakeGitLabClient.issues(agent) == %{}
    assert File.exists?(lock)
  end

  test "a GitLab failure mid-run is reported with the failing operation", %{spec_path: spec_path} do
    {:ok, agent} =
      FakeGitLabClient.start_link(fail: %{create_issue_raw: {:api_error, 403, "forbidden"}})

    Application.put_env(:prismatic, Prismatic.Milestones,
      gitlab_client: FakeGitLabClient,
      gitlab_client_opts: [agent: agent]
    )

    err =
      capture_io(:stderr, fn ->
        capture_io(fn ->
          assert catch_exit(Sync.run([spec_path, "--apply"])) == {:shutdown, 1}
        end)
      end)

    assert err =~ "operation failed: create_issue adr"
  end
end
