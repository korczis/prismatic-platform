defmodule PrismaticWeb.Intelligence.FusionLiveTest do
  @moduledoc """
  LiveView tests for `PrismaticWeb.Intelligence.FusionLive` through its route.

  GitLab #2133: every test called `live(conn, ~p"/intelligence/fusion")` and got 404.
  The route is declared inside `scope "/hub"` (live_session :hub, behind
  :secure_authenticated_browser), so the page lives at `/hub/intelligence/fusion` and
  needs a logged-in user; `/intelligence/fusion` reaches only the router's catch-all
  `/*path` 404 route. That catch-all also satisfies `~p`, so the wrong path compiled
  without a warning. The tests now log in and use the real path.

  Fixing the path exposed defects the 404 had hidden, fixed with these tests:

    * The OSINT execution handlers used `put_in/3` on the socket struct, so the first
      `:osint_execution_*` message killed the LiveView.
    * Form labels came from `String.capitalize/1` ("Registration_id").
    * The validation message was only flashed, and a hub page renders the flash only
      in the static root layout, so it never appeared; it is now also shown in
      `#fusion-error`.

  The old tests also waited for `{:flash, ...}` messages that LiveViewTest never sends,
  and asserted text the page shows in every state. They are replaced by checks that fail
  when the behaviour is missing.

  The 404 had also hidden workflow defects, fixed with the "workflow" tests:

    * A catalogue that listed no tool for the entity type started a workflow that
      waited at the OSINT stage for ever; it is now refused with the reason.
    * DD enrichment started when the tools whose start message had arrived were done,
      not the tools launched, so it could start early and more than once; a failure
      never started it.
    * Reset gave the page a new session id but kept the old session's subscriptions,
      so a workflow started after a reset never received an event.

  Workflows run against a ToolRegistry stand-in listing two company tools, with the
  `:fusion_tool_runner` env set to a runner that only reports which tools were
  launched. No simulated tool execution runs; the tests send the execution events
  themselves, in the order each case needs. Mount and refusal against a dormant or
  exiting registry are covered by `PrismaticWeb.DormantToolRegistryLiveTest`.
  """

  # ToolRegistryStub swaps the globally registered ToolRegistry name.
  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  alias PrismaticWeb.ToolRegistryStub

  @moduletag :integration

  @form "form[phx-submit=start_workflow]"

  @company %{"name" => "Test Company", "domain" => "test.com", "registration_id" => "12345"}

  @alpha {__MODULE__, %{slug: "fusion-alpha", name: "Fusion alpha", category: :czech}}
  @beta {__MODULE__, %{slug: "fusion-beta", name: "Fusion beta", category: :czech}}

  setup [:register_and_log_in_user, :record_tool_launches]

  # Replaces the simulated tool execution: a launch is reported to the test process
  # and nothing is broadcast, so every execution event in a test is one it sent.
  defp record_tool_launches(_context) do
    test_pid = self()

    Application.put_env(:prismatic_web, :fusion_tool_runner, fn tool, _entity, session_id ->
      send(test_pid, {:tool_launched, tool.slug, session_id})
    end)

    on_exit(fn -> Application.delete_env(:prismatic_web, :fusion_tool_runner) end)
  end

  defp with_company_tools(fun), do: ToolRegistryStub.with_registry_listing([@alpha, @beta], fun)

  defp evidence_count(view, event) do
    view |> render() |> String.split(~s(data-evidence-event="#{event}")) |> length() |> Kernel.-(1)
  end

  # DD and Academy run as simulated tasks that broadcast to the session topics; the
  # workflow is complete when its last evidence entry is rendered (polled for up to 10 s).
  defp await_workflow_completed(view, tries \\ 500)
  defp await_workflow_completed(_view, 0), do: flunk("the workflow did not complete")

  defp await_workflow_completed(view, tries) do
    if has_element?(view, "[data-evidence-event=workflow_completed]") do
      :ok
    else
      receive do
      after
        20 -> await_workflow_completed(view, tries - 1)
      end
    end
  end

  defp mount_fusion(conn) do
    {:ok, view, html} = live(conn, ~p"/hub/intelligence/fusion")
    {view, html}
  end

  defp start_company_workflow(view) do
    view |> element(@form) |> render_submit(%{"entity" => @company})
  end

  defp session_id(view) do
    [_, session_id] = Regex.run(~r/Session: (fusion_[0-9a-f]+)/, render(view))
    session_id
  end

  describe "route" do
    test "the page is served at /hub/intelligence/fusion to a logged-in user", %{conn: conn} do
      {_view, html} = mount_fusion(conn)

      assert html =~ "Intelligence Fusion"
      assert html =~ "Unified OSINT → DD → Academy workflow orchestration"
    end

    test "/intelligence/fusion reaches only the catch-all 404 route" do
      route = Phoenix.Router.route_info(PrismaticWeb.Router, "GET", "/intelligence/fusion", "")

      assert %{route: "/*path", plug: PrismaticWeb.ErrorController, plug_opts: :not_found} =
               route

      refute Map.has_key?(route, :phoenix_live_view)
    end

    test "an anonymous request is redirected, not served" do
      assert {:error, {:redirect, %{to: to}}} = live(build_conn(), ~p"/hub/intelligence/fusion")
      assert to =~ "login"
    end
  end

  describe "input stage" do
    test "offers every entity type and every workflow stage", %{conn: conn} do
      {view, _html} = mount_fusion(conn)

      for type <- ~w(company person domain ip email) do
        assert has_element?(view, "button[phx-click=select_entity_type][phx-value-type=#{type}]")
      end

      for stage <- ["Entity Input", "OSINT Execution", "DD Enrichment", "Academy Analysis", "Evidence Synthesis"] do
        assert render(view) =~ stage
      end

      assert has_element?(view, "button[phx-click=reset_workflow]")
      refute has_element?(view, "button[phx-click=pause_workflow]")
    end

    test "shows the fields and labels of the selected entity type", %{conn: conn} do
      {view, _html} = mount_fusion(conn)

      expected = %{
        "company" => [{"name", "Name"}, {"domain", "Domain"}, {"registration_id", "Registration ID"}],
        "person" => [{"name", "Name"}, {"email", "Email"}, {"phone", "Phone"}],
        "domain" => [{"domain", "Domain"}, {"subdomain", "Subdomain"}],
        "ip" => [{"ip_address", "IP Address"}, {"cidr", "CIDR"}],
        "email" => [{"email_address", "Email Address"}, {"domain", "Domain"}]
      }

      for {type, fields} <- expected do
        view |> element("button[phx-value-type=#{type}]") |> render_click()
        form = view |> element(@form) |> render()

        for {name, label} <- fields do
          assert has_element?(view, "#{@form} input[name='entity[#{name}]']"), "#{type}: #{name}"
          assert form =~ label, "#{type}: #{label}"
        end
      end
    end

    test "a submit without entity fields is refused like an empty form", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)

        render_hook(view, "start_workflow", %{})

        assert view |> element("#fusion-error") |> render() =~ "Please fill in all required fields"
        refute_received {:tool_launched, _, _}
      end)
    end

    test "an incomplete form stays on the input stage and says why", %{conn: conn} do
      ToolRegistryStub.with_registry_listing([], fn ->
        {view, _html} = mount_fusion(conn)

        view |> element(@form) |> render_submit(%{"entity" => %{"name" => "Only a name"}})

        assert view |> element("#fusion-error") |> render() =~ "Please fill in all required fields"
        assert has_element?(view, @form)
        refute has_element?(view, "button[phx-click=pause_workflow]")
      end)
    end
  end

  describe "workflow controls" do
    test "a complete form starts the workflow and shows the entity summary", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        html = start_company_workflow(view)

        refute has_element?(view, @form)
        refute has_element?(view, "#fusion-error")
        assert has_element?(view, "button[phx-click=pause_workflow]")
        assert html =~ "COMPANY"
        assert html =~ "Registration ID:"
        assert html =~ "12345"
      end)
    end

    test "pause and resume toggle the workflow", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)

        view |> element("button[phx-click=pause_workflow]") |> render_click()
        assert has_element?(view, "button[phx-click=resume_workflow]")
        refute has_element?(view, "button[phx-click=pause_workflow]")

        view |> element("button[phx-click=resume_workflow]") |> render_click()
        assert has_element?(view, "button[phx-click=pause_workflow]")
      end)
    end

    test "reset returns to the input stage with a new session", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        first_session = session_id(view)
        start_company_workflow(view)

        html = view |> element("button[phx-click=reset_workflow]") |> render_click()

        assert has_element?(view, @form)
        assert html =~ "Start Intelligence Fusion"
        refute session_id(view) == first_session
      end)
    end

    # Before the fix the LiveView stayed subscribed to the first session's topics, so
    # the second workflow's events never arrived and its tools stayed queued.
    test "a workflow started after a reset receives its own session's events", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        first_session = session_id(view)
        start_company_workflow(view)
        view |> element("button[phx-click=reset_workflow]") |> render_click()

        start_company_workflow(view)
        second_session = session_id(view)
        assert_receive {:tool_launched, "fusion-alpha", ^second_session}

        broadcast = fn session, message ->
          Phoenix.PubSub.broadcast(Prismatic.PubSub, "osint:execution:#{session}", message)
        end

        broadcast.(first_session, {:osint_execution_started, "fusion-beta", "run_old"})
        broadcast.(second_session, {:osint_execution_started, "fusion-alpha", "run_new"})

        assert has_element?(view, "[data-osint-tool=fusion-alpha][data-osint-status=running]")
        assert has_element?(view, "[data-osint-tool=fusion-beta][data-osint-status=queued]")

        # The second workflow runs to the end: reset returned DD and Academy to idle.
        send(view.pid, {:osint_execution_complete, "fusion-alpha", %{findings: []}})
        send(view.pid, {:osint_execution_complete, "fusion-beta", %{findings: []}})
        await_workflow_completed(view)
        assert evidence_count(view, "dd_started") == 1
      end)
    end

    test "an event for a tool the workflow did not launch is dropped", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)

        send(view.pid, {:osint_execution_started, "fusion-stranger", "run_x"})
        send(view.pid, {:osint_execution_complete, "fusion-stranger", %{findings: []}})

        refute has_element?(view, "[data-osint-tool=fusion-stranger]")
        assert render(view) =~ "(0/2)"
      end)
    end

    test "export broadcasts the session's results on its fusion topic", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        session_id = session_id(view)
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "intelligence:fusion:#{session_id}")
        start_company_workflow(view)

        view |> element("button[phx-click=export_results]") |> render_click()

        assert_receive {:export_generated, %{session_id: ^session_id, entity: @company}}
      end)
    end
  end

  # Before the fix a catalogue with no tool for the entity type started a workflow that
  # launched nothing and stayed at the OSINT stage with no error.
  describe "workflow refusal" do
    test "an empty catalogue refuses the workflow and says why", %{conn: conn} do
      ToolRegistryStub.with_registry_listing([], fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)

        assert view |> element("#fusion-error") |> render() =~ "No OSINT tools discovered yet"
        assert has_element?(view, @form)
        refute has_element?(view, "button[phx-click=pause_workflow]")
        refute_received {:tool_launched, _, _}
      end)
    end

    test "a catalogue with no tool for the entity type refuses the workflow", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        view |> element("button[phx-value-type=ip]") |> render_click()

        view
        |> element(@form)
        |> render_submit(%{"entity" => %{"ip_address" => "192.0.2.1", "cidr" => "192.0.2.0/24"}})

        assert view |> element("#fusion-error") |> render() =~
                 "No OSINT tool in the catalogue supports IP Address entities"

        assert has_element?(view, @form)
        refute_received {:tool_launched, _, _}
      end)
    end

    test "an empty catalogue at mount is read again on submit", %{conn: conn} do
      ToolRegistryStub.with_registry_listing([], fn ->
        {view, _html} = mount_fusion(conn)

        with_company_tools(fn ->
          start_company_workflow(view)

          assert has_element?(view, "button[phx-click=pause_workflow]")
          assert_received {:tool_launched, "fusion-alpha", _}
        end)
      end)
    end
  end

  # Before the fix the settle check counted only the tools whose start message had
  # arrived, so DD enrichment started after the first tool and again after each later
  # one, and a failure never started it.
  describe "OSINT settlement" do
    test "every launched tool is listed as queued when the workflow starts", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        html = start_company_workflow(view)

        assert_received {:tool_launched, "fusion-alpha", _}
        assert_received {:tool_launched, "fusion-beta", _}
        assert html =~ "(0/2)"
        assert has_element?(view, "[data-osint-tool=fusion-alpha][data-osint-status=queued]")
        assert has_element?(view, "[data-osint-tool=fusion-beta][data-osint-status=queued]")
      end)
    end

    test "DD enrichment starts once, after the last launched tool settles", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)

        send(view.pid, {:osint_execution_started, "fusion-alpha", "run_1"})
        send(view.pid, {:osint_execution_complete, "fusion-alpha", %{findings: []}})
        # A redelivered completion counts once.
        send(view.pid, {:osint_execution_complete, "fusion-alpha", %{findings: []}})
        assert render(view) =~ "(1/2)"
        assert render(view) =~ "Success: 1 | Failed: 0"
        assert evidence_count(view, "osint_completed") == 1
        assert evidence_count(view, "dd_started") == 0

        send(view.pid, {:osint_execution_started, "fusion-beta", "run_2"})
        send(view.pid, {:osint_execution_failed, "fusion-beta", :timeout})
        await_workflow_completed(view)

        # A late or repeated event starts nothing more.
        send(view.pid, {:osint_execution_complete, "fusion-beta", %{findings: []}})
        send(view.pid, {:dd_pipeline_started, %{}})

        assert evidence_count(view, "dd_started") == 1
        assert evidence_count(view, "academy_started") == 1
        assert evidence_count(view, "workflow_completed") == 1
      end)
    end

    test "a workflow whose every tool failed stops and says so", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)

        send(view.pid, {:osint_execution_failed, "fusion-alpha", :timeout})
        send(view.pid, {:osint_execution_failed, "fusion-beta", {:http_error, 503}})

        assert view |> element("#fusion-error") |> render() =~
                 "Every OSINT tool failed; DD enrichment was not started"

        refute has_element?(view, "button[phx-click=pause_workflow]")
        assert render(view) =~ "(2/2)"
        assert evidence_count(view, "dd_started") == 0

        # A late completion of a failed tool does not start DD after all.
        send(view.pid, {:osint_execution_complete, "fusion-alpha", %{findings: []}})
        assert render(view) =~ "SKIPPED"
        assert evidence_count(view, "dd_started") == 0

        view |> element("button[phx-click=reset_workflow]") |> render_click()
        assert has_element?(view, @form)
        refute has_element?(view, "#fusion-error")
      end)
    end

    test "a second submit while a workflow runs launches nothing", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)
        assert_received {:tool_launched, "fusion-alpha", _}
        assert_received {:tool_launched, "fusion-beta", _}

        render_hook(view, "start_workflow", %{"entity" => @company})

        assert view |> element("#fusion-error") |> render() =~ "reset it to start another"
        refute_received {:tool_launched, _, _}
        assert has_element?(view, "[data-osint-tool=fusion-alpha][data-osint-status=queued]")
      end)
    end
  end

  # The DD and Academy clauses match only while that stage runs. Without the explicit
  # drop clause an event from a run abandoned by a reset, or a late one after the stage
  # was skipped, found no clause, raised FunctionClauseError and killed the LiveView.
  describe "stale DD and Academy events" do
    @stale_events [
      {:dd_pipeline_started, %{}},
      {:dd_pipeline_progress, 40},
      {:dd_pipeline_complete, [%{id: "stale-entity"}]},
      {:academy_generation_started, %{title: "stale"}},
      {:academy_generation_progress, 60},
      {:academy_generation_complete, [%{id: "stale-case"}]}
    ]

    defp send_stale_events(view) do
      ExUnit.CaptureLog.capture_log([level: :debug], fn ->
        Enum.each(@stale_events, &send(view.pid, &1))
        # render/1 is a call to the LiveView, so every event above has been handled.
        render(view)
      end)
    end

    defp stage_status(view, stage) do
      [status] =
        view
        |> render()
        |> Floki.parse_document!()
        |> Floki.attribute("#fusion-#{stage}-status", "data-stage-status")

      status
    end

    test "an event outside the running stage is dropped while idle", %{conn: conn} do
      {view, _html} = mount_fusion(conn)

      log = send_stale_events(view)

      assert Process.alive?(view.pid)
      assert stage_status(view, "dd") == "idle"
      assert stage_status(view, "academy") == "idle"
      assert has_element?(view, @form)

      for event <- ~w(dd_started dd_completed academy_started academy_completed) do
        assert evidence_count(view, event) == 0, event
      end

      for {event, _payload} <- @stale_events do
        assert log =~ "dropped stale #{event}", "#{event} was not dropped explicitly"
      end
    end

    test "a late event after an all-failed run starts no stage", %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)
        send(view.pid, {:osint_execution_failed, "fusion-alpha", :timeout})
        send(view.pid, {:osint_execution_failed, "fusion-beta", :timeout})
        assert stage_status(view, "dd") == "skipped"

        log = send_stale_events(view)

        assert Process.alive?(view.pid)
        assert stage_status(view, "dd") == "skipped"
        assert stage_status(view, "academy") == "idle"
        assert evidence_count(view, "dd_completed") == 0
        assert evidence_count(view, "academy_started") == 0
        assert log =~ "dropped stale dd_pipeline_complete: dd_status=skipped"
      end)
    end

    test "reset after an all-failed run returns DD to idle and a second workflow completes",
         %{conn: conn} do
      with_company_tools(fn ->
        {view, _html} = mount_fusion(conn)
        start_company_workflow(view)
        send(view.pid, {:osint_execution_failed, "fusion-alpha", :timeout})
        send(view.pid, {:osint_execution_failed, "fusion-beta", :timeout})
        assert stage_status(view, "dd") == "skipped"

        view |> element("button[phx-click=reset_workflow]") |> render_click()
        assert stage_status(view, "dd") == "idle"
        assert stage_status(view, "academy") == "idle"

        start_company_workflow(view)
        session = session_id(view)
        assert_receive {:tool_launched, "fusion-alpha", ^session}
        assert_receive {:tool_launched, "fusion-beta", ^session}

        send(view.pid, {:osint_execution_complete, "fusion-alpha", %{findings: []}})
        send(view.pid, {:osint_execution_complete, "fusion-beta", %{findings: []}})
        await_workflow_completed(view)

        assert evidence_count(view, "dd_started") == 1
        assert evidence_count(view, "academy_completed") == 1
        assert stage_status(view, "dd") == "completed"
        assert stage_status(view, "academy") == "completed"
      end)
    end
  end

  # Before the fix each handler called put_in/3 on the socket struct, which has no
  # Access implementation, so the first message killed the LiveView and the next
  # render/1 exited.
  describe "OSINT execution events" do
    test "a started tool is listed as running", %{conn: conn} do
      {view, _html} = mount_fusion(conn)

      send(view.pid, {:osint_execution_started, "fusion-test-tool", "run_1"})
      html = render(view)

      assert html =~ "fusion-test-tool"
      assert html =~ "RUNNING"
      assert html =~ "(0/1)"
    end

    test "progress updates the running tool's bar", %{conn: conn} do
      {view, _html} = mount_fusion(conn)

      send(view.pid, {:osint_execution_started, "fusion-test-tool", "run_1"})
      send(view.pid, {:osint_execution_progress, "fusion-test-tool", 50})

      assert render(view) =~ "width: 50%"
    end

    test "completion and failure are counted and shown", %{conn: conn} do
      {view, _html} = mount_fusion(conn)

      send(view.pid, {:osint_execution_started, "fusion-done-tool", "run_1"})
      send(view.pid, {:osint_execution_started, "fusion-failed-tool", "run_2"})
      send(view.pid, {:osint_execution_complete, "fusion-done-tool", %{findings: []}})
      send(view.pid, {:osint_execution_failed, "fusion-failed-tool", {:http_error, 503}})

      html = render(view)

      assert html =~ "COMPLETED"
      assert html =~ "FAILED"
      assert html =~ "{:http_error, 503}"
      assert html =~ "Success: 1 | Failed: 1"
    end
  end
end
