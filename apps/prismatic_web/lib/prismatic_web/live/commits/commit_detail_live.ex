defmodule PrismaticWeb.Commits.CommitDetailLive do
  @moduledoc """
  Commit detail view showing full metadata, markdown-rendered message,
  stats, and expandable per-file diffs.

  Route: /commits/:sha
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Live.Commits.GitLog

  @impl true
  def mount(%{"sha" => sha}, _session, socket) do
    case GitLog.get_commit(sha) do
      {:ok, commit} ->
        socket =
          socket
          |> assign(:page_title, truncate_subject(commit.subject, 60))
          |> assign(:commit, commit)
          |> assign(:expanded_files, MapSet.new())
          |> assign(:file_diffs, %{})
          |> assign(:full_diff, nil)
          |> assign(:show_full_diff, false)

        {:ok, socket}

      {:error, reason} ->
        socket =
          socket
          |> put_flash(:error, "Failed to load commit: #{reason}")
          |> assign(:page_title, "Commit Not Found")
          |> assign(:commit, nil)
          |> assign(:expanded_files, MapSet.new())
          |> assign(:file_diffs, %{})
          |> assign(:full_diff, nil)
          |> assign(:show_full_diff, false)

        {:ok, socket}
    end
  end

  @impl true
  def handle_event("toggle_file", %{"path" => path}, socket) do
    expanded = socket.assigns.expanded_files

    if MapSet.member?(expanded, path) do
      {:noreply, assign(socket, :expanded_files, MapSet.delete(expanded, path))}
    else
      socket = maybe_load_file_diff(socket, path)
      {:noreply, assign(socket, :expanded_files, MapSet.put(expanded, path))}
    end
  end

  @impl true
  def handle_event("toggle_full_diff", _params, socket) do
    if socket.assigns.show_full_diff do
      {:noreply, assign(socket, :show_full_diff, false)}
    else
      socket = maybe_load_full_diff(socket)
      {:noreply, assign(socket, :show_full_diff, true)}
    end
  end

  @impl true
  def handle_event("copy_sha", _params, socket) do
    {:noreply, push_event(socket, "copy_to_clipboard", %{text: socket.assigns.commit.sha})}
  end

  @impl true
  def handle_event("expand_all", _params, socket) do
    all_paths = Enum.map(socket.assigns.commit.files, & &1.path)

    socket =
      Enum.reduce(all_paths, socket, fn path, acc ->
        maybe_load_file_diff(acc, path)
      end)

    {:noreply, assign(socket, :expanded_files, MapSet.new(all_paths))}
  end

  @impl true
  def handle_event("collapse_all", _params, socket) do
    {:noreply, assign(socket, :expanded_files, MapSet.new())}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="p-6 bg-gray-50 dark:bg-gray-900 min-h-screen">
      <!-- Breadcrumb -->
      <nav class="flex mb-4" aria-label="Breadcrumb">
        <ol class="inline-flex items-center space-x-1 md:space-x-3">
          <li class="inline-flex items-center">
            <.link
              navigate={~p"/commits"}
              class="inline-flex items-center text-sm font-medium text-gray-700 hover:text-blue-600 dark:text-gray-300 dark:hover:text-blue-400"
            >
              <svg
                class="w-3 h-3 mr-2.5"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
                stroke-width="1.5"
                stroke="currentColor"
              >
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M17.25 6.75 22.5 12l-5.25 5.25m-10.5 0L1.5 12l5.25-5.25m7.5-3-4.5 16.5"
                />
              </svg>
              Commits
            </.link>
          </li>
          <li :if={@commit}>
            <div class="flex items-center">
              <svg
                class="w-3 h-3 text-gray-400 mx-1"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 6 10"
              >
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 9 4-4-4-4"
                />
              </svg>
              <span class="ml-1 text-sm font-medium text-gray-500 dark:text-gray-400 font-mono">
                {String.slice(@commit.short_sha, 0, 8)}
              </span>
            </div>
          </li>
        </ol>
      </nav>
      
    <!-- Not Found State -->
      <div :if={is_nil(@commit)} class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
        <svg
          class="mx-auto h-12 w-12 text-gray-400"
          fill="none"
          viewBox="0 0 24 24"
          stroke-width="1.5"
          stroke="currentColor"
        >
          <path
            stroke-linecap="round"
            stroke-linejoin="round"
            d="M12 9v3.75m9-.75a9 9 0 1 1-18 0 9 9 0 0 1 18 0Zm-9 3.75h.008v.008H12v-.008Z"
          />
        </svg>
        <h3 class="mt-2 text-sm font-semibold text-gray-900 dark:text-white">Commit not found</h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          The requested commit could not be loaded.
        </p>
        <div class="mt-6">
          <.link navigate={~p"/commits"} class="text-sm font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400">
            Back to commits
          </.link>
        </div>
      </div>
      
    <!-- Commit Detail -->
      <div :if={@commit} class="space-y-6">
        <!-- Header Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="p-6">
            <h1 class="text-xl font-bold text-gray-900 dark:text-white mb-4">
              {@commit.subject}
            </h1>

            <div class="grid grid-cols-1 md:grid-cols-2 gap-4 text-sm">
              <!-- SHA -->
              <div class="flex items-center gap-2">
                <span class="text-gray-500 dark:text-gray-400 w-20 shrink-0">SHA</span>
                <code class="font-mono text-xs text-gray-900 dark:text-gray-200 bg-gray-100 dark:bg-gray-700 px-2 py-1 rounded select-all break-all">
                  {@commit.sha}
                </code>
                <button
                  phx-click="copy_sha"
                  class="p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300 rounded hover:bg-gray-100 dark:hover:bg-gray-700 transition-colors"
                  title="Copy SHA to clipboard"
                  id="copy-sha-btn"
                  phx-hook="CopyToClipboardHook"
                >
                  <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="1.5">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      d="M15.666 3.888A2.25 2.25 0 0 0 13.5 2.25h-3c-1.03 0-1.9.693-2.166 1.638m7.332 0c.055.194.084.4.084.612v0a.75.75 0 0 1-.75.75H9.75a.75.75 0 0 1-.75-.75v0c0-.212.03-.418.084-.612m7.332 0c.646.049 1.288.11 1.927.184 1.1.128 1.907 1.077 1.907 2.185V19.5a2.25 2.25 0 0 1-2.25 2.25H6.75A2.25 2.25 0 0 1 4.5 19.5V6.257c0-1.108.806-2.057 1.907-2.185a48.208 48.208 0 0 1 1.927-.184"
                    />
                  </svg>
                </button>
              </div>
              
    <!-- Author -->
              <div class="flex items-center gap-2">
                <span class="text-gray-500 dark:text-gray-400 w-20 shrink-0">Author</span>
                <span class="text-gray-900 dark:text-white">{@commit.author}</span>
                <span class="text-gray-500 dark:text-gray-400 text-xs">&lt;{@commit.author_email}&gt;</span>
              </div>
              
    <!-- Date -->
              <div class="flex items-center gap-2">
                <span class="text-gray-500 dark:text-gray-400 w-20 shrink-0">Date</span>
                <span class="text-gray-900 dark:text-white">{format_date(@commit.date)}</span>
                <span class="text-gray-500 dark:text-gray-400 text-xs">({@commit.date_relative})</span>
              </div>
              
    <!-- Parents -->
              <div :if={@commit.parents != []} class="flex items-center gap-2">
                <span class="text-gray-500 dark:text-gray-400 w-20 shrink-0">Parents</span>
                <div class="flex items-center gap-1 flex-wrap">
                  <.link
                    :for={parent <- @commit.parents}
                    navigate={~p"/commits/#{parent}"}
                    class="font-mono text-xs text-blue-600 dark:text-blue-400 hover:underline bg-gray-100 dark:bg-gray-700 px-1.5 py-0.5 rounded"
                  >
                    {String.slice(parent, 0, 8)}
                  </.link>
                </div>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Commit Message (Markdown rendered) -->
        <div :if={@commit.body != ""} class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="px-6 py-4 border-b dark:border-gray-700">
            <h2 class="text-sm font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="1.5">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M19.5 14.25v-2.625a3.375 3.375 0 0 0-3.375-3.375h-1.5A1.125 1.125 0 0 1 13.5 7.125v-1.5a3.375 3.375 0 0 0-3.375-3.375H8.25m0 12.75h7.5m-7.5 3H12M10.5 2.25H5.625c-.621 0-1.125.504-1.125 1.125v17.25c0 .621.504 1.125 1.125 1.125h12.75c.621 0 1.125-.504 1.125-1.125V11.25a9 9 0 0 0-9-9Z"
                />
              </svg>
              Commit Message
            </h2>
          </div>
          <div class="p-6">
            <div
              id="commit-message-markdown"
              phx-hook="CommitMarkdownRenderer"
              data-content={@commit.body}
              class="prose prose-sm dark:prose-invert max-w-none"
            >
              <pre class="whitespace-pre-wrap text-sm text-gray-700 dark:text-gray-300">{@commit.body}</pre>
            </div>
          </div>
        </div>
        
    <!-- Stats Card -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
          <div class="px-6 py-4 border-b dark:border-gray-700 flex items-center justify-between">
            <h2 class="text-sm font-semibold text-gray-900 dark:text-white flex items-center gap-2">
              <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="1.5">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  d="M3 13.125C3 12.504 3.504 12 4.125 12h2.25c.621 0 1.125.504 1.125 1.125v6.75C7.5 20.496 6.996 21 6.375 21h-2.25A1.125 1.125 0 0 1 3 19.875v-6.75ZM9.75 8.625c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125v11.25c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 0 1-1.125-1.125V8.625ZM16.5 4.125c0-.621.504-1.125 1.125-1.125h2.25C20.496 3 21 3.504 21 4.125v15.75c0 .621-.504 1.125-1.125 1.125h-2.25a1.125 1.125 0 0 1-1.125-1.125V4.125Z"
                />
              </svg>
              Changes
            </h2>
            <div class="flex items-center gap-4 text-sm">
              <span class="text-gray-600 dark:text-gray-400">
                {@commit.stats.files_changed} files changed
              </span>
              <span class="text-green-600 dark:text-green-400 font-mono">
                +{@commit.stats.insertions}
              </span>
              <span class="text-red-600 dark:text-red-400 font-mono">
                -{@commit.stats.deletions}
              </span>
            </div>
          </div>
          
    <!-- File controls -->
          <div :if={@commit.files != []} class="px-6 py-2 border-b dark:border-gray-700 flex items-center gap-2">
            <button
              phx-click="expand_all"
              class="text-xs text-blue-600 dark:text-blue-400 hover:underline"
            >
              Expand all
            </button>
            <span class="text-gray-300 dark:text-gray-600">|</span>
            <button
              phx-click="collapse_all"
              class="text-xs text-blue-600 dark:text-blue-400 hover:underline"
            >
              Collapse all
            </button>
            <span class="text-gray-300 dark:text-gray-600">|</span>
            <button
              phx-click="toggle_full_diff"
              class="text-xs text-blue-600 dark:text-blue-400 hover:underline"
            >
              {if @show_full_diff, do: "Hide", else: "Show"} full diff
            </button>
          </div>
          
    <!-- Full diff -->
          <div :if={@show_full_diff && @full_diff} class="px-6 py-4 border-b dark:border-gray-700">
            <pre class="text-xs font-mono overflow-x-auto bg-gray-50 dark:bg-gray-900 rounded-lg p-4 max-h-[600px] overflow-y-auto"><%= render_diff_lines(@full_diff) %></pre>
          </div>
          
    <!-- File List -->
          <div class="divide-y dark:divide-gray-700">
            <div :for={file <- @commit.files} class="group">
              <!-- File header -->
              <button
                phx-click="toggle_file"
                phx-value-path={file.path}
                class="w-full px-6 py-3 flex items-center gap-3 text-left hover:bg-gray-50 dark:hover:bg-gray-700/50 transition-colors"
              >
                <!-- Expand/collapse arrow -->
                <svg
                  class={"w-3 h-3 text-gray-400 transition-transform #{if MapSet.member?(@expanded_files, file.path), do: "rotate-90", else: ""}"}
                  fill="currentColor"
                  viewBox="0 0 20 20"
                >
                  <path
                    fill-rule="evenodd"
                    d="M7.21 14.77a.75.75 0 01.02-1.06L11.168 10 7.23 6.29a.75.75 0 111.04-1.08l4.5 4.25a.75.75 0 010 1.08l-4.5 4.25a.75.75 0 01-1.06-.02z"
                    clip-rule="evenodd"
                  />
                </svg>
                
    <!-- Status badge -->
                <span class={[
                  "inline-flex items-center justify-center w-5 h-5 text-xs font-bold rounded",
                  status_badge_class(file.status)
                ]}>
                  {file.status}
                </span>
                
    <!-- File path -->
                <span class="font-mono text-sm text-gray-900 dark:text-gray-200 truncate flex-1">
                  {file.path}
                </span>
                
    <!-- Stats -->
                <div class="flex items-center gap-2 text-xs font-mono shrink-0">
                  <span :if={file.insertions > 0} class="text-green-600 dark:text-green-400">+{file.insertions}</span>
                  <span :if={file.deletions > 0} class="text-red-600 dark:text-red-400">-{file.deletions}</span>
                </div>
                
    <!-- Change bar -->
                <div class="w-20 h-2 bg-gray-200 dark:bg-gray-600 rounded-full overflow-hidden shrink-0">
                  <div class="h-full flex">
                    <div
                      class="bg-green-500"
                      style={"width: #{change_bar_pct(file.insertions, file.deletions, :ins)}%"}
                    />
                    <div
                      class="bg-red-500"
                      style={"width: #{change_bar_pct(file.insertions, file.deletions, :del)}%"}
                    />
                  </div>
                </div>
              </button>
              
    <!-- Expanded diff -->
              <div :if={MapSet.member?(@expanded_files, file.path)} class="px-6 pb-4">
                <div
                  :if={Map.has_key?(@file_diffs, file.path)}
                  class="rounded-lg overflow-hidden border dark:border-gray-700"
                >
                  <pre class="text-xs font-mono overflow-x-auto bg-gray-50 dark:bg-gray-900 p-4 max-h-[500px] overflow-y-auto"><%= render_diff_lines(@file_diffs[file.path]) %></pre>
                </div>
                <div
                  :if={!Map.has_key?(@file_diffs, file.path)}
                  class="text-sm text-gray-500 dark:text-gray-400 italic py-2"
                >
                  Loading diff...
                </div>
              </div>
            </div>
          </div>
          
    <!-- Empty file list -->
          <div :if={@commit.files == []} class="p-8 text-center text-sm text-gray-500 dark:text-gray-400">
            No file changes in this commit.
          </div>
        </div>
        
    <!-- Back link -->
        <div class="flex justify-start">
          <.link
            navigate={~p"/commits"}
            class="inline-flex items-center gap-1.5 text-sm font-medium text-blue-600 dark:text-blue-400 hover:underline"
          >
            <svg class="w-4 h-4" fill="none" stroke="currentColor" viewBox="0 0 24 24" stroke-width="1.5">
              <path stroke-linecap="round" stroke-linejoin="round" d="M10.5 19.5 3 12m0 0 7.5-7.5M3 12h18" />
            </svg>
            Back to commits
          </.link>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private helpers
  # ---------------------------------------------------------------------------

  defp maybe_load_file_diff(socket, path) do
    if Map.has_key?(socket.assigns.file_diffs, path) do
      socket
    else
      case GitLog.get_file_diff(socket.assigns.commit.sha, path) do
        {:ok, diff} ->
          assign(socket, :file_diffs, Map.put(socket.assigns.file_diffs, path, diff))

        {:error, _} ->
          assign(socket, :file_diffs, Map.put(socket.assigns.file_diffs, path, ""))
      end
    end
  end

  defp maybe_load_full_diff(socket) do
    if socket.assigns.full_diff do
      socket
    else
      case GitLog.get_diff(socket.assigns.commit.sha) do
        {:ok, diff} -> assign(socket, :full_diff, diff)
        {:error, _} -> assign(socket, :full_diff, "")
      end
    end
  end

  defp truncate_subject(subject, max_len) do
    if String.length(subject) > max_len do
      String.slice(subject, 0, max_len) <> "..."
    else
      subject
    end
  end

  defp format_date(date_str) do
    case DateTime.from_iso8601(date_str) do
      {:ok, dt, _offset} ->
        Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")

      _ ->
        date_str
    end
  end

  defp status_badge_class("A"), do: "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-300"

  defp status_badge_class("D"), do: "bg-red-100 text-red-800 dark:bg-red-900 dark:text-red-300"

  defp status_badge_class("M"), do: "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-300"

  defp status_badge_class(_), do: "bg-gray-100 text-gray-800 dark:bg-gray-700 dark:text-gray-300"

  defp change_bar_pct(insertions, deletions, _type) when insertions + deletions == 0, do: 0

  defp change_bar_pct(insertions, deletions, :ins) do
    total = insertions + deletions
    round(insertions / total * 100)
  end

  defp change_bar_pct(insertions, deletions, :del) do
    total = insertions + deletions
    round(deletions / total * 100)
  end

  defp render_diff_lines(diff) when diff in [nil, ""], do: "No diff available."

  defp render_diff_lines(diff) do
    diff
    |> String.split("\n")
    |> Enum.map_join(fn line ->
      escaped = line |> Phoenix.HTML.html_escape() |> Phoenix.HTML.safe_to_string()

      cond do
        String.starts_with?(line, "+++") or String.starts_with?(line, "---") ->
          ~s(<span class="text-gray-500 dark:text-gray-400 font-bold">#{escaped}</span>\n)

        String.starts_with?(line, "@@") ->
          ~s(<span class="text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-900/30">#{escaped}</span>\n)

        String.starts_with?(line, "+") ->
          ~s(<span class="text-green-700 dark:text-green-400 bg-green-50 dark:bg-green-900/20">#{escaped}</span>\n)

        String.starts_with?(line, "-") ->
          ~s(<span class="text-red-700 dark:text-red-400 bg-red-50 dark:bg-red-900/20">#{escaped}</span>\n)

        String.starts_with?(line, "diff ") ->
          ~s(<span class="text-gray-900 dark:text-white font-bold border-t dark:border-gray-700 pt-2 mt-2 block">#{escaped}</span>\n)

        true ->
          ~s(<span class="text-gray-700 dark:text-gray-300">#{escaped}</span>\n)
      end
    end)
    |> Phoenix.HTML.raw()
  end
end
