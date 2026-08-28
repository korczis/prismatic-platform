defmodule PrismaticWeb.Admin.SafetyProofsLiveTest do
  @moduledoc """
  Tests for the safety verification status page.

  The page's contract, per ADR-0111 decision 5, is that it reports what the
  platform can demonstrate and says so plainly where it can demonstrate
  nothing. These tests assert that contract in both directions: the honest
  labels are present, and the specific fabrications this page previously
  rendered are absent.

  The prior version of this suite asserted the fabrications — `html =~
  "AVAILABLE"` for a hardcoded boolean, `"Multi-LLM Consensus"` for providers
  the codebase never calls — and so would have passed forever while the page
  misled its reader.
  """
  use PrismaticWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Admin.SafetyProofsLive

  @moduletag :live_view
  @moduletag :safety_proofs

  describe "module structure" do
    test "module is defined with the LiveView callbacks" do
      assert Code.ensure_loaded?(SafetyProofsLive)
      assert function_exported?(SafetyProofsLive, :mount, 3)
      assert function_exported?(SafetyProofsLive, :render, 1)
      assert function_exported?(SafetyProofsLive, :handle_event, 3)
      assert function_exported?(SafetyProofsLive, :handle_info, 2)
    end

    test "moduledoc states what is real and what is absent" do
      {:docs_v1, _, :elixir, _, %{"en" => doc}, _, _} = Code.fetch_docs(SafetyProofsLive)

      assert doc =~ "not evaluated"
      assert doc =~ "ADR-0111"

      refute doc =~ "Mathematical Safety Guarantees",
             "the moduledoc must not restate the claim this page was rewritten to stop making"
    end
  end

  describe "source-level guarantees" do
    # These guards hunt for strings that the page's own moduledoc and comments
    # legitimately mention, because that prose documents exactly what was removed.
    # Grepping the raw file therefore makes the detector match its own
    # documentation and fail on a clean file — so strip the prose first and
    # assert against code only.
    @source "lib/prismatic_web/live/admin/safety_proofs_live.ex"
            |> File.read!()
            |> String.replace(~r/@moduledoc\s+"""\n.*?\n\s*"""/s, "")
            |> String.split("\n")
            |> Enum.reject(&String.starts_with?(String.trim_leading(&1), "#"))
            |> Enum.join("\n")

    test "executes no randomised values" do
      refute @source =~ ":rand.uniform",
             ":rand.uniform on a safety page produces a number that looks measured and is not"
    end

    test "does not broadcast the halt to a topic with no subscribers" do
      refute @source =~ "evolution:commands",
             "the halt must call the supervised brake, not broadcast into the void"
    end

    test "the halt calls the real supervised brake" do
      assert @source =~ "MycelialSafetyBrake.activate_emergency_brake"
    end

    test "incident counts come from the audit log rather than a literal" do
      assert @source =~ "SafetyAuditLog"
    end
  end

  describe "rendering" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "reports theorem status as unevaluated rather than proven", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      assert html =~ "NOT EVALUATED"
      assert html =~ "AXIOM (NOT CHECKED)"

      # The four theorems whose implementations do examine their inputs, and the
      # one that returns a constant, must all still be named — the page reports
      # their status honestly, it does not hide them.
      assert html =~ "QualityPreservation"
      assert html =~ "RegressionPrevention"
      assert html =~ "SafetyBoundedness"
      assert html =~ "TerminationGuarantee"
      assert html =~ "HumanOverridePreservation"
    end

    @tag :requires_auth
    test "makes none of the claims the page was rewritten to drop", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      refute html =~ "Mathematical Safety Guarantees"
      refute html =~ "Multi-LLM Consensus"
      refute html =~ "Axiomatically Preserved"

      refute html =~ "Safety Score",
             "a percentage computed from a hardcoded list is not a safety score"
    end

    @tag :requires_auth
    test "reports brake reachability instead of a hardcoded AVAILABLE", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      # Guardians are disabled in test (config/test.exs), so the brake is not
      # running here — and the page must say so rather than show a green light.
      assert html =~ "Emergency brake:"
      assert html =~ "NOT REACHABLE"
      assert html =~ "cannot stop anything"
    end
  end

  defmodule RaisingBrake do
    @moduledoc false
    # A collaborator that is alive but cannot answer. A GenServer that raises
    # inside handle_call crashes its own process, so the caller observes :exit —
    # which is why safe_call/1 needs no rescue to survive a misbehaving peer.
    use GenServer

    def start_link(name), do: GenServer.start_link(__MODULE__, :ok, name: name)

    @impl GenServer
    def init(:ok), do: {:ok, %{}}

    @impl GenServer
    def handle_call(_request, _from, state) do
      raise "collaborator is alive but broken"
      {:reply, :never, state}
    end
  end

  describe "emergency halt against a working brake" do
    setup [:register_and_log_in_user]

    setup do
      # Guardians are off in test, so the brake is started explicitly here to
      # exercise the branch the page exists to report: an actual halt.
      start_supervised!(Prismatic.Safety.MycelialSafetyBrake)
      :ok
    end

    @tag :requires_auth
    test "reports the brake as reachable", %{conn: conn} do
      {:ok, _view, html} = live(conn, ~p"/admin/safety-proofs")

      assert html =~ "REACHABLE"
      refute html =~ "NOT REACHABLE"
    end

    @tag :requires_auth
    test "reports an applied halt with the brake id", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/safety-proofs")

      html =
        view
        |> element("button[phx-click=\"emergency_halt\"]")
        |> render_click()

      assert html =~ "Last halt attempt:"

      refute html =~ "NOT HALTED",
             "a reachable brake that accepted the request must not be reported as a failure"
    end
  end

  describe "a brake that is alive but broken" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "is reported as NOT HALTED, not as a halt", %{conn: conn} do
      # The most dangerous state on this page: the brake answers Process.whereis,
      # so it looks reachable, but it cannot act. This also answers the concern
      # that catching only :exit leaves the page exposed to a misbehaving peer —
      # a raise inside the peer's handle_call kills the peer, so the caller sees
      # :exit, the page survives, and the operator is told nothing was stopped.
      start_supervised!(
        {RaisingBrake, Prismatic.Safety.MycelialSafetyBrake},
        id: :raising_brake
      )

      {:ok, view, html} = live(conn, ~p"/admin/safety-proofs")
      assert html =~ "REACHABLE", "precondition: the broken brake must look reachable"

      html =
        view
        |> element("button[phx-click=\"emergency_halt\"]")
        |> render_click()

      assert html =~ "NOT HALTED",
             "a brake that looks alive but cannot act must still report a failure to halt"
    end
  end

  describe "emergency halt" do
    setup [:register_and_log_in_user]

    @tag :requires_auth
    test "reports NOT HALTED when the brake is unreachable", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/admin/safety-proofs")

      html =
        view
        |> element("button[phx-click=\"emergency_halt\"]")
        |> render_click()

      # This is the assertion that matters most on this page. The previous
      # implementation flashed "All autonomous evolution halted" unconditionally,
      # while broadcasting to a topic nothing subscribed to.
      assert html =~ "NOT HALTED",
             "an unreachable brake must be reported as a failure to halt, never as a halt"

      refute html =~ "All autonomous evolution halted"
    end
  end
end
