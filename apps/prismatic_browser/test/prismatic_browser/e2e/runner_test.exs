defmodule PrismaticBrowser.E2E.RunnerTest do
  @moduledoc """
  Smoke tests for the E2E Runner.

  These tests run without a real browser. They validate:

    * Preflight behaviour against an unreachable URL
    * Scenario aggregation logic (passed vs failed)
    * Artifact directory creation and report writing
    * Failure aggregation when a scenario reports failed assertions
  """

  use ExUnit.Case, async: false

  alias PrismaticBrowser.E2E.Runner
  alias PrismaticBrowser.E2E.Scenarios.HealthCheck

  @tmp_root Path.join(System.tmp_dir!(), "prismatic_e2e_runner_test")

  setup do
    File.rm_rf!(@tmp_root)
    File.mkdir_p!(@tmp_root)
    # Reset the Test adapter Agent before each test. Without this, queued
    # responses and call history persist across tests, causing scenarios
    # past the first to receive stale or unexpected responses, which the
    # Runner observes as `EXIT killed` from the scenario task.
    PrismaticBrowser.Adapters.Test.reset()
    on_exit(fn -> File.rm_rf!(@tmp_root) end)
    {:ok, artifact_root: @tmp_root}
  end

  defmodule AlwaysPassScenario do
    @behaviour PrismaticBrowser.E2E.Scenario
    @impl true
    def name, do: "always_pass"
    @impl true
    def description, do: "in-memory scenario that always passes"
    @impl true
    def run(_ctx, _opts) do
      {:ok,
       %{
         url: "http://localhost/test",
         status: 200,
         assertions: [%{ok: true, label: "trivially true", detail: nil}]
       }}
    end
  end

  defmodule AlwaysFailScenario do
    @behaviour PrismaticBrowser.E2E.Scenario
    @impl true
    def name, do: "always_fail"
    @impl true
    def description, do: "in-memory scenario that always fails an assertion"
    @impl true
    def run(_ctx, _opts) do
      {:ok,
       %{
         url: "http://localhost/test",
         status: 200,
         assertions: [
           %{ok: true, label: "first ok", detail: nil},
           %{ok: false, label: "expected X but got Y", detail: "deliberate fail"}
         ]
       }}
    end
  end

  defmodule ConsoleErrorScenario do
    @behaviour PrismaticBrowser.E2E.Scenario
    @impl true
    def name, do: "console_error"
    @impl true
    def description, do: "scenario with a console.error captured"
    @impl true
    def run(_ctx, _opts) do
      {:ok,
       %{
         url: "http://localhost/test",
         status: 200,
         assertions: [%{ok: true, label: "page loaded", detail: nil}],
         console: [%{"type" => "error", "text" => "boom", "timestamp" => "now"}]
       }}
    end
  end

  defmodule Http500Scenario do
    @behaviour PrismaticBrowser.E2E.Scenario
    @impl true
    def name, do: "http_500"
    @impl true
    def description, do: "scenario where a sub-request returned 500"
    @impl true
    def run(_ctx, _opts) do
      {:ok,
       %{
         url: "http://localhost/test",
         status: 200,
         assertions: [%{ok: true, label: "page rendered", detail: nil}],
         failed_responses: [%{"status" => 500, "url" => "http://localhost/api/x"}]
       }}
    end
  end

  describe "preflight" do
    test "fails fast when base_url is unreachable", %{artifact_root: root} do
      assert {:error, {:preflight_unreachable, _}} =
               Runner.run(
                 base_url: "http://127.0.0.1:1",
                 artifact_dir: root,
                 scenarios: [AlwaysPassScenario]
               )
    end
  end

  describe "scenario aggregation" do
    test "all-pass scenarios produce a :passed run", %{artifact_root: root} do
      assert {:ok, summary} =
               run_with_skip_preflight(
                 root: root,
                 scenarios: [AlwaysPassScenario]
               )

      assert summary.status == :passed
      assert length(summary.scenarios) == 1
      assert hd(summary.scenarios).status == :passed
    end

    test "any failed assertion makes the run :failed", %{artifact_root: root} do
      assert {:ok, summary} =
               run_with_skip_preflight(
                 root: root,
                 scenarios: [AlwaysPassScenario, AlwaysFailScenario]
               )

      assert summary.status == :failed
      [pass, fail] = summary.scenarios
      assert pass.status == :passed
      assert fail.status == :failed
      assert fail.error =~ "assertion(s) failed"
    end

    test "console.error counts as failure", %{artifact_root: root} do
      assert {:ok, summary} =
               run_with_skip_preflight(
                 root: root,
                 scenarios: [ConsoleErrorScenario]
               )

      assert summary.status == :failed
      [s] = summary.scenarios
      assert s.error =~ "console error"
    end

    test "HTTP 5xx counts as failure", %{artifact_root: root} do
      assert {:ok, summary} =
               run_with_skip_preflight(
                 root: root,
                 scenarios: [Http500Scenario]
               )

      assert summary.status == :failed
      [s] = summary.scenarios
      assert s.error =~ "5xx"
    end
  end

  describe "report writing" do
    test "writes report.json and report.md to the artifact dir", %{artifact_root: root} do
      assert {:ok, summary} =
               run_with_skip_preflight(
                 root: root,
                 scenarios: [AlwaysPassScenario]
               )

      assert File.exists?(Path.join(summary.artifact_dir, "report.json"))
      assert File.exists?(Path.join(summary.artifact_dir, "report.md"))

      json = File.read!(Path.join(summary.artifact_dir, "report.json"))
      decoded = Jason.decode!(json)
      assert decoded["status"] == "passed"
      assert is_list(decoded["scenarios"])

      md = File.read!(Path.join(summary.artifact_dir, "report.md"))
      assert md =~ "Prismatic E2E Browser Run"
      assert md =~ "PASSED"
      assert md =~ "always_pass"
    end
  end

  describe "HealthCheck scenario unit-style" do
    test "name and description are stable" do
      assert HealthCheck.name() == "health_check"
      assert HealthCheck.description() =~ "/health"
    end
  end

  # ----- helpers -----

  defp run_with_skip_preflight(opts) do
    # Bypass HTTP preflight by pointing at a stub that ignores the call.
    # The Runner only does a GET on /health; we stub that via :httpc by
    # using a base_url that resolves to a tiny in-test plug. To keep this
    # test fast and deterministic, we instead start a tiny HTTP listener.
    {:ok, listener_pid, port} = start_stub_listener()

    try do
      Runner.run(
        base_url: "http://127.0.0.1:#{port}",
        artifact_dir: opts[:root],
        scenarios: opts[:scenarios],
        driver: PrismaticBrowser.Adapters.Test
      )
    after
      stop_stub_listener(listener_pid)
    end
  end

  defp start_stub_listener do
    {:ok, listen_socket} =
      :gen_tcp.listen(0, [:binary, packet: :raw, active: false, reuseaddr: true])

    {:ok, port} = :inet.port(listen_socket)

    # Plain spawn (NOT spawn_link) so killing the listener does not propagate
    # back to the test process via the linked-process exit signal.
    pid = spawn(fn -> accept_loop(listen_socket) end)

    {:ok, {pid, listen_socket}, port}
  end

  defp accept_loop(listen_socket) do
    case :gen_tcp.accept(listen_socket, 1_000) do
      {:ok, client} ->
        spawn(fn -> handle_client(client) end)
        accept_loop(listen_socket)

      {:error, :timeout} ->
        accept_loop(listen_socket)

      {:error, :closed} ->
        :ok
    end
  end

  defp handle_client(client) do
    case :gen_tcp.recv(client, 0, 2_000) do
      {:ok, _request} ->
        body = ~s({"status":"ok"})

        response =
          "HTTP/1.1 200 OK\r\n" <>
            "Content-Type: application/json\r\n" <>
            "Content-Length: #{byte_size(body)}\r\n" <>
            "Connection: close\r\n\r\n" <>
            body

        :gen_tcp.send(client, response)
        :gen_tcp.close(client)

      _ ->
        :gen_tcp.close(client)
    end
  end

  defp stop_stub_listener({pid, listen_socket}) do
    :gen_tcp.close(listen_socket)
    Process.exit(pid, :normal)
  end
end
