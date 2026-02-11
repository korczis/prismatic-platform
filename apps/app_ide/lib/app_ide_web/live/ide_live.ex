defmodule AppIdeWeb.IdeLive do
  @moduledoc """
  Main IDE LiveView interface.

  Provides a browser-based IDE experience with:
  - File explorer panel (left sidebar)
  - Code editor area (center)
  - Terminal/output panel (bottom)
  - Job status panel (right sidebar on larger screens)

  ## Architecture

  All operations are submitted as jobs through `AppIde.Jobs.Executor`.
  No direct file system access occurs from the LiveView process.
  Real-time updates are received via PubSub subscriptions.
  """

  use AppIdeWeb, :live_view

  alias AppIde.Claude.Relay
  alias AppIde.Jobs.{Executor, Registry}
  alias AppIde.Session

  require Logger

  @impl true
  @spec mount(map(), map(), Phoenix.LiveView.Socket.t()) :: {:ok, Phoenix.LiveView.Socket.t()}
  def mount(params, _session, socket) do
    workspaces = Application.get_env(:app_ide, :workspace_allowlist, [])

    socket =
      socket
      |> assign(:page_title, "AppIde - Browser IDE")
      |> assign(:workspaces, workspaces)
      |> assign(:session_id, nil)
      |> assign(:workspace, nil)
      |> assign(:file_tree, [])
      |> assign(:selected_file, nil)
      |> assign(:file_content, nil)
      |> assign(:terminal_lines, ["Welcome to AppIde. Select a workspace to begin."])
      |> assign(:jobs, [])
      |> assign(:sidebar_collapsed, false)
      |> assign(:terminal_expanded, false)
      |> assign(:view_mode, :explorer)
      |> assign(:claude_panel_open, false)
      |> assign(:claude_streaming, false)
      |> assign(:claude_output, [])
      |> assign(:claude_artifacts, [])
      |> assign(:claude_job_id, nil)
      |> assign(:claude_prompt, "")

    case params do
      %{"session_id" => session_id} ->
        case Session.Registry.get_session(session_id) do
          {:ok, session} ->
            if connected?(socket) do
              Phoenix.PubSub.subscribe(AppIde.PubSub, "ide:session:#{session_id}")
              Phoenix.PubSub.subscribe(AppIde.PubSub, "claude:session:#{session_id}")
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

  @impl true
  def handle_event("select_workspace", %{"workspace" => workspace}, socket) do
    case Session.Registry.create_session(workspace) do
      {:ok, session_id} ->
        if connected?(socket) do
          Phoenix.PubSub.subscribe(AppIde.PubSub, "ide:session:#{session_id}")
          Phoenix.PubSub.subscribe(AppIde.PubSub, "claude:session:#{session_id}")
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
  def handle_event("select_file", %{"path" => path}, socket) do
    session_id = socket.assigns.session_id
    workspace = socket.assigns.workspace

    Session.Registry.touch(session_id)

    case Executor.submit(session_id, :read_file, %{path: path, workspace: workspace}) do
      {:ok, job_id} ->
        {:noreply,
         socket
         |> assign(:selected_file, path)
         |> add_terminal_line("Reading: #{path} (job: #{job_id})")
         |> refresh_jobs()}

      {:error, reason} ->
        {:noreply,
         socket
         |> put_flash(:error, "Failed to read file: #{inspect(reason)}")
         |> add_terminal_line("ERROR: #{inspect(reason)}")}
    end
  end

  @impl true
  def handle_event("navigate_directory", %{"path" => path}, socket) do
    workspace = socket.assigns.workspace
    {:noreply, load_file_tree(socket, workspace, path)}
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
  def handle_event("toggle_claude_panel", _params, socket) do
    {:noreply, update(socket, :claude_panel_open, &(!&1))}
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
    {:noreply, socket}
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
     |> push_navigate(to: ~p"/ide")}
  end

  @impl true
  def handle_info({:job_update, job_id, status}, socket) do
    case Registry.get_job(job_id) do
      {:ok, %{type: :read_file, status: :completed, result: %{content: content}}} ->
        {:noreply,
         socket
         |> assign(:file_content, content)
         |> add_terminal_line("File loaded successfully.")
         |> refresh_jobs()}

      {:ok, %{status: :failed, error: error}} ->
        {:noreply,
         socket
         |> add_terminal_line("Job #{job_id} failed: #{inspect(error)}")
         |> refresh_jobs()}

      {:ok, _job} ->
        {:noreply,
         socket
         |> add_terminal_line("Job #{job_id}: #{status}")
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
  def handle_info({:claude_stream, _job_id, _event}, socket) do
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

  @impl true
  def render(assigns) do
    ~H"""
    <div class="flex flex-col h-screen bg-gray-900">
      <%!-- Top bar --%>
      <header class="flex items-center justify-between px-4 py-2 bg-gray-950 border-b border-gray-800 shrink-0">
        <div class="flex items-center gap-3">
          <button
            :if={@session_id}
            phx-click="toggle_sidebar"
            class="text-gray-400 hover:text-white p-1"
          >
            <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5" viewBox="0 0 20 20" fill="currentColor">
              <path fill-rule="evenodd" d="M3 5a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM3 10a1 1 0 011-1h12a1 1 0 110 2H4a1 1 0 01-1-1zM3 15a1 1 0 011-1h6a1 1 0 110 2H4a1 1 0 01-1-1z" clip-rule="evenodd" />
            </svg>
          </button>
          <h1 class="text-sm font-semibold text-gray-200">AppIde</h1>
          <span :if={@workspace} class="text-xs text-gray-500 hidden sm:inline">
            {@workspace}
          </span>
        </div>
        <div class="flex items-center gap-2">
          <button
            :if={@session_id}
            phx-click="toggle_claude_panel"
            class={"text-xs px-2 py-1 rounded transition-colors #{if @claude_panel_open, do: "bg-purple-700 text-white", else: "bg-gray-800 text-gray-400 hover:bg-gray-700"}"}
          >
            Claude
            <span :if={@claude_streaming} class="ml-1 inline-block w-1.5 h-1.5 bg-green-400 rounded-full animate-pulse"></span>
          </button>
          <span :if={@session_id} class="text-xs text-gray-600 hidden md:inline">
            Session: {String.slice(@session_id, 0, 12)}...
          </span>
          <button
            :if={@session_id}
            phx-click="end_session"
            class="text-xs px-2 py-1 rounded bg-red-900 text-red-300 hover:bg-red-800"
          >
            End Session
          </button>
        </div>
      </header>

      <%!-- Workspace selector (when no session) --%>
      <div :if={!@session_id} class="flex-1 flex items-center justify-center">
        <div class="max-w-md w-full mx-4">
          <div class="bg-gray-800 rounded-lg border border-gray-700 p-6">
            <h2 class="text-lg font-semibold text-white mb-4">Select Workspace</h2>
            <p class="text-sm text-gray-400 mb-6">
              Choose an allowed workspace directory to start your IDE session.
            </p>
            <div :if={@workspaces == []} class="text-center py-8">
              <p class="text-gray-500 text-sm">
                No workspaces configured. Set <code class="text-gray-400">:workspace_allowlist</code>
                in your app_ide config.
              </p>
            </div>
            <div class="space-y-2">
              <button
                :for={ws <- @workspaces}
                phx-click="select_workspace"
                phx-value-workspace={ws}
                class="w-full text-left px-4 py-3 rounded-lg bg-gray-900 border border-gray-700 hover:border-blue-500 hover:bg-gray-850 transition-colors group"
              >
                <div class="flex items-center gap-3">
                  <svg xmlns="http://www.w3.org/2000/svg" class="h-5 w-5 text-blue-400 group-hover:text-blue-300" viewBox="0 0 20 20" fill="currentColor">
                    <path d="M2 6a2 2 0 012-2h5l2 2h5a2 2 0 012 2v6a2 2 0 01-2 2H4a2 2 0 01-2-2V6z" />
                  </svg>
                  <span class="text-sm text-gray-300 font-mono">{ws}</span>
                </div>
              </button>
            </div>
          </div>
        </div>
      </div>

      <%!-- IDE Layout (when session active) --%>
      <div :if={@session_id} class="flex-1 flex overflow-hidden">
        <%!-- File explorer sidebar --%>
        <aside
          class={"border-r border-gray-800 bg-gray-900 overflow-y-auto shrink-0 transition-all duration-200 #{if @sidebar_collapsed, do: "w-0", else: "w-60 lg:w-72"}"}
        >
          <div class="p-2">
            <div class="text-xs font-semibold text-gray-500 uppercase tracking-wider px-2 py-1">
              Explorer
            </div>
            <div class="mt-1">
              <div :for={entry <- @file_tree}>
                <div
                  :if={entry.type == :directory}
                  phx-click="navigate_directory"
                  phx-value-path={entry.name}
                  class="flex items-center px-2 py-1 cursor-pointer text-sm hover:bg-gray-800 text-blue-400"
                >
                  <span class="mr-1 text-gray-500">&gt;</span>
                  {entry.name}
                </div>
                <div
                  :if={entry.type == :file}
                  phx-click="select_file"
                  phx-value-path={entry.name}
                  class={"flex items-center px-2 py-1 cursor-pointer text-sm hover:bg-gray-800 #{if @selected_file == entry.name, do: "bg-gray-800 text-white", else: "text-gray-400"}"}
                >
                  <span class="mr-1">&nbsp;&nbsp;</span>
                  {entry.name}
                </div>
              </div>
              <div :if={@file_tree == []} class="px-2 py-4 text-xs text-gray-600 italic">
                Empty directory
              </div>
            </div>
          </div>
        </aside>

        <%!-- Main editor area --%>
        <div class="flex-1 flex flex-col min-w-0">
          <%!-- Editor tabs with Claude actions --%>
          <div class="flex items-center justify-between bg-gray-950 border-b border-gray-800 px-2 shrink-0 h-8">
            <div class="flex items-center">
              <div :if={@selected_file} class="flex items-center gap-1 px-3 py-1 bg-gray-800 rounded-t text-xs text-gray-300 border-t border-x border-gray-700">
                {@selected_file}
              </div>
              <div :if={!@selected_file} class="px-3 py-1 text-xs text-gray-600 italic">
                No file open
              </div>
            </div>
            <div :if={@selected_file} class="flex items-center gap-1">
              <button
                phx-click="claude_analyze"
                class="text-xs px-2 py-0.5 rounded bg-purple-900 text-purple-300 hover:bg-purple-800 transition-colors"
                title="Analyze this file with Claude"
              >
                Analyze
              </button>
              <button
                phx-click="claude_suggest_diff"
                class="text-xs px-2 py-0.5 rounded bg-purple-900 text-purple-300 hover:bg-purple-800 transition-colors"
                title="Get diff suggestions from Claude"
              >
                Suggest
              </button>
              <button
                phx-click="claude_explain_changes"
                class="text-xs px-2 py-0.5 rounded bg-purple-900 text-purple-300 hover:bg-purple-800 transition-colors"
                title="Explain recent changes"
              >
                Explain
              </button>
            </div>
          </div>

          <%!-- Editor + Claude panel split --%>
          <div class="flex-1 flex overflow-hidden min-h-0">
            <%!-- Editor content --%>
            <div class={"flex-1 overflow-auto bg-gray-950 min-h-0 #{if @claude_panel_open, do: "", else: ""}"}>
              <div :if={@file_content} class="p-4">
                <pre class="text-xs text-gray-300 font-mono whitespace-pre leading-5"><code>{@file_content}</code></pre>
              </div>
              <div :if={!@file_content} class="flex items-center justify-center h-full">
                <p class="text-gray-600 text-sm">Select a file from the explorer to view its contents.</p>
              </div>
            </div>

            <%!-- Claude panel (right side) --%>
            <div
              :if={@claude_panel_open}
              class="w-80 lg:w-96 border-l border-gray-800 bg-gray-900 flex flex-col shrink-0"
            >
              <%!-- Claude panel header --%>
              <div class="flex items-center justify-between px-3 py-2 bg-gray-950 border-b border-gray-800">
                <div class="flex items-center gap-2">
                  <span class="text-xs font-semibold text-purple-400 uppercase tracking-wider">Claude Code</span>
                  <span :if={@claude_streaming} class="text-xs text-green-400 animate-pulse">streaming...</span>
                </div>
                <button
                  :if={@claude_streaming}
                  phx-click="claude_cancel"
                  class="text-xs px-2 py-0.5 rounded bg-red-900 text-red-300 hover:bg-red-800"
                >
                  Cancel
                </button>
              </div>

              <%!-- Claude output stream --%>
              <div class="flex-1 overflow-y-auto p-3 font-mono text-xs" id="claude-output" phx-hook="ScrollBottom">
                <div :if={@claude_output == [] and !@claude_streaming} class="text-gray-600 italic py-4 text-center">
                  Select a file and click Analyze, Suggest, or Explain to start.
                </div>
                <div :for={chunk <- @claude_output} class="text-gray-300 whitespace-pre-wrap leading-5 mb-1">
                  {chunk}
                </div>
              </div>

              <%!-- Artifacts section --%>
              <div :if={@claude_artifacts != []} class="border-t border-gray-800 max-h-48 overflow-y-auto">
                <div class="px-3 py-1 bg-gray-950">
                  <span class="text-xs font-semibold text-purple-400 uppercase tracking-wider">
                    Artifacts ({length(@claude_artifacts)})
                  </span>
                </div>
                <div :for={artifact <- @claude_artifacts} class="px-3 py-2 border-b border-gray-800 last:border-b-0">
                  <div class="flex items-center gap-2 mb-1">
                    <span class={"text-xs px-1.5 py-0.5 rounded font-medium #{artifact_badge_class(artifact.type)}"}>
                      {artifact_label(artifact.type)}
                    </span>
                    <span :if={artifact.metadata[:language]} class="text-xs text-gray-500">
                      {artifact.metadata.language}
                    </span>
                  </div>
                  <pre class="text-xs text-gray-400 font-mono whitespace-pre-wrap leading-5 max-h-24 overflow-hidden">{String.slice(artifact.content, 0, 500)}</pre>
                </div>
              </div>

              <%!-- Claude prompt input --%>
              <div class="border-t border-gray-800 p-2">
                <form phx-submit="claude_submit_prompt" class="flex gap-1">
                  <input
                    type="text"
                    name="prompt"
                    value={@claude_prompt}
                    phx-keyup="update_claude_prompt"
                    placeholder="Ask Claude about this file..."
                    class="flex-1 bg-gray-800 border border-gray-700 rounded px-2 py-1 text-xs text-gray-300 placeholder-gray-600 focus:border-purple-500 focus:ring-1 focus:ring-purple-500 focus:outline-none"
                    disabled={@claude_streaming}
                    autocomplete="off"
                  />
                  <button
                    type="submit"
                    class="px-3 py-1 rounded bg-purple-700 text-white text-xs hover:bg-purple-600 disabled:opacity-50 disabled:cursor-not-allowed"
                    disabled={@claude_streaming or @claude_prompt == ""}
                  >
                    Send
                  </button>
                </form>
              </div>
            </div>
          </div>

          <%!-- Terminal panel --%>
          <div class={"border-t border-gray-800 bg-gray-950 shrink-0 transition-all duration-200 #{if @terminal_expanded, do: "h-64", else: "h-32"}"}}>
            <div class="flex items-center justify-between px-3 py-1 bg-gray-900 border-b border-gray-800">
              <span class="text-xs font-medium text-gray-500">Terminal</span>
              <button
                phx-click="toggle_terminal"
                class="text-gray-500 hover:text-gray-300 text-xs"
              >
                {if @terminal_expanded, do: "Collapse", else: "Expand"}
              </button>
            </div>
            <div class="p-2 overflow-y-auto h-full font-mono text-xs text-gray-400">
              <div :for={line <- @terminal_lines} class="whitespace-pre-wrap leading-5">
                {line}
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Private helpers

  defp load_file_tree(socket, workspace, relative_path) do
    session_id = socket.assigns.session_id

    case Executor.execute_sync(session_id, :list_directory, %{path: relative_path, workspace: workspace}) do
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

  defp artifact_badge_class(:diff), do: "bg-yellow-900 text-yellow-300"
  defp artifact_badge_class(:code_suggestion), do: "bg-blue-900 text-blue-300"
  defp artifact_badge_class(:summary), do: "bg-green-900 text-green-300"
  defp artifact_badge_class(:tool_use), do: "bg-gray-700 text-gray-300"
  defp artifact_badge_class(:tool_result), do: "bg-gray-700 text-gray-300"
  defp artifact_badge_class(_), do: "bg-gray-700 text-gray-300"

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
        |> add_terminal_line("Claude #{type} started (#{job_id})")

      {:error, reason} ->
        socket
        |> put_flash(:error, "Claude relay error: #{inspect(reason)}")
        |> add_terminal_line("Claude error: #{inspect(reason)}")
    end
  end
end
