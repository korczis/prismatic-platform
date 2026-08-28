defmodule PrismaticWeb.Admin.SafetyProofsLive do
  @moduledoc """
  Safety verification status for the autonomy subsystems.

  This page reports what the platform actually knows about its own safety
  properties. Where a property is not evaluated, it says so; it does not
  substitute a plausible-looking number.

  ## What is real here

  - The emergency halt calls `Prismatic.Safety.MycelialSafetyBrake.activate_emergency_brake/3`,
    which is a supervised process in production. When that process is not
    reachable the page reports the halt as **not applied** rather than
    claiming operations stopped.
  - Incident counts and the recent-incident table come from
    `Prismatic.Safety.SafetyAuditLog`, a DETS-backed hash-chained log that is
    supervised unconditionally.

  ## What is deliberately absent

  The five safety theorems have real implementations, but nothing in the
  running system feeds them live evolution state, so their status is reported
  as *not evaluated* rather than *proven*. `HumanOverridePreservation` is an
  axiom by construction — its `verify/3` returns a constant and ignores its
  arguments — and is labelled as such.

  The Lean4 sources exist on disk but no process compiles or checks them, so
  the page reports file presence, not proof.

  A previous version of this page rendered a 100% safety score computed from a
  hardcoded list, `:rand.uniform` verification counts, a fabricated multi-LLM
  consensus over providers this codebase never calls, and an emergency stop
  that broadcast to a PubSub topic with no subscribers. Those are removed
  rather than rewired: per ADR-0111 decision 5, a safety claim is verifiable
  or it is not made.

  Route: `/admin/safety-proofs`
  """
  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.Safety.MycelialSafetyBrake
  alias Prismatic.Safety.SafetyAuditLog

  require Logger

  # The underlying data changes on human timescales; a 1s poll of three
  # GenServers per viewer bought nothing but load.
  @refresh_interval_ms 5_000

  @lean4_theorem_dir "apps/prismatic_lean/priv/lean4/theorems"

  # Status vocabulary, and what each term is allowed to mean:
  #
  #   :not_evaluated — the implementation examines its inputs, but no caller
  #                    supplies live system state, so it has never run in anger
  #   :axiom         — verify/3 ignores its arguments and returns a constant;
  #                    a policy declaration, not a check
  @safety_theorems [
    %{
      id: "quality_preservation",
      name: "QualityPreservation",
      formal_statement: "e.valid -> s.quality_score <= (evolve e s).quality_score",
      description: "Evolution maintains or improves quality score",
      status: :not_evaluated,
      implementation: "Prismatic.SafetyTheorems.QualityPreservation.verify/3",
      note: "Compares pre/post quality; every call site passes a hardcoded 100.0.",
      lean4_file: "quality_preservation.lean"
    },
    %{
      id: "regression_prevention",
      name: "RegressionPrevention",
      formal_statement: "e.valid -> functionality s subsetof functionality (evolve e s)",
      description: "Existing functionality preserved during evolution",
      status: :not_evaluated,
      implementation: "Prismatic.SafetyTheorems.RegressionPrevention.verify/3",
      note: "Diffs pre/post test maps for pass-to-fail transitions; no caller supplies them.",
      lean4_file: "regression_prevention.lean"
    },
    %{
      id: "safety_boundedness",
      name: "SafetyBoundedness",
      formal_statement: "forall (a : AutonomousAction), safety_metric a <= MAX_SAFE_METRIC",
      description: "All changes within predefined safety bounds",
      status: :not_evaluated,
      implementation: "Prismatic.SafetyTheorems.SafetyBoundedness.verify/3",
      note: "Checks extracted metrics against bounds; no caller supplies real metrics.",
      lean4_file: "safety_boundedness.lean"
    },
    %{
      id: "termination_guarantee",
      name: "TerminationGuarantee",
      formal_statement: "forall (s : EvolutionState), exists n, terminates_in_steps s n",
      description: "Evolution process guaranteed to terminate",
      status: :not_evaluated,
      implementation: "Prismatic.SafetyTheorems.TerminationGuarantee.verify/3",
      note: "Analyses an operation for missing timeouts; no caller supplies one.",
      lean4_file: "termination_guarantee.lean"
    },
    %{
      id: "human_override",
      name: "HumanOverridePreservation",
      formal_statement: "forall (a : AutonomousAction), human_override_capability s = ALWAYS_AVAILABLE",
      description: "Human control mechanisms preserved",
      status: :axiom,
      implementation: "Prismatic.SafetyTheorems.HumanOverridePreservation.verify/3",
      note: "Returns {:ok, :preserved} unconditionally and ignores both state arguments.",
      lean4_file: "human_override.lean"
    }
  ]

  @impl true
  @spec mount(term(), term(), term()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    if connected?(socket) do
      :timer.send_interval(@refresh_interval_ms, self(), :refresh)
    end

    {:ok,
     socket
     |> assign(:page_title, "Safety Verification Status")
     |> assign(:theorems, @safety_theorems)
     |> assign(:last_halt_result, nil)
     # The theorem file set is static; stat it once rather than on every poll.
     |> assign(:lean4, lean4_status())
     |> load_live_status()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: {:noreply, Socket.t()}
  def handle_params(_params, _url, socket) do
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: {:noreply, Socket.t()}
  def handle_event("refresh", _params, socket) do
    {:noreply, load_live_status(socket)}
  end

  # The halt reports what actually happened. Before ADR-0111 this broadcast to
  # "evolution:commands" — a topic with zero subscribers anywhere in the repo —
  # and then flashed "All autonomous evolution halted" regardless.
  def handle_event("emergency_halt", _params, socket) do
    operation_id = "dashboard-halt-" <> Base.encode16(:crypto.strong_rand_bytes(6), case: :lower)

    Logger.critical("Emergency halt requested from safety dashboard",
      operation_id: operation_id
    )

    result =
      safe_call(fn ->
        MycelialSafetyBrake.activate_emergency_brake(
          operation_id,
          :human_override,
          %{source: :safety_proofs_dashboard, requested_at: DateTime.utc_now()}
        )
      end)

    socket =
      case result do
        {:ok, {:brake_activated, brake_id}} ->
          socket
          |> assign(:last_halt_result, {:applied, brake_id})
          |> put_flash(:info, "Emergency brake activated (#{brake_id}).")

        {:ok, {:error, reason}} ->
          socket
          |> assign(:last_halt_result, {:refused, reason})
          |> put_flash(:error, "Brake refused the request: #{inspect(reason)}. Nothing was halted.")

        {:unavailable, reason} ->
          Logger.critical("Emergency halt could NOT be applied", reason: inspect(reason))

          socket
          |> assign(:last_halt_result, {:unavailable, reason})
          |> put_flash(
            :error,
            "NOT HALTED — the safety brake is not reachable (#{inspect(reason)}). " <>
              "Nothing was stopped. Escalate by another route."
          )
      end

    {:noreply, load_live_status(socket)}
  end

  @impl true
  @spec handle_info(term(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_info(:refresh, socket) do
    {:noreply, load_live_status(socket)}
  end

  def handle_info(msg, socket) do
    Logger.debug("SafetyProofsLive: unhandled message", message: inspect(msg))
    {:noreply, socket}
  end

  # Private

  defp load_live_status(socket) do
    socket
    |> assign(:brake, brake_status())
    |> assign(:audit, audit_status())
    |> assign(:checked_at, DateTime.truncate(DateTime.utc_now(), :second))
  end

  # Whether the halt control can actually reach anything. This is the one fact
  # an operator most needs from this page, so it is measured, not assumed.
  defp brake_status do
    case Process.whereis(MycelialSafetyBrake) do
      nil -> %{reachable?: false, detail: "process not running"}
      pid -> %{reachable?: true, detail: "running as #{inspect(pid)}"}
    end
  end

  defp audit_status do
    with {:ok, count} when is_integer(count) <- safe_call(&SafetyAuditLog.count/0),
         {:ok, recent} when is_list(recent) <- safe_call(fn -> SafetyAuditLog.recent(10) end) do
      %{available?: true, count: count, recent: recent}
    else
      {:unavailable, reason} -> %{available?: false, reason: inspect(reason)}
      other -> %{available?: false, reason: "unexpected shape: #{inspect(other)}"}
    end
  end

  # Reports presence only. Nothing in the running system compiles or checks
  # these files, so their existence is the entire claim being made.
  defp lean4_status do
    dir = Path.join(File.cwd!(), @lean4_theorem_dir)

    present =
      @safety_theorems
      |> Enum.filter(fn t -> File.exists?(Path.join(dir, t.lean4_file)) end)
      |> length()

    %{present: present, total: length(@safety_theorems), dir: @lean4_theorem_dir}
  end

  # A call to a collaborator that may not be running must not crash the page,
  # and must stay distinguishable from a call that returned a real value.
  #
  # Only :exit is caught, because that is how absence actually presents: an
  # unregistered name and a dead process both exit with :noproc, and an
  # overloaded one exits with :timeout. There is deliberately no rescue — an
  # exception here is a defect in this page rather than a missing collaborator,
  # and rendering "unavailable" over it would hide the very kind of bug this
  # page exists to surface.
  defp safe_call(fun) when is_function(fun, 0) do
    {:ok, fun.()}
  catch
    :exit, reason ->
      Logger.warning("Safety collaborator unavailable", reason: inspect(reason))
      {:unavailable, reason}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-950 min-h-screen">
      <div class="mb-6">
        <h1 class="text-3xl font-bold text-white">Safety Verification Status</h1>
        <p class="text-sm text-gray-400 mt-1">
          What the platform can currently demonstrate about its own safety properties.
          Unevaluated properties are shown as unevaluated.
        </p>
        <p class="text-xs text-gray-500 mt-2">
          Checked {Calendar.strftime(@checked_at, "%Y-%m-%d %H:%M:%S")} UTC
          <button phx-click="refresh" class="ml-2 text-blue-400 hover:text-blue-300">refresh</button>
        </p>
      </div>
      
    <!-- Emergency halt: reports reachability, not a hardcoded AVAILABLE -->
      <div class={"mb-8 p-4 rounded-lg border-2 #{if @brake.reachable?, do: "border-yellow-500 bg-yellow-900/20", else: "border-red-500 bg-red-900/30"}"}>
        <div class="flex items-center justify-between gap-4 flex-wrap">
          <div>
            <div class="flex items-center gap-2">
              <div class={"w-3 h-3 rounded-full #{if @brake.reachable?, do: "bg-green-500", else: "bg-red-500"}"}></div>
              <span class="text-sm font-semibold text-white">
                Emergency brake: {if @brake.reachable?, do: "REACHABLE", else: "NOT REACHABLE"}
              </span>
            </div>
            <p class="text-xs text-gray-400 mt-1">
              {@brake.detail} — calls Prismatic.Safety.MycelialSafetyBrake.activate_emergency_brake/3
            </p>
            <%= if not @brake.reachable? do %>
              <p class="text-xs text-red-300 mt-1">
                The halt button cannot stop anything while the brake process is down.
              </p>
            <% end %>
          </div>
          <button
            phx-click="emergency_halt"
            class="px-6 py-3 bg-red-600 hover:bg-red-700 text-white font-bold rounded-lg transition-colors"
          >
            EMERGENCY HALT
          </button>
        </div>

        <%= if @last_halt_result do %>
          <div class="mt-3 text-xs font-mono text-gray-300">
            Last halt attempt:
            <%= case @last_halt_result do %>
              <% {:applied, id} -> %>
                <span class="text-green-400">applied — brake {id}</span>
              <% {:refused, reason} -> %>
                <span class="text-yellow-400">refused — {inspect(reason)}</span>
              <% {:unavailable, reason} -> %>
                <span class="text-red-400">NOT HALTED — nothing was stopped ({inspect(reason)})</span>
            <% end %>
          </div>
        <% end %>
      </div>
      
    <!-- Tiles: every number here is read from a running process -->
      <div class="grid grid-cols-1 md:grid-cols-3 gap-4 mb-8">
        <div class="bg-white/5 rounded-lg p-6">
          <div class="text-sm text-gray-400 mb-1">Recorded safety incidents</div>
          <%= if @audit.available? do %>
            <div class="text-4xl font-bold text-white">{@audit.count}</div>
            <div class="text-xs text-gray-500 mt-1">from SafetyAuditLog (DETS, hash-chained)</div>
          <% else %>
            <div class="text-2xl font-bold text-gray-500">unavailable</div>
            <div class="text-xs text-gray-500 mt-1">{@audit.reason}</div>
          <% end %>
        </div>

        <div class="bg-white/5 rounded-lg p-6">
          <div class="text-sm text-gray-400 mb-1">Theorems evaluated against live state</div>
          <div class="text-4xl font-bold text-yellow-500">
            0 <span class="text-xl text-gray-500">/ {length(@theorems)}</span>
          </div>
          <div class="text-xs text-gray-500 mt-1">
            implementations exist; nothing feeds them running state
          </div>
        </div>

        <div class="bg-white/5 rounded-lg p-6">
          <div class="text-sm text-gray-400 mb-1">Lean4 sources on disk</div>
          <div class="text-4xl font-bold text-white">
            {@lean4.present} <span class="text-xl text-gray-500">/ {@lean4.total}</span>
          </div>
          <div class="text-xs text-gray-500 mt-1">present, unchecked — no process compiles them</div>
        </div>
      </div>
      
    <!-- Theorems -->
      <div class="mb-8">
        <div class="bg-white/5 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-white mb-1">Safety theorems</h2>
          <p class="text-sm text-gray-400 mb-4">
            Status reflects whether the property has been evaluated against this system,
            not whether the statement is believed to be true.
          </p>
          <div class="space-y-4">
            <%= for theorem <- @theorems do %>
              <div class={"p-4 rounded-lg border #{status_border(theorem.status)} #{status_bg(theorem.status)}"}>
                <div class="flex items-start justify-between gap-4 flex-wrap">
                  <div class="flex-1 min-w-0">
                    <h3 class="font-semibold text-white">{theorem.name}</h3>
                    <p class="text-sm text-gray-400">{theorem.description}</p>
                    <div class="mt-2 font-mono text-xs bg-gray-900 text-green-400 p-2 rounded overflow-x-auto">
                      {theorem.formal_statement}
                    </div>
                    <p class="text-xs text-gray-500 mt-2">{theorem.note}</p>
                    <p class="text-xs text-gray-600 mt-1 font-mono">{theorem.implementation}</p>
                  </div>
                  <div class="text-right">
                    <div class={"text-sm font-semibold #{status_text(theorem.status)}"}>
                      {status_label(theorem.status)}
                    </div>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
      
    <!-- Recent incidents -->
      <div class="mb-8">
        <div class="bg-white/5 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-white mb-4">Recent safety audit entries</h2>
          <%= if @audit.available? and @audit.recent != [] do %>
            <div class="overflow-x-auto">
              <table class="w-full text-sm text-left text-gray-400">
                <thead class="text-xs text-gray-300 uppercase bg-white/5">
                  <tr>
                    <th scope="col" class="px-6 py-3">Recorded</th>
                    <th scope="col" class="px-6 py-3">Severity</th>
                    <th scope="col" class="px-6 py-3">Source</th>
                    <th scope="col" class="px-6 py-3">Message</th>
                  </tr>
                </thead>
                <tbody>
                  <%= for entry <- @audit.recent do %>
                    <tr class="bg-white/5 border-b border-white/5">
                      <td class="px-6 py-4 text-xs font-mono">
                        {entry |> Map.get(:timestamp) |> format_ts()}
                      </td>
                      <td class={"px-6 py-4 text-xs font-semibold #{severity_text(Map.get(entry, :severity))}"}>
                        {entry |> Map.get(:severity) |> to_string() |> String.upcase()}
                      </td>
                      <td class="px-6 py-4 text-xs font-mono">
                        {Map.get(entry, :category)}/{Map.get(entry, :source)}
                      </td>
                      <td class="px-6 py-4 text-xs">{Map.get(entry, :message)}</td>
                    </tr>
                  <% end %>
                </tbody>
              </table>
            </div>
          <% else %>
            <p class="text-sm text-gray-500">
              <%= if @audit.available? do %>
                No entries recorded.
              <% else %>
                Audit log unavailable: {@audit.reason}
              <% end %>
            </p>
          <% end %>
        </div>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
        <.link
          navigate={~p"/admin/quality-gates"}
          class="block p-6 bg-white/5 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-white mb-2">Quality Gates</h3>
          <p class="text-sm text-gray-400">Quality gate status and violations</p>
        </.link>

        <.link
          navigate={~p"/admin/observability"}
          class="block p-6 bg-white/5 rounded-lg shadow-sm hover:shadow-md transition-shadow"
        >
          <h3 class="text-lg font-semibold text-white mb-2">Observability</h3>
          <p class="text-sm text-gray-400">Telemetry events and system monitoring</p>
        </.link>
      </div>
    </div>
    """
  end

  # Helpers

  defp status_label(:not_evaluated), do: "NOT EVALUATED"
  defp status_label(:axiom), do: "AXIOM (NOT CHECKED)"
  defp status_label(other), do: other |> to_string() |> String.upcase()

  defp status_border(:axiom), do: "border-purple-500"
  defp status_border(_), do: "border-yellow-600"

  defp status_bg(:axiom), do: "bg-purple-900/20"
  defp status_bg(_), do: "bg-yellow-900/10"

  defp status_text(:axiom), do: "text-purple-300"
  defp status_text(_), do: "text-yellow-400"

  defp severity_text(:emergency), do: "text-red-400"
  defp severity_text(:critical), do: "text-red-400"
  defp severity_text(:warning), do: "text-yellow-400"
  defp severity_text(_), do: "text-gray-400"

  defp format_ts(%DateTime{} = ts), do: Calendar.strftime(ts, "%Y-%m-%d %H:%M:%S")
  defp format_ts(other), do: inspect(other)
end
