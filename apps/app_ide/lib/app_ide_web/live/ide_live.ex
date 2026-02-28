defmodule AppIdeWeb.IdeLive do
  @moduledoc """
  Main IDE LiveView interface.

  Provides a browser-based IDE experience with:
  - File explorer panel (left sidebar) with icons, breadcrumbs, file type detection
  - Code editor area (center) with line numbers and syntax-aware display
  - Terminal/output panel (bottom) with formatted output and clear button
  - Claude Code panel (right) with conversation history and artifact gallery
  - Activity bar (far left) for view switching
  - Status bar (bottom) with connection state, job progress, keyboard shortcuts
  - Keyboard shortcuts overlay (Ctrl+Shift+P)
  - Mobile-responsive layout with collapsible panels

  ## Architecture

  All operations are submitted as jobs through `AppIde.Jobs.Executor`.
  No direct file system access occurs from the LiveView process.
  Real-time updates are received via PubSub subscriptions.
  """

  use AppIdeWeb, :live_view

  alias AppIde.Claude.Relay
  alias AppIde.Device
  alias AppIde.Jobs.{Executor, Registry}
  alias AppIde.Session

  import AppIdeWeb.MobileComponents

  require Logger

  # ---------------------------------------------------------------------------
  # Mount & Params
  # ---------------------------------------------------------------------------

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(params, _session, socket) do
    workspaces = Application.get_env(:app_ide, :workspace_allowlist, [])

    # Device detection from connect params
    device_info = detect_device(socket)
    ui = Device.ui_defaults(device_info.class)

    socket =
      socket
      |> assign(:page_title, "AppIde - Browser IDE")
      |> assign(:workspaces, workspaces)
      |> assign(:session_id, nil)
      |> assign(:workspace, nil)
      |> assign(:file_tree, [])
      |> assign(:current_path, "")
      |> assign(:selected_file, nil)
      |> assign(:file_content, nil)
      |> assign(:file_loading, false)
      |> assign(:terminal_lines, ["Welcome to AppIde. Select a workspace to begin."])
      |> assign(:jobs, [])
      |> assign(:sidebar_collapsed, ui.sidebar_collapsed)
      |> assign(:terminal_expanded, ui.terminal_expanded)
      |> assign(:terminal_visible, ui.terminal_visible)
      |> assign(:view_mode, :explorer)
      |> assign(:claude_panel_open, false)
      |> assign(:claude_streaming, false)
      |> assign(:claude_output, [])
      |> assign(:claude_artifacts, [])
      |> assign(:claude_job_id, nil)
      |> assign(:claude_prompt, "")
      |> assign(:show_shortcuts, false)
      |> assign(:connected, connected?(socket))
      |> assign(:active_jobs_count, 0)
      # File view and context menu state
      |> assign(:file_view_mode, :tree)
      |> assign(:file_view_mode, :tree)
      |> assign(:context_menu, nil)
      # Git state
      |> assign(:git_status, %{staged: [], unstaged: [], untracked: []})
      |> assign(:git_commit_message, "")
      # Mobile-first state
      |> assign(:device_info, device_info)
      |> assign(:device_class, device_info.class)
      |> assign(:mobile_tab, :editor)
      |> assign(:mobile_drawer_open, false)
      |> assign(:claude_panel_mode, ui.claude_panel_mode)
      |> assign(:show_activity_bar, ui.show_activity_bar)
      |> assign(:touch_enabled, device_info.touch_enabled)
      # Tunnel health state
      |> assign(:tunnel_status, :unknown)
      |> assign(:tunnel_latency_ms, nil)

    case params do
      %{"session_id" => session_id} ->
        case Session.Registry.get_session(session_id) do
          {:ok, session} ->
            if connected?(socket) do
              Phoenix.PubSub.subscribe(AppIde.PubSub, "ide:session:#{session_id}")
              Phoenix.PubSub.subscribe(AppIde.PubSub, "claude:session:#{session_id}")
              Phoenix.PubSub.subscribe(AppIde.PubSub, "tunnel:health")
            end

            {:ok,
             socket
             |> assign(:session_id, session_id)
             |> assign(:workspace, session.workspace)
             |> load_file_tree(session.workspace, "")}

          {:error, :not_found} ->
            {:ok,
             socket
             |> put_flash(:error, "Session not found or expired")
             |> push_navigate(to: ~p"/ide")}
        end

      _ ->
        {:ok, socket}
    end
  end

  @impl true
  @spec handle_params(map(), String.t(), Phoenix.LiveView.Socket.t()) ::
          {:noreply, Phoenix.LiveView.Socket.t()}
  def handle_params(_params, _uri, socket) do
    {:noreply, socket}
  end

  # ---------------------------------------------------------------------------
  # Event Handlers
  # ---------------------------------------------------------------------------

  @impl true
  def handle_event("select_workspace", %{"workspace" => workspace}, socket) do
    case Session.Registry.create_session(workspace) do
      {:ok, session_id} ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(AppIde.PubSub, "ide:session:#{session_id}")
          Phoenix.PubSub.subscribe(AppIde.PubSub, "claude:session:#{session_id}")
          Phoenix.PubSub.subscribe(AppIde.PubSub, "tunnel:health")
        end

        {:noreply,
         socket
         |> assign(:session_id, session_id)
         |> assign(:workspace, workspace)
         |> assign(:terminal_lines, ["Session started: #{session_id}", "Workspace: #{workspace}"])
         |> load_file_tree(workspace, "")
         |> push_patch(to: ~p"/ide/session/#{session_id}")}

      {:error, :workspace_not_allowed} ->
        {:noreply, put_flash(socket, :error, "Workspace not in allowlist")}

      {:error, :max_sessions_reached} ->
        {:noreply, put_flash(socket, :error, "Maximum session limit reached")}
    end
  end

  @impl true
  def handle_event("select_file", %{"path" => relative_path}, socket) do
    session_id = socket.assigns.session_id
    workspace = socket.assigns.workspace

    # The template provides the full relative path (current_path + filename)
    Session.Registry.touch(session_id)

    case Executor.submit(session_id, :read_file, %{path: relative_path, workspace: workspace}) do
      {:ok, _job_id} ->
        {:noreply,
         socket
         |> assign(:selected_file, relative_path)
         |> assign(:file_loading, true)
         |> assign(:page_title, "#{Path.basename(relative_path)} - AppIde")
         |> add_terminal_line("Reading: #{relative_path}")
         |> refresh_jobs()}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to read file: #{inspect(reason)}")
         |> add_terminal_line("ERROR: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("navigate_directory", %{"path" => relative_path}, socket) do
    workspace = socket.assigns.workspace

    # The template provides the full relative path (current_path + dir name)
    {:noreply,
     socket
     |> assign(:current_path, relative_path)
     |> load_file_tree(workspace, relative_path)}
  end

  @impl true
  def handle_event("navigate_up", _params, socket) do
    workspace = socket.assigns.workspace
    current = socket.assigns.current_path

    parent =
      case Path.dirname(current) do
        "." -> ""
        dir -> dir
      end

    {:noreply, socket |> assign(:current_path, parent) |> load_file_tree(workspace, parent)}
  end

  @impl true
  def handle_event("toggle_sidebar", _params, socket) do
    {:noreply, update(socket, :sidebar_collapsed, &(!&1))}
  end

  @impl true
  def handle_event("toggle_terminal", _params, socket) do
    {:noreply, update(socket, :terminal_expanded, &(!&1))}
  end

  @impl true
  def handle_event("toggle_terminal_visible", _params, socket) do
    {:noreply, update(socket, :terminal_visible, &(!&1))}
  end

  @impl true
  def handle_event("clear_terminal", _params, socket) do
    {:noreply, assign(socket, :terminal_lines, [])}
  end

  @impl true
  def handle_event("toggle_claude_panel", _params, socket) do
    {:noreply, update(socket, :claude_panel_open, &(!&1))}
  end

  @impl true
  def handle_event("toggle_shortcuts", _params, socket) do
    {:noreply, update(socket, :show_shortcuts, &(!&1))}
  end

  @impl true
  def handle_event("set_view_mode", %{"mode" => mode}, socket) do
    {:noreply, assign(socket, :view_mode, String.to_existing_atom(mode))}
  end

  @impl true
  def handle_event("toggle_file_view", _params, socket) do
    new_mode = if socket.assigns.file_view_mode == :tree, do: :list, else: :tree
    {:noreply, assign(socket, :file_view_mode, new_mode)}
  end

  @impl true
  def handle_event("open_context_menu", %{"x" => x, "y" => y, "type" => type, "id" => id}, socket) do
    {:noreply,
     assign(socket, :context_menu, %{
       # Simple bound check to prevent overflow
       x: min(x, 1000),
       y: min(y, 800),
       type: String.to_existing_atom(type),
       id: id
     })}
  end

  @impl true
  def handle_event("close_context_menu", _params, socket) do
    {:noreply, assign(socket, :context_menu, nil)}
  end

  @impl true
  def handle_event("navigate_to_aiad", _params, socket) do
    {:noreply, push_navigate(socket, to: ~p"/ide/aiad")}
  end

  @impl true
  def handle_event("save_file", %{"path" => path, "value" => content}, socket) do
    session_id = socket.assigns.session_id
    workspace = socket.assigns.workspace

    Session.Registry.touch(session_id)

    case Executor.submit(session_id, :write_file, %{
           path: path,
           workspace: workspace,
           content: content
         }) do
      {:ok, _job_id} ->
        {:noreply,
         socket
         |> put_flash(:info, "File saved")
         |> assign(:file_content, content)
         |> add_terminal_line("Saved: #{path}")}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to save file: #{inspect(reason)}")
         |> add_terminal_line("Save error: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("editor_content_changed", %{"value" => _value, "path" => _path}, socket) do
    # Optional: Handle auto-save or dirty state tracking here
    {:noreply, socket}
  end

  @impl true
  def handle_event("claude_analyze", _params, socket) do
    socket = submit_claude_job(socket, :analyze)
    {:noreply, socket}
  end

  @impl true
  def handle_event("claude_suggest_diff", _params, socket) do
    socket = submit_claude_job(socket, :suggest_diff)
    {:noreply, socket}
  end

  @impl true
  def handle_event("claude_explain_changes", _params, socket) do
    socket = submit_claude_job(socket, :explain_changes)
    {:noreply, socket}
  end

  @impl true
  def handle_event("claude_submit_prompt", %{"prompt" => prompt}, socket) do
    socket = submit_claude_job(socket, :analyze, %{context: prompt})
    {:noreply, assign(socket, :claude_prompt, "")}
  end

  @impl true
  def handle_event("claude_cancel", _params, socket) do
    if job_id = socket.assigns.claude_job_id do
      Relay.cancel_job(job_id)
    end

    {:noreply,
     socket
     |> assign(:claude_streaming, false)
     |> add_terminal_line("Claude job cancelled")}
  end

  @impl true
  def handle_event("update_claude_prompt", %{"value" => value}, socket) do
    {:noreply, assign(socket, :claude_prompt, value)}
  end

  # ---------------------------------------------------------------------------
  # Mobile Event Handlers
  # ---------------------------------------------------------------------------

  @impl true
  def handle_event("mobile_set_tab", %{"tab" => tab}, socket) do
    tab_atom = String.to_existing_atom(tab)

    socket =
      case tab_atom do
        :explorer ->
          assign(socket, mobile_tab: :explorer, mobile_drawer_open: true)

        :claude ->
          assign(socket, mobile_tab: :claude, claude_panel_open: true)

        other ->
          assign(socket, mobile_tab: other)
      end

    {:noreply, socket}
  end

  @impl true
  def handle_event("mobile_swipe", %{"direction" => direction}, socket) do
    tab_order = [:explorer, :editor, :terminal, :claude]
    current_idx = Enum.find_index(tab_order, &(&1 == socket.assigns.mobile_tab)) || 1

    new_idx =
      case direction do
        "left" -> min(current_idx + 1, length(tab_order) - 1)
        "right" -> max(current_idx - 1, 0)
        _ -> current_idx
      end

    new_tab = Enum.at(tab_order, new_idx)
    {:noreply, assign(socket, :mobile_tab, new_tab)}
  end

  @impl true
  def handle_event("mobile_close_drawer", _params, socket) do
    {:noreply, assign(socket, :mobile_drawer_open, false)}
  end

  @impl true
  def handle_event("viewport_changed", %{"width" => width, "device_class" => class_str}, socket) do
    device_class =
      case class_str do
        "mobile" -> :mobile
        "tablet" -> :tablet
        _ -> :desktop
      end

    ui = Device.ui_defaults(device_class)

    socket =
      socket
      |> assign(:device_class, device_class)
      |> assign(:touch_enabled, device_class in [:mobile, :tablet])
      |> assign(:show_activity_bar, ui.show_activity_bar)
      |> assign(:claude_panel_mode, ui.claude_panel_mode)
      |> assign(:device_info, Device.with_viewport(socket.assigns.device_info, width))

    {:noreply, socket}
  end

  @impl true
  def handle_event("end_session", _params, socket) do
    if session_id = socket.assigns.session_id do
      Session.Registry.destroy_session(session_id)
    end

    {:noreply,
     socket
     |> assign(:session_id, nil)
     |> assign(:workspace, nil)
     |> assign(:file_tree, [])
     |> assign(:selected_file, nil)
     |> assign(:file_content, nil)
     |> assign(:terminal_lines, ["Session ended. Select a workspace to begin."])
     |> assign(:page_title, "AppIde - Browser IDE")
     |> push_navigate(to: ~p"/ide")}
  end

  @impl true
  def handle_event("git_refresh", _params, socket) do
    socket =
      if is_nil(socket.assigns[:git_status]),
        do: assign(socket, :git_status, %{staged: [], unstaged: [], untracked: []}),
        else: socket

    case AppIde.Git.Client.status(socket.assigns.workspace) do
      {:ok, status} ->
        {:noreply, assign(socket, :git_status, status)}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Failed to refresh git status")}
    end
  end

  @impl true
  def handle_event("git_stage", %{"file" => file}, socket) do
    AppIde.Git.Client.stage(socket.assigns.workspace, file)
    handle_event("git_refresh", %{}, socket)
  end

  @impl true
  def handle_event("git_unstage", %{"file" => file}, socket) do
    AppIde.Git.Client.unstage(socket.assigns.workspace, file)
    handle_event("git_refresh", %{}, socket)
  end

  @impl true
  def handle_event("git_commit_change", %{"value" => message}, socket) do
    {:noreply, assign(socket, :git_commit_message, message)}
  end

  @impl true
  def handle_event("git_commit", _params, socket) do
    message = socket.assigns.git_commit_message

    if message != "" do
      case AppIde.Git.Client.commit(socket.assigns.workspace, message) do
        {:ok, _output} ->
          socket =
            socket
            |> put_flash(:info, "Changes committed")
            |> assign(:git_commit_message, "")

          handle_event("git_refresh", %{}, socket)

        {:error, output} ->
          {:noreply, put_flash(socket, :error, "Commit failed: #{output}")}
      end
    else
      {:noreply, socket}
    end
  end

  # ---------------------------------------------------------------------------
  # Info Handlers
  # ---------------------------------------------------------------------------

  @impl true
  def handle_info({:job_update, job_id, status}, socket) do
    case Registry.get_job(job_id) do
      {:ok, %{type: :read_file, status: :completed, result: %{content: content}}} ->
        {:noreply,
         socket
         |> assign(:file_content, content)
         |> assign(:file_loading, false)
         |> add_terminal_line("File loaded successfully.")
         |> refresh_jobs()}

      {:ok, %{status: :failed, error: error}} ->
        {:noreply,
         socket
         |> assign(:file_loading, false)
         |> add_terminal_line("Job #{short_id(job_id)} failed: #{inspect(error)}")
         |> refresh_jobs()}

      {:ok, _job} ->
        {:noreply,
         socket
         |> add_terminal_line("Job #{short_id(job_id)}: #{status}")
         |> refresh_jobs()}

      _ ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claude_stream, job_id, {:text, text}}, socket) do
    if socket.assigns.claude_job_id == job_id do
      {:noreply,
       socket
       |> update(:claude_output, &(&1 ++ [text]))}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claude_stream, job_id, {:status, :running}}, socket) do
    if socket.assigns.claude_job_id == job_id do
      {:noreply,
       socket
       |> assign(:claude_streaming, true)
       |> add_terminal_line("Claude is processing...")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claude_stream, job_id, {:result, result}}, socket) do
    if socket.assigns.claude_job_id == job_id do
      text = Map.get(result, :text, "")

      if text != "" do
        {:noreply, update(socket, :claude_output, &(&1 ++ [text]))}
      else
        {:noreply, socket}
      end
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claude_stream, job_id, {:tool_use, tool}}, socket) do
    if socket.assigns.claude_job_id == job_id do
      tool_name = Map.get(tool, :name, "unknown")

      {:noreply,
       socket
       |> update(:claude_output, &(&1 ++ ["[Tool: #{tool_name}]"]))
       |> add_terminal_line("Claude using tool: #{tool_name}")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claude_stream, job_id, {:tool_result, result}}, socket) do
    if socket.assigns.claude_job_id == job_id do
      content = Map.get(result, :content, "")

      truncated =
        if String.length(content) > 200, do: String.slice(content, 0, 200) <> "...", else: content

      {:noreply,
       socket
       |> update(:claude_output, &(&1 ++ ["[Result: #{truncated}]"]))}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:claude_stream, _job_id, _event}, socket) do
    # Catch-all for system events and other unhandled stream events
    {:noreply, socket}
  end

  @impl true
  def handle_info({:claude_complete, job_id, result}, socket) do
    if socket.assigns.claude_job_id == job_id do
      status_text =
        case result do
          {:ok, 0} -> "completed successfully"
          {:ok, code} -> "exited with code #{code}"
          {:error, reason} -> "failed: #{inspect(reason)}"
        end

      {:noreply,
       socket
       |> assign(:claude_streaming, false)
       |> add_terminal_line("Claude job #{status_text}")}
    else
      {:noreply, socket}
    end
  end

  @impl true
  def handle_info({:health_update, health}, socket) do
    {:noreply,
     socket
     |> assign(:tunnel_status, health.status)
     |> assign(:tunnel_latency_ms, health.latency_ms)}
  end

  @impl true
  def handle_info({:claude_artifacts, job_id, artifacts}, socket) do
    if socket.assigns.claude_job_id == job_id do
      {:noreply,
       socket
       |> assign(:claude_artifacts, artifacts)
       |> add_terminal_line("Found #{length(artifacts)} artifact(s)")}
    else
      {:noreply, socket}
    end
  end

  # ---------------------------------------------------------------------------
  # Render
  # ---------------------------------------------------------------------------

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex flex-col h-screen bg-ide-bg" id="ide-root" phx-hook="ViewportReporter">
      <%!-- ================================================================= --%>
      <%!-- WORKSPACE SELECTOR (no session) --%>
      <%!-- ================================================================= --%>
      <div :if={!@session_id} class="flex-1 flex items-center justify-center p-4">
        <div class="max-w-lg w-full animate-fade-in">
          <%!-- Logo / Branding --%>
          <div class="text-center mb-8">
            <div class="inline-flex items-center justify-center w-16 h-16 rounded-2xl bg-indigo-600/10 border border-indigo-500/20 mb-4">
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-8 w-8 text-indigo-400"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                stroke-width="1.5"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M17.25 6.75L22.5 12l-5.25 5.25m-10.5 0L1.5 12l5.25-5.25m7.5-3l-4.5 16.5"
                />
              </svg>
            </div>
            <h1 class="text-2xl font-bold text-ide-text tracking-tight">AppIde</h1>
            <p class="text-sm text-ide-text-muted mt-1">Browser-based Claude Code IDE</p>
          </div>

          <%!-- Workspace selector card --%>
          <div class="bg-ide-surface rounded-xl border border-ide-border shadow-2xl shadow-black/20 overflow-hidden">
            <div class="px-6 py-4 border-b border-ide-border">
              <h2 class="text-sm font-semibold text-ide-text">Select Workspace</h2>
              <p class="text-xs text-ide-text-muted mt-1">
                Choose a workspace directory to start your session.
              </p>
            </div>

            <div :if={@workspaces == []} class="px-6 py-12 text-center">
              <.empty_state
                title="No workspaces configured"
                subtitle="Set :workspace_allowlist in your app_ide config to get started."
              />
            </div>

            <div class="p-3 space-y-1.5">
              <button
                :for={ws <- @workspaces}
                phx-click="select_workspace"
                phx-value-workspace={ws}
                class="w-full text-left px-4 py-3 sm:py-3 rounded-lg bg-ide-bg border border-transparent hover:border-indigo-500/30 hover:bg-indigo-500/5 active:bg-indigo-500/10 transition-all duration-150 group focus-visible:ring-2 focus-visible:ring-indigo-500 min-h-[44px]"
                aria-label={"Open workspace: #{ws}"}
              >
                <div class="flex items-center gap-3">
                  <div class="shrink-0 w-9 h-9 rounded-lg bg-amber-500/10 border border-amber-500/20 flex items-center justify-center">
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-4 w-4 text-amber-400"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path d="M2 6a2 2 0 012-2h5l2 2h5a2 2 0 012 2v6a2 2 0 01-2 2H4a2 2 0 01-2-2V6z" />
                    </svg>
                  </div>
                  <div class="min-w-0 flex-1">
                    <div class="text-sm text-ide-text-secondary font-mono truncate group-hover:text-ide-text transition-colors">
                      {ws}
                    </div>
                    <div class="text-[10px] text-ide-text-dim mt-0.5">Click to open workspace</div>
                  </div>
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    class="h-4 w-4 text-ide-text-dim opacity-0 group-hover:opacity-100 transition-opacity"
                    viewBox="0 0 20 20"
                    fill="currentColor"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                </div>
              </button>
            </div>

            <%!-- Footer with hints --%>
            <div class="px-6 py-3 border-t border-ide-border bg-ide-bg/50">
              <p class="text-[10px] text-ide-text-dim">
                All file operations run through supervised, audited jobs.
              </p>
            </div>
          </div>
        </div>
      </div>

      <%!-- ================================================================= --%>
      <%!-- IDE LAYOUT (active session) --%>
      <%!-- ================================================================= --%>
      <div :if={@session_id} class="flex-1 flex flex-col overflow-hidden">
        <%!-- ---- Responsive Title Bar ---- --%>
        <.responsive_header
          session_id={@session_id}
          workspace={@workspace}
          selected_file={@selected_file}
          claude_panel_open={@claude_panel_open}
          claude_streaming={@claude_streaming}
        />

        <%!-- ---- Main Content ---- --%>
        <div class="flex-1 flex overflow-hidden min-h-0">
          <%!-- ==== Activity Bar (far left, hidden on mobile) ==== --%>
          <nav
            class="hidden lg:flex flex-col items-center w-10 bg-ide-bg border-r border-ide-border shrink-0 py-2 gap-1"
            aria-label="Activity bar"
            role="tablist"
          >
            <button
              phx-click="set_view_mode"
              phx-value-mode="explorer"
              class={"p-1.5 rounded-md transition-colors #{if @view_mode == :explorer, do: "text-ide-text bg-ide-surface", else: "text-ide-text-dim hover:text-ide-text-secondary"}"}
              aria-label="Explorer"
              data-tooltip="Explorer"
              role="tab"
              aria-selected={@view_mode == :explorer}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                viewBox="0 0 20 20"
                fill="currentColor"
              >
                <path
                  fill-rule="evenodd"
                  d="M2 6a2 2 0 012-2h4l2 2h4a2 2 0 012 2v1H8a3 3 0 00-3 3v1.5a1.5 1.5 0 01-3 0V6z"
                  clip-rule="evenodd"
                />
                <path d="M6 12a2 2 0 012-2h8a2 2 0 012 2v2a2 2 0 01-2 2H2h2a2 2 0 002-2v-2z" />
              </svg>
            </button>
            <button
              phx-click="set_view_mode"
              phx-value-mode="search"
              class={"p-1.5 rounded-md transition-colors #{if @view_mode == :search, do: "text-ide-text bg-ide-surface", else: "text-ide-text-dim hover:text-ide-text-secondary"}"}
              aria-label="Search"
              data-tooltip="Search"
              role="tab"
              aria-selected={@view_mode == :search}
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                viewBox="0 0 20 20"
                fill="currentColor"
              >
                <path
                  fill-rule="evenodd"
                  d="M8 4a4 4 0 100 8 4 4 0 000-8zM2 8a6 6 0 1110.89 3.476l4.817 4.817a1 1 0 01-1.414 1.414l-4.816-4.816A6 6 0 012 8z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
            <button
              class="w-8 h-8 rounded flex items-center justify-center text-ide-text-dim hover:text-ide-text hover:bg-ide-hover transition-colors"
              data-tooltip="Agents"
              aria-label="Agents"
              phx-click="navigate_to_aiad"
              role="tab"
            >
              <span class="font-bold text-xs">A</span>
            </button>
            <button
              class="w-8 h-8 rounded flex items-center justify-center text-ide-text-dim hover:text-ide-text hover:bg-ide-hover transition-colors"
              data-tooltip="Source Control"
              aria-label="Source Control"
              phx-click="set_view_mode"
              phx-value-mode="git"
              role="tab"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12.6,9.45c-1.39-1.29-3.41-1.29-4.8,0c-1.78,1.66-0.34,4.2,1.35,4.72C8.52,14.39,8.1,14.97,8,15.75c-0.29,0-5-0.75-5-3.5
                    c0-1.5,1-3.5,3.01-3.5L6,8.74c0.01-0.09,0.01-0.18,0.01-0.28C6.01,5.34,8.47,3,11.5,3c2.97,0,5.4,2.23,5.5,5.17
                    c1.68,0.18,3,1.6,3,3.33c0,1.85-1.51,3.36-3.37,3.36c-0.38,0-0.75-0.06-1.1-0.19c-0.21,0.58-0.65,1.06-1.19,1.38"
                />
                <circle cx="12" cy="18" r="2" />
              </svg>
            </button>
            <button
              class="w-8 h-8 rounded flex items-center justify-center text-ide-text-dim hover:text-ide-text hover:bg-ide-hover transition-colors"
              data-tooltip="Commands"
              aria-label="Commands"
              phx-click="toggle_terminal"
              role="tab"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M8 9l3 3-3 3m5 0h3M5 20h14a2 2 0 002-2V6a2 2 0 00-2-2H5a2 2 0 00-2 2v12a2 2 0 002 2z"
                />
              </svg>
            </button>
            <button
              class="w-8 h-8 rounded flex items-center justify-center text-ide-text-dim hover:text-ide-text hover:bg-ide-hover transition-colors"
              data-tooltip="Workflows"
              aria-label="Workflows"
              phx-click="toggle_claude_panel"
              role="tab"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 5H7a2 2 0 00-2 2v12a2 2 0 002 2h10a2 2 0 002-2V7a2 2 0 00-2-2h-2M9 5a2 2 0 002 2h2a2 2 0 002-2M9 5a2 2 0 012-2h2a2 2 0 012 2m-6 9l2 2 4-4"
                />
              </svg>
            </button>
            <button
              class="w-8 h-8 rounded flex items-center justify-center text-ide-text-dim hover:text-ide-text hover:bg-ide-hover transition-colors"
              data-tooltip="Prompts"
              aria-label="Prompts"
              phx-click="set_view_mode"
              phx-value-mode="prompts"
              role="tab"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M7 8h10M7 12h4m1 8l-4-4H5a2 2 0 01-2-2V6a2 2 0 012-2h14a2 2 0 012 2v8a2 2 0 01-2 2h-3l-4 4z"
                />
              </svg>
            </button>
            <button
              class="w-8 h-8 rounded flex items-center justify-center text-ide-text-dim hover:text-ide-text hover:bg-ide-hover transition-colors"
              data-tooltip="Fragments"
              aria-label="Fragments"
              phx-click="set_view_mode"
              phx-value-mode="fragments"
              role="tab"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                fill="none"
                viewBox="0 0 24 24"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M19 11a7 7 0 01-7 7m0 0a7 7 0 01-7-7m7 7v4m0 0H8m4 0h4m-4-8a3 3 0 01-3-3V5a3 3 0 116 0v6a3 3 0 01-3 3z"
                />
              </svg>
            </button>

            <%!-- Git View --%>
            <div :if={@view_mode == :git} class="flex flex-col h-full bg-ide-bg min-h-0">
              <div class="flex items-center justify-between px-3 py-2 border-b border-ide-border shrink-0">
                <span class="text-[10px] font-semibold text-ide-text-muted uppercase tracking-widest">
                  Source Control
                </span>
                <button
                  phx-click="git_refresh"
                  class="p-0.5 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                  title="Refresh Status"
                >
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    class="h-3.5 w-3.5"
                    viewBox="0 0 20 20"
                    fill="currentColor"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M4 2a1 1 0 011 1v2.101a7.002 7.002 0 0111.601 2.566 1 1 0 11-1.885.666A5.002 5.002 0 005.999 7H9a1 1 0 010 2H4a1 1 0 01-1-1V3a1 1 0 011-1zm.008 9.057a1 1 0 011.276.61A5.002 5.002 0 0014.001 13H11a1 1 0 110-2h5a1 1 0 011 1v5a1 1 0 11-2 0v-2.101a7.002 7.002 0 01-11.601-2.566 1 1 0 01.61-1.276z"
                      clip-rule="evenodd"
                    />
                  </svg>
                </button>
              </div>

              <div class="flex-1 overflow-y-auto p-2 min-h-0">
                <%!-- Staged Changes --%>
                <div class="mb-4">
                  <div class="flex items-center justify-between mb-1 px-1">
                    <span class="text-xs font-semibold text-ide-text-secondary uppercase">
                      Staged
                    </span>
                    <span class="text-[10px] text-ide-text-dim bg-ide-surface px-1.5 rounded-full">
                      {length(@git_status.staged)}
                    </span>
                  </div>
                  <div class="space-y-0.5">
                    <div
                      :for={file <- @git_status.staged}
                      class="group flex items-center justify-between px-2 py-1 rounded hover:bg-ide-surface/50 text-xs"
                    >
                      <span class="text-ide-text truncate" title={file}>{format_git_file(file)}</span>
                      <button
                        phx-click="git_unstage"
                        phx-value-file={file}
                        class="opacity-0 group-hover:opacity-100 p-0.5 text-ide-text-dim hover:text-ide-text transition-opacity"
                        title="Unstage Changes"
                      >
                        <svg
                          xmlns="http://www.w3.org/2000/svg"
                          class="h-3.5 w-3.5"
                          viewBox="0 0 20 20"
                          fill="currentColor"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                            clip-rule="evenodd"
                          />
                        </svg>
                      </button>
                    </div>
                    <div
                      :if={@git_status.staged == []}
                      class="text-xs text-ide-text-muted italic px-2"
                    >
                      No staged changes
                    </div>
                  </div>
                </div>

                <%!-- Unstaged Changes --%>
                <div class="mb-4">
                  <div class="flex items-center justify-between mb-1 px-1">
                    <span class="text-xs font-semibold text-ide-text-secondary uppercase">
                      Changes
                    </span>
                    <span class="text-[10px] text-ide-text-dim bg-ide-surface px-1.5 rounded-full">
                      {length(@git_status.unstaged) + length(@git_status.untracked)}
                    </span>
                  </div>
                  <div class="space-y-0.5">
                    <div
                      :for={file <- @git_status.unstaged ++ @git_status.untracked}
                      class="group flex items-center justify-between px-2 py-1 rounded hover:bg-ide-surface/50 text-xs"
                    >
                      <span class="text-ide-text-secondary truncate" title={file}>
                        {format_git_file(file)}
                      </span>
                      <button
                        phx-click="git_stage"
                        phx-value-file={file}
                        class="opacity-0 group-hover:opacity-100 p-0.5 text-ide-text-dim hover:text-ide-text transition-opacity"
                        title="Stage Changes"
                      >
                        <svg
                          xmlns="http://www.w3.org/2000/svg"
                          class="h-3.5 w-3.5"
                          viewBox="0 0 20 20"
                          fill="currentColor"
                        >
                          <path
                            fill-rule="evenodd"
                            d="M10 3a1 1 0 011 1v5h5a1 1 0 110 2h-5v5a1 1 0 11-2 0v-5H4a1 1 0 110-2h5V4a1 1 0 011-1z"
                            clip-rule="evenodd"
                          />
                        </svg>
                      </button>
                    </div>
                    <div
                      :if={@git_status.unstaged == [] && @git_status.untracked == []}
                      class="text-xs text-ide-text-muted italic px-2"
                    >
                      No changes
                    </div>
                  </div>
                </div>
              </div>

              <%!-- Commit Box --%>
              <div class="p-3 border-t border-ide-border shrink-0">
                <textarea
                  class="w-full bg-ide-surface border border-ide-border rounded p-2 text-xs text-ide-text placeholder-ide-text-dim focus:border-indigo-500/50 focus:outline-none mb-2 resize-none"
                  rows="3"
                  placeholder="Commit message..."
                  phx-keyup="git_commit_change"
                >{@git_commit_message}</textarea>
                <button
                  phx-click="git_commit"
                  disabled={@git_status.staged == [] || @git_commit_message == ""}
                  class="w-full bg-indigo-600 hover:bg-indigo-500 disabled:bg-ide-surface disabled:text-ide-text-muted text-white text-xs font-semibold py-1.5 rounded transition-colors flex items-center justify-center gap-2"
                >
                  <svg
                    xmlns="http://www.w3.org/2000/svg"
                    class="h-3.5 w-3.5"
                    viewBox="0 0 20 20"
                    fill="currentColor"
                  >
                    <path
                      fill-rule="evenodd"
                      d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                      clip-rule="evenodd"
                    />
                  </svg>
                  Commit
                </button>
              </div>
            </div>

            <%!-- Spacer --%>
            <div class="flex-1"></div>

            <%!-- Settings --%>
            <button
              class="p-1.5 rounded-md transition-colors text-ide-text-dim hover:text-ide-text-secondary"
              aria-label="Settings"
              data-tooltip="Settings"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-5 w-5"
                viewBox="0 0 20 20"
                fill="currentColor"
              >
                <path
                  fill-rule="evenodd"
                  d="M11.49 3.17c-.38-1.56-2.6-1.56-2.98 0a1.532 1.532 0 01-2.286.948c-1.372-.836-2.942.734-2.106 2.106.54.886.061 2.042-.947 2.287-1.561.379-1.561 2.6 0 2.978a1.532 1.532 0 01.947 2.287c-.836 1.372.734 2.942 2.106 2.106a1.532 1.532 0 012.287.947c.379 1.561 2.6 1.561 2.978 0a1.533 1.533 0 012.287-.947c1.372.836 2.942-.734 2.106-2.106a1.533 1.533 0 01.947-2.287c1.561-.379 1.561-2.6 0-2.978a1.532 1.532 0 01-.947-2.287c.836-1.372-.734-2.942-2.106-2.106a1.532 1.532 0 01-2.287-.947zM10 13a3 3 0 100-6 3 3 0 000 6z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
          </nav>

          <%!-- ==== Sidebar (hidden on mobile, uses drawer instead) ==== --%>
          <aside
            class={"hidden lg:flex flex-col border-r border-ide-border bg-ide-bg overflow-hidden shrink-0 transition-all duration-200 #{if @sidebar_collapsed, do: "w-0", else: "w-60 xl:w-72"}"}
            role="complementary"
            aria-label="Sidebar"
          >
            <%!-- Explorer View --%>
            <div :if={@view_mode == :explorer} class="flex flex-col h-full min-h-0">
              <%!-- Sidebar header --%>
              <div class="flex items-center justify-between px-3 py-2 border-b border-ide-border shrink-0">
                <span class="text-[10px] font-semibold text-ide-text-muted uppercase tracking-widest">
                  Explorer
                </span>
                <div class="flex items-center gap-1">
                  <button
                    phx-click="toggle_file_view"
                    class="p-0.5 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                    aria-label={
                      if @file_view_mode == :tree,
                        do: "Switch to List View",
                        else: "Switch to Tree View"
                    }
                    data-tooltip="Toggle View"
                  >
                    <svg
                      :if={@file_view_mode == :tree}
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-3.5 w-3.5"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M3 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zm0 4a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                        clip-rule="evenodd"
                      />
                    </svg>
                    <svg
                      :if={@file_view_mode == :list}
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-3.5 w-3.5"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path d="M7 3a1 1 0 000 2h6a1 1 0 100-2H7zM4 7a1 1 0 011-1h10a1 1 0 110 2H5a1 1 0 01-1-1zM2 11a2 2 0 012-2h12a2 2 0 012 2v4a2 2 0 01-2 2H4a2 2 0 01-2-2v-4z" />
                    </svg>
                  </button>
                  <button
                    :if={@current_path != ""}
                    phx-click="navigate_up"
                    class="p-0.5 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                    aria-label="Navigate to parent directory"
                    data-tooltip="Go up"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-3.5 w-3.5"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M9.707 14.707a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414l4-4a1 1 0 011.414 1.414L7.414 9H15a1 1 0 110 2H7.414l2.293 2.293a1 1 0 010 1.414z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </button>
                </div>
              </div>

              <%!-- Breadcrumbs --%>
              <div
                :if={@current_path != ""}
                class="px-3 py-1.5 bg-ide-surface/50 border-b border-ide-border flex items-center overflow-x-auto whitespace-nowrap scrollbar-hide"
              >
                <button
                  phx-click="navigate_directory"
                  phx-value-path=""
                  class="text-[10px] font-mono text-ide-text-dim hover:text-ide-text hover:underline transition-colors shrink-0"
                >
                  root
                </button>
                <span :for={segment <- breadcrumb_segments(@current_path)} class="flex items-center">
                  <span class="text-[10px] text-ide-text-dim/50 mx-1">/</span>
                  <button
                    phx-click="navigate_directory"
                    phx-value-path={segment.path}
                    class="text-[10px] font-mono text-ide-text-dim hover:text-ide-text hover:underline transition-colors shrink-0"
                  >
                    {segment.name}
                  </button>
                </span>
              </div>

              <%!-- File tree --%>
              <div class="flex-1 overflow-y-auto py-1" role="tree" aria-label="File tree">
                <div :for={entry <- @file_tree}>
                  <div
                    :if={entry.type == :directory}
                    phx-click="navigate_directory"
                    phx-value-path={
                      if @current_path == "",
                        do: entry.name,
                        else: Path.join(@current_path, entry.name)
                    }
                    class="flex items-center py-0.5 px-2 cursor-pointer text-[13px] leading-6 transition-colors group text-ide-text-secondary hover:bg-ide-hover hover:text-ide-text border-r-2 border-transparent"
                    role="treeitem"
                    tabindex="0"
                  >
                    <span class="mr-1 text-ide-text-dim w-3 text-center">
                      <svg
                        xmlns="http://www.w3.org/2000/svg"
                        class="h-3 w-3"
                        viewBox="0 0 20 20"
                        fill="currentColor"
                      >
                        <path
                          fill-rule="evenodd"
                          d="M7.293 14.707a1 1 0 010-1.414L10.586 10 7.293 6.707a1 1 0 011.414-1.414l4 4a1 1 0 010 1.414l-4 4a1 1 0 01-1.414 0z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </span>
                    <span class="mr-1.5 shrink-0">
                      <.file_icon name={entry.name} type={:directory} />
                    </span>
                    <span class="truncate">{entry.name}</span>
                  </div>
                  <div
                    :if={entry.type == :file}
                    phx-click="select_file"
                    phx-value-path={
                      if @current_path == "",
                        do: entry.name,
                        else: Path.join(@current_path, entry.name)
                    }
                    class={[
                      "flex items-center py-0.5 px-2 cursor-pointer text-[13px] leading-6 transition-colors group",
                      if(
                        @selected_file ==
                          if(@current_path == "",
                            do: entry.name,
                            else: Path.join(@current_path, entry.name)
                          ),
                        do: "bg-indigo-500/15 text-indigo-200 border-r-2 border-indigo-400",
                        else:
                          "text-ide-text-secondary hover:bg-ide-hover hover:text-ide-text border-r-2 border-transparent"
                      )
                    ]}
                    role="treeitem"
                    aria-selected={@selected_file == entry.name}
                    tabindex="0"
                  >
                    <span class="mr-1 w-3"></span>
                    <span class="mr-1.5 shrink-0">
                      <.file_icon name={entry.name} type={:file} />
                    </span>
                    <span class="truncate">{entry.name}</span>
                  </div>
                </div>
                <div :if={@file_tree == []} class="px-3 py-6 text-center">
                  <p class="text-xs text-ide-text-dim italic">Empty directory</p>
                </div>
              </div>
            </div>

            <%!-- Search View --%>
            <div :if={@view_mode == :search} class="flex flex-col h-full p-4">
              <h2 class="text-xs font-semibold text-ide-text-muted uppercase tracking-wider mb-4">
                Search
              </h2>
              <div class="text-sm text-ide-text-dim text-center mt-10">
                Global search coming soon. <br /> Use
                <code class="bg-ide-surface px-1 rounded">Ctrl+P</code>
                to find files.
              </div>
            </div>

            <%!-- Prompts View --%>
            <div :if={@view_mode == :prompts} class="flex flex-col h-full p-4">
              <h2 class="text-xs font-semibold text-ide-text-muted uppercase tracking-wider mb-4">
                Prompts Library
              </h2>
              <div class="text-sm text-ide-text-dim text-center mt-10">
                Prompt management coming soon.
              </div>
            </div>

            <%!-- Fragments View --%>
            <div :if={@view_mode == :fragments} class="flex flex-col h-full p-4">
              <h2 class="text-xs font-semibold text-ide-text-muted uppercase tracking-wider mb-4">
                Code Fragments
              </h2>
              <div class="text-sm text-ide-text-dim text-center mt-10">
                Code snippets coming soon.
              </div>
            </div>
          </aside>

          <%!-- ==== Editor + Terminal + Claude ==== --%>
          <div class="flex-1 flex flex-col min-w-0 min-h-0">
            <%!-- Editor tabs bar --%>
            <div
              class="flex items-center justify-between bg-ide-bg border-b border-ide-border shrink-0 h-9"
              role="tablist"
              aria-label="Open files"
            >
              <div class="flex items-center overflow-x-auto min-w-0">
                <.editor_tab
                  :if={@selected_file}
                  filename={Path.basename(@selected_file)}
                  active={true}
                />
                <div :if={!@selected_file} class="px-3 py-2 text-xs text-ide-text-dim">
                  No file open
                </div>
              </div>
              <%!-- Claude actions for current file --%>
              <div :if={@selected_file} class="flex items-center gap-1 px-2 shrink-0">
                <.ide_button
                  variant={:claude}
                  size={:xs}
                  phx-click="claude_analyze"
                  data-tooltip="Analyze file"
                >
                  Analyze
                </.ide_button>
                <.ide_button
                  variant={:claude}
                  size={:xs}
                  phx-click="claude_suggest_diff"
                  data-tooltip="Get suggestions"
                >
                  Suggest
                </.ide_button>
                <.ide_button
                  variant={:claude}
                  size={:xs}
                  phx-click="claude_explain_changes"
                  data-tooltip="Explain changes"
                >
                  Explain
                </.ide_button>
              </div>
            </div>

            <%!-- Editor + Claude panel split --%>
            <div class="flex-1 flex overflow-hidden min-h-0">
              <%!-- Code editor area --%>
              <div class="flex-1 overflow-auto bg-ide-bg min-h-0 min-w-0">
                <%!-- Loading state --%>
                <div :if={@file_loading} class="p-6 space-y-3 animate-fade-in">
                  <div class="skeleton h-4 w-3/4"></div>
                  <div class="skeleton h-4 w-1/2"></div>
                  <div class="skeleton h-4 w-5/6"></div>
                  <div class="skeleton h-4 w-2/3"></div>
                  <div class="skeleton h-4 w-4/5"></div>
                </div>

                <%!-- Code viewer --%>
                <div :if={@file_content && !@file_loading} class="flex-1 min-h-0 bg-[#1e1e1e]">
                  <div
                    id={"editor-#{@selected_file}"}
                    phx-update="ignore"
                    phx-hook="MonacoEditor"
                    data-path={@selected_file}
                    data-content={@file_content}
                    class="h-full w-full"
                  >
                  </div>
                </div>

                <%!-- Empty state --%>
                <div
                  :if={!@file_content && !@file_loading}
                  class="flex items-center justify-center h-full"
                >
                  <.empty_state
                    title="No file selected"
                    subtitle="Open a file from the explorer sidebar, or use Ctrl+P to search."
                  />
                </div>
              </div>

              <%!-- ==== Claude Panel (full overlay on mobile, side panel on desktop) ==== --%>
              <div
                :if={@claude_panel_open}
                class="fixed inset-0 z-30 lg:relative lg:inset-auto lg:z-auto w-full lg:w-80 xl:w-96 border-l border-ide-border bg-ide-bg flex flex-col shrink-0 animate-slide-in-right"
                role="complementary"
                aria-label="Claude Code assistant"
              >
                <%!-- Claude panel header --%>
                <div class="flex items-center justify-between px-3 py-2 border-b border-ide-border shrink-0">
                  <div class="flex items-center gap-2">
                    <div class="w-5 h-5 rounded bg-violet-600/20 border border-violet-500/30 flex items-center justify-center">
                      <span class="text-[10px] font-bold text-violet-400">C</span>
                    </div>
                    <span class="text-xs font-semibold text-ide-text-secondary">Claude Code</span>
                    <span :if={@claude_streaming} class="text-[10px] text-violet-400 animate-pulse">
                      streaming
                    </span>
                  </div>
                  <div class="flex items-center gap-1">
                    <button
                      :if={@claude_streaming}
                      phx-click="claude_cancel"
                      class="text-[10px] px-2 py-0.5 rounded-md bg-red-500/10 text-red-400 hover:bg-red-500/20 border border-red-500/20 transition-colors"
                      aria-label="Cancel Claude job"
                    >
                      Cancel
                    </button>
                    <button
                      phx-click="toggle_claude_panel"
                      class="p-1 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                      aria-label="Close Claude panel"
                    >
                      <svg
                        xmlns="http://www.w3.org/2000/svg"
                        class="h-3.5 w-3.5"
                        viewBox="0 0 20 20"
                        fill="currentColor"
                      >
                        <path
                          fill-rule="evenodd"
                          d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                          clip-rule="evenodd"
                        />
                      </svg>
                    </button>
                  </div>
                </div>

                <%!-- Claude output stream --%>
                <div
                  class="flex-1 overflow-y-auto p-3 font-mono text-[13px] min-h-0"
                  id="claude-output"
                  phx-hook="ScrollBottom"
                >
                  <div :if={@claude_output == [] and !@claude_streaming} class="py-8 text-center">
                    <.empty_state
                      title="Ask Claude anything"
                      subtitle="Select a file and click Analyze, Suggest, or Explain. Or type a question below."
                    />
                  </div>

                  <%!-- Streaming indicator --%>
                  <div
                    :if={@claude_streaming && @claude_output == []}
                    class="flex items-center gap-2 py-4 text-violet-400"
                  >
                    <.loading_spinner size={:sm} />
                    <span class="text-xs">Claude is thinking...</span>
                  </div>

                  <div
                    :for={chunk <- @claude_output}
                    class="text-ide-text-secondary whitespace-pre-wrap leading-6 mb-1 animate-fade-in"
                  >
                    {chunk}
                  </div>

                  <%!-- Streaming cursor --%>
                  <span
                    :if={@claude_streaming && @claude_output != []}
                    class="inline-block w-2 h-4 bg-violet-400 animate-pulse"
                  >
                  </span>
                </div>

                <%!-- Artifacts section --%>
                <div
                  :if={@claude_artifacts != []}
                  class="border-t border-ide-border max-h-48 overflow-y-auto"
                >
                  <div class="px-3 py-1.5 bg-ide-surface/50 flex items-center justify-between">
                    <span class="text-[10px] font-semibold text-violet-400 uppercase tracking-wider">
                      Artifacts ({length(@claude_artifacts)})
                    </span>
                  </div>
                  <div
                    :for={artifact <- @claude_artifacts}
                    class="px-3 py-2 border-b border-ide-border last:border-b-0 hover:bg-ide-surface/30 transition-colors"
                  >
                    <div class="flex items-center gap-2 mb-1">
                      <span class={"text-[10px] px-1.5 py-0.5 rounded-full font-medium #{artifact_badge_class(artifact.type)}"}>
                        {artifact_label(artifact.type)}
                      </span>
                      <span
                        :if={artifact.metadata[:language]}
                        class="text-[10px] text-ide-text-dim font-mono"
                      >
                        {artifact.metadata.language}
                      </span>
                    </div>
                    <pre class="text-xs text-ide-text-muted font-mono whitespace-pre-wrap leading-5 max-h-20 overflow-hidden">{String.slice(artifact.content, 0, 400)}</pre>
                  </div>
                </div>

                <%!-- Claude prompt input --%>
                <div class="border-t border-ide-border p-2 shrink-0">
                  <form phx-submit="claude_submit_prompt" class="flex gap-1.5">
                    <input
                      type="text"
                      name="prompt"
                      value={@claude_prompt}
                      phx-keyup="update_claude_prompt"
                      phx-key="Enter"
                      placeholder="Ask about this file..."
                      class="flex-1 bg-ide-surface border border-ide-border rounded-md px-3 py-2 sm:py-1.5 text-sm sm:text-xs text-ide-text placeholder-ide-text-dim focus:border-violet-500/50 focus:ring-1 focus:ring-violet-500/30 focus:outline-none transition-colors min-h-[44px] sm:min-h-0"
                      disabled={@claude_streaming}
                      autocomplete="off"
                      aria-label="Claude prompt input"
                    />
                    <.ide_button
                      type="submit"
                      variant={:primary}
                      size={:sm}
                      disabled={@claude_streaming or @claude_prompt == ""}
                    >
                      Send
                    </.ide_button>
                  </form>
                </div>
              </div>
            </div>

            <%!-- ==== Terminal Panel ==== --%>
            <div
              :if={@terminal_visible}
              class={"border-t border-ide-border bg-ide-bg shrink-0 transition-all duration-200 flex flex-col #{if @terminal_expanded, do: "h-64", else: "h-28 sm:h-32"}"}
              role="region"
              aria-label="Terminal"
            >
              <%!-- Terminal header --%>
              <div class="flex items-center justify-between px-3 py-1 border-b border-ide-border shrink-0 resize-handle">
                <div class="flex items-center gap-3">
                  <span class="text-[10px] font-semibold text-ide-text-muted uppercase tracking-wider">
                    Terminal
                  </span>
                  <span :if={length(@terminal_lines) > 0} class="text-[10px] text-ide-text-dim">
                    {length(@terminal_lines)} lines
                  </span>
                </div>
                <div class="flex items-center gap-1">
                  <button
                    phx-click="clear_terminal"
                    class="p-0.5 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                    aria-label="Clear terminal"
                    data-tooltip="Clear"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-3.5 w-3.5"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </button>
                  <button
                    phx-click="toggle_terminal"
                    class="p-0.5 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                    aria-label={
                      if @terminal_expanded, do: "Collapse terminal", else: "Expand terminal"
                    }
                    data-tooltip={if @terminal_expanded, do: "Collapse", else: "Expand"}
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-3.5 w-3.5"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path
                        :if={!@terminal_expanded}
                        fill-rule="evenodd"
                        d="M5.293 7.293a1 1 0 011.414 0L10 10.586l3.293-3.293a1 1 0 111.414 1.414l-4 4a1 1 0 01-1.414 0l-4-4a1 1 0 010-1.414z"
                        clip-rule="evenodd"
                      />
                      <path
                        :if={@terminal_expanded}
                        fill-rule="evenodd"
                        d="M14.707 12.707a1 1 0 01-1.414 0L10 9.414l-3.293 3.293a1 1 0 01-1.414-1.414l4-4a1 1 0 011.414 0l4 4a1 1 0 010 1.414z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </button>
                  <button
                    phx-click="toggle_terminal_visible"
                    class="p-0.5 rounded text-ide-text-dim hover:text-ide-text-secondary transition-colors"
                    aria-label="Hide terminal"
                    data-tooltip="Hide"
                  >
                    <svg
                      xmlns="http://www.w3.org/2000/svg"
                      class="h-3.5 w-3.5"
                      viewBox="0 0 20 20"
                      fill="currentColor"
                    >
                      <path
                        fill-rule="evenodd"
                        d="M3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1z"
                        clip-rule="evenodd"
                      />
                    </svg>
                  </button>
                </div>
              </div>

              <%!-- Terminal content --%>
              <div
                class="flex-1 overflow-y-auto bg-[#0d1117] p-2 font-mono text-xs leading-relaxed"
                id="terminal-scroll"
                phx-hook="ScrollBottom"
              >
                <div
                  :for={line <- @terminal_lines}
                  class="whitespace-pre-wrap break-all text-gray-300 font-medium font-mono"
                >
                  <span class="text-green-400 mr-2">➜</span>{line}
                </div>
                <div :if={@terminal_lines == []} class="text-gray-500 italic px-2">
                  <span class="text-green-400 mr-2">➜</span>Terminal ready. wating for input...
                </div>
              </div>
            </div>
          </div>
        </div>

        <%!-- ---- Status Bar (hidden on mobile, shown on tablet+) ---- --%>
        <footer
          class="hidden sm:flex items-center justify-between px-2 h-6 bg-indigo-600/5 border-t border-ide-border shrink-0 select-none"
          role="contentinfo"
        >
          <div class="flex items-center gap-3">
            <.connection_indicator connected={@connected} />
            <.tunnel_status status={@tunnel_status} latency_ms={@tunnel_latency_ms} />
            <span
              :if={@workspace}
              class="text-[10px] text-ide-text-dim font-mono hidden sm:inline truncate max-w-[200px]"
            >
              {Path.basename(@workspace)}
            </span>
          </div>
          <div class="flex items-center gap-3">
            <%!-- Active jobs --%>
            <span :if={length(@jobs) > 0} class="text-[10px] text-ide-text-dim">
              {length(@jobs)} job(s)
            </span>
            <%!-- Terminal toggle in status bar --%>
            <button
              :if={!@terminal_visible}
              phx-click="toggle_terminal_visible"
              class="text-[10px] text-ide-text-dim hover:text-ide-text-secondary transition-colors"
              aria-label="Show terminal"
            >
              Terminal
            </button>
            <%!-- Line/col info --%>
            <span :if={@file_content} class="text-[10px] text-ide-text-dim font-mono hidden sm:inline">
              {count_lines(@file_content)} lines
            </span>
            <%!-- Keyboard hint (desktop only) --%>
            <.adaptive_shortcuts keys={["Ctrl", "Shift", "P"]} label="Commands" />
          </div>
        </footer>
      </div>

      <%!-- ================================================================= --%>
      <%!-- MOBILE BOTTOM NAVIGATION (visible below lg breakpoint) --%>
      <%!-- ================================================================= --%>
      <.mobile_nav
        :if={@session_id}
        active_tab={@mobile_tab}
        claude_streaming={@claude_streaming}
        active_jobs_count={length(@jobs)}
      />

      <%!-- ================================================================= --%>
      <%!-- CONTEXT MENU --%>
      <%!-- ================================================================= --%>
      <div
        :if={@context_menu}
        class="fixed z-[100] bg-[#252526] border border-[#454545] shadow-xl rounded-md py-1 min-w-[160px] animate-fade-in"
        style={"left: #{@context_menu.x}px; top: #{@context_menu.y}px;"}
        phx-click-away="close_context_menu"
      >
        <div class="px-3 py-1.5 text-xs text-ide-text-dim border-b border-[#454545] mb-1 truncate font-mono">
          {@context_menu.id}
        </div>
        <button class="w-full text-left px-3 py-1.5 text-xs text-ide-text hover:bg-[#094771] flex items-center gap-2">
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="h-3.5 w-3.5"
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path d="M13.586 3.586a2 2 0 112.828 2.828l-.793.793-2.828-2.828.793-.793zM11.379 5.793L3 14.172V17h2.828l8.38-8.379-2.83-2.828z" />
          </svg>
          Rename
        </button>
        <button class="w-full text-left px-3 py-1.5 text-xs text-ide-text hover:bg-[#094771] flex items-center gap-2">
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="h-3.5 w-3.5"
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path
              fill-rule="evenodd"
              d="M9 2a1 1 0 00-.894.553L7.382 4H4a1 1 0 000 2v10a2 2 0 002 2h8a2 2 0 002-2V6a1 1 0 100-2h-3.382l-.724-1.447A1 1 0 0011 2H9zM7 8a1 1 0 012 0v6a1 1 0 11-2 0V8zm5-1a1 1 0 00-1 1v6a1 1 0 102 0V8a1 1 0 00-1-1z"
              clip-rule="evenodd"
            />
          </svg>
          Delete
        </button>
        <div class="h-px bg-[#454545] my-1"></div>
        <button class="w-full text-left px-3 py-1.5 text-xs text-ide-text hover:bg-[#094771] flex items-center gap-2">
          <svg
            xmlns="http://www.w3.org/2000/svg"
            class="h-3.5 w-3.5"
            viewBox="0 0 20 20"
            fill="currentColor"
          >
            <path d="M10 12a2 2 0 100-4 2 2 0 000 4z" />
            <path
              fill-rule="evenodd"
              d="M.458 10C1.732 5.943 5.522 3 10 3s8.268 2.943 9.542 7c-1.274 4.057-5.064 7-9.542 7S1.732 14.057.458 10zM14 10a4 4 0 11-8 0 4 4 0 018 0z"
              clip-rule="evenodd"
            />
          </svg>
          Properties
        </button>
      </div>

      <%!-- ================================================================= --%>
      <%!-- KEYBOARD SHORTCUTS OVERLAY --%>
      <%!-- ================================================================= --%>
      <div
        :if={@show_shortcuts}
        class="fixed inset-0 z-50 flex items-center justify-center bg-black/60 backdrop-blur-sm"
        phx-click="toggle_shortcuts"
        role="dialog"
        aria-modal="true"
        aria-label="Keyboard shortcuts"
      >
        <div
          class="bg-ide-surface border border-ide-border rounded-xl shadow-2xl max-w-md w-full mx-4 animate-fade-in"
          phx-click-away="toggle_shortcuts"
        >
          <div class="flex items-center justify-between px-5 py-3 border-b border-ide-border">
            <h2 class="text-sm font-semibold text-ide-text">Keyboard Shortcuts</h2>
            <button
              phx-click="toggle_shortcuts"
              class="text-ide-text-dim hover:text-ide-text-secondary transition-colors"
              aria-label="Close"
            >
              <svg
                xmlns="http://www.w3.org/2000/svg"
                class="h-4 w-4"
                viewBox="0 0 20 20"
                fill="currentColor"
              >
                <path
                  fill-rule="evenodd"
                  d="M4.293 4.293a1 1 0 011.414 0L10 8.586l4.293-4.293a1 1 0 111.414 1.414L11.414 10l4.293 4.293a1 1 0 01-1.414 1.414L10 11.414l-4.293 4.293a1 1 0 01-1.414-1.414L8.586 10 4.293 5.707a1 1 0 010-1.414z"
                  clip-rule="evenodd"
                />
              </svg>
            </button>
          </div>
          <div class="p-5 space-y-4">
            <div class="space-y-2">
              <h3 class="text-[10px] font-semibold text-ide-text-muted uppercase tracking-wider">
                Panels
              </h3>
              <div class="space-y-1.5">
                <.shortcut_row label="Toggle sidebar" keys={["Ctrl", "B"]} />
                <.shortcut_row label="Toggle terminal" keys={["Ctrl", "`"]} />
                <.shortcut_row label="Toggle Claude panel" keys={["Ctrl", "J"]} />
                <.shortcut_row label="Command palette" keys={["Ctrl", "Shift", "P"]} />
              </div>
            </div>
            <div class="space-y-2">
              <h3 class="text-[10px] font-semibold text-ide-text-muted uppercase tracking-wider">
                General
              </h3>
              <div class="space-y-1.5">
                <.shortcut_row label="Save (no-op)" keys={["Ctrl", "S"]} />
                <.shortcut_row label="Close shortcuts" keys={["Esc"]} />
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper component for shortcut rows in the overlay
  defp shortcut_row(assigns) do
    ~H"""
    <div class="flex items-center justify-between">
      <span class="text-xs text-ide-text-secondary">{@label}</span>
      <.keyboard_shortcut keys={@keys} />
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private Helpers
  # ---------------------------------------------------------------------------

  defp breadcrumb_segments(""), do: []

  defp breadcrumb_segments(path) do
    parts = Path.split(path)

    Enum.map(0..(length(parts) - 1), fn i ->
      subpath = Enum.take(parts, i + 1) |> Path.join()
      name = Enum.at(parts, i)
      %{name: name, path: subpath}
    end)
  end

  defp load_file_tree(socket, workspace, relative_path) do
    session_id = socket.assigns.session_id

    case Executor.execute_sync(session_id, :list_directory, %{
           path: relative_path,
           workspace: workspace
         }) do
      {:ok, %{entries: entries}} ->
        assign(socket, :file_tree, entries)

      {:error, reason} ->
        socket
        |> assign(:file_tree, [])
        |> add_terminal_line("Failed to load directory: #{inspect(reason)}")
    end
  end

  defp add_terminal_line(socket, line) do
    timestamp = DateTime.utc_now() |> Calendar.strftime("%H:%M:%S")
    new_line = "[#{timestamp}] #{line}"
    update(socket, :terminal_lines, &(&1 ++ [new_line]))
  end

  defp refresh_jobs(socket) do
    case socket.assigns.session_id do
      nil -> socket
      session_id -> assign(socket, :jobs, Registry.list_jobs(session_id))
    end
  end

  defp short_id(id) when is_binary(id) do
    String.slice(id, 0, 8)
  end

  defp count_lines(content) when is_binary(content) do
    content
    |> String.split("\n")
    |> length()
  end

  defp count_lines(_content), do: 0

  @spec detect_device(Phoenix.LiveView.Socket.t()) :: Device.device_info()
  defp detect_device(socket) do
    if connected?(socket) do
      connect_params = get_connect_params(socket) || %{}
      user_agent = get_connect_info(socket, :user_agent) || ""

      device_info = Device.detect(user_agent)

      case connect_params do
        %{"viewport_width" => width} when is_integer(width) and width > 0 ->
          Device.with_viewport(device_info, width)

        _ ->
          device_info
      end
    else
      # Server-side render: assume desktop
      Device.detect("")
    end
  end

  defp artifact_badge_class(:diff),
    do: "bg-amber-500/10 text-amber-300 border border-amber-500/20"

  defp artifact_badge_class(:code_suggestion),
    do: "bg-blue-500/10 text-blue-300 border border-blue-500/20"

  defp artifact_badge_class(:summary),
    do: "bg-emerald-500/10 text-emerald-300 border border-emerald-500/20"

  defp artifact_badge_class(:tool_use),
    do: "bg-slate-500/10 text-slate-400 border border-slate-500/20"

  defp artifact_badge_class(:tool_result),
    do: "bg-slate-500/10 text-slate-400 border border-slate-500/20"

  defp artifact_badge_class(_), do: "bg-slate-500/10 text-slate-400 border border-slate-500/20"

  defp artifact_label(:diff), do: "Diff"
  defp artifact_label(:code_suggestion), do: "Code"
  defp artifact_label(:summary), do: "Summary"
  defp artifact_label(:tool_use), do: "Tool"
  defp artifact_label(:tool_result), do: "Result"
  defp artifact_label(type), do: to_string(type)

  defp submit_claude_job(socket, type, extra_params \\ %{}) do
    session_id = socket.assigns.session_id
    workspace = socket.assigns.workspace
    file_path = socket.assigns.selected_file || ""

    params =
      Map.merge(
        %{
          type: type,
          workspace: workspace,
          file_path: file_path
        },
        extra_params
      )

    case Relay.submit_job(session_id, params) do
      {:ok, job_id} ->
        socket
        |> assign(:claude_job_id, job_id)
        |> assign(:claude_streaming, true)
        |> assign(:claude_output, [])
        |> assign(:claude_artifacts, [])
        |> assign(:claude_panel_open, true)
        |> add_terminal_line("Claude #{type} started (#{short_id(job_id)})")

      {:error, reason} ->
        socket
        |> put_flash(:error, "Claude relay error: #{inspect(reason)}")
        |> add_terminal_line("Claude error: #{inspect(reason)}")
    end
  end

  defp format_git_file(file) do
    Path.basename(file)
  end
end
