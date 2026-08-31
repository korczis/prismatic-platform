defmodule Mix.Tasks.Milestone.SharedTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  alias Mix.Tasks.Milestone.Shared
  alias Prismatic.Milestones.{Finding, Spec, Validator}

  @fixture Path.expand("../../../fixtures/milestones/ares_rate_limiting.milestone.yaml", __DIR__)

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.IO)
    on_exit(fn -> Mix.shell(previous_shell) end)
    previous = Application.get_env(:prismatic, Prismatic.Milestones)
    on_exit(fn -> restore(previous) end)
    :ok
  end

  defp restore(nil), do: Application.delete_env(:prismatic, Prismatic.Milestones)
  defp restore(previous), do: Application.put_env(:prismatic, Prismatic.Milestones, previous)

  test "bootstrap/0 starts the libraries the tasks need" do
    assert :ok = Shared.bootstrap()
    assert Enum.any?(Application.started_applications(), &match?({:yaml_elixir, _, _}, &1))
  end

  test "check_switches!/1 and format!/1 fail loudly on typos" do
    assert :ok = Shared.check_switches!([])

    assert_raise Mix.Error, ~r/unknown or invalid option\(s\): --stricted/, fn ->
      Shared.check_switches!([{"--stricted", nil}])
    end

    assert Shared.format!([]) == "text"
    assert Shared.format!(format: "json") == "json"
    assert_raise Mix.Error, ~r/unknown --format "yaml"/, fn -> Shared.format!(format: "yaml") end
  end

  test "load!/1 loads by path and raises precise errors" do
    assert {%Spec{key: "ares-rate-limiting"}, @fixture} = Shared.load!(@fixture)
    assert_raise Mix.Error, ~r/usage: mix milestone/, fn -> Shared.load!(nil) end
    assert_raise Mix.Error, ~r/spec not found/, fn -> Shared.load!("no-such-milestone-xyz") end
  end

  test "client_opts/1 prefers the configured test client, otherwise passes env credentials" do
    Application.put_env(:prismatic, Prismatic.Milestones,
      gitlab_client: Some.Module,
      gitlab_client_opts: [agent: :pid]
    )

    assert Shared.client_opts(%{"GITLAB_TOKEN" => "x"}) ==
             [client: Some.Module, client_opts: [agent: :pid]]

    Application.delete_env(:prismatic, Prismatic.Milestones)

    env = %{
      "GITLAB_TOKEN" => "secret",
      "GITLAB_PROJECT_ID" => "group/project",
      "GITLAB_API_BASE" => ""
    }

    assert Shared.client_opts(env) ==
             [client_opts: [config: %{token: "secret", project_id: "group/project"}]]

    assert Shared.client_opts(%{}) == [client_opts: [config: %{}]]

    oauth = String.duplicate("ab", 32)

    assert [client_opts: [config: %{token: ^oauth, auth_scheme: :bearer}]] =
             Shared.client_opts(%{"GITLAB_TOKEN" => oauth})

    assert [client_opts: [config: %{auth_scheme: :private_token}]] =
             Shared.client_opts(%{
               "GITLAB_TOKEN" => oauth,
               "GITLAB_AUTH_SCHEME" => "private_token"
             })
  end

  test "print_validation/1 renders findings, graph, readiness and verdict" do
    {spec, _} = Shared.load!(@fixture)
    validation = Validator.validate(spec)
    output = capture_io(fn -> Shared.print_validation(validation) end)

    assert output =~ "== Milestone ares-rate-limiting"
    assert output =~ "[WARN ] UNRESOLVED_DECISION decisions.D-002"
    assert output =~ "level 0: adr"
    assert output =~ "critical path: adr -> token-bucket -> adapter-integration"
    assert output =~ "Ready: adr"
    assert output =~ "token-bucket — requires adr"
    assert output =~ "AUTONOMOUS EXECUTION: BLOCKED"
  end

  test "print_findings/1, print_ops/1, print_drift/1 handle empty and non-empty input" do
    assert capture_io(fn -> Shared.print_findings([]) end) =~ "Findings: none"

    assert capture_io(fn ->
             Shared.print_findings([Finding.new(:dag_cycle, "issues", "a -> b -> a")])
           end) =~ "[ERROR] DAG_CYCLE"

    assert capture_io(fn -> Shared.print_ops([]) end) =~ "Operations: none"

    assert capture_io(fn ->
             Shared.print_ops([%{type: :noop, key: nil, reason: "up to date"}])
           end) =~ "- noop: up to date"

    assert capture_io(fn -> Shared.print_drift([]) end) =~ "Drift: none"

    assert capture_io(fn ->
             Shared.print_drift([%{key: "a", kind: :title_changed, detail: "x"}])
           end) =~ "a: title_changed — x"
  end

  test "fail/1 exits with a shutdown status" do
    assert catch_exit(capture_io(:stderr, fn -> Shared.fail("nope") end)) == {:shutdown, 1}
  end
end
