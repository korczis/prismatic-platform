defmodule PrismaticWeb.ClaudeImportLive do
  @moduledoc false
  use PrismaticWeb, :live_view

  # Note: PrismaticClaude modules called dynamically via apply/3
  # to avoid compile-time dependency warnings (cross-app compilation order)

  alias PrismaticClaude.Diff.Semantic
  alias PrismaticClaude.Mendel.Launcher

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:canon, "")
     |> assign(:plan_input, "")
     |> assign(:base, %{})
     |> assign(:current, %{})
     |> assign(:patch, %{})
     |> assign(:diff_preview, nil)
     |> assign(:conflicts, [])
     |> assign(:merged, nil)
     |> assign(:page_title, "Claude Import & Diff")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_canon", %{"canon" => canon_text}, socket) do
    case parse_yaml_or_json(canon_text) do
      {:ok, parsed} ->
        {:noreply,
         socket
         |> assign(:canon, canon_text)
         |> assign(:base, parsed)
         |> put_flash(:info, "Canon loaded successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to parse canon: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("load_plan", %{"plan" => plan_text}, socket) do
    case parse_yaml_or_json(plan_text) do
      {:ok, parsed} ->
        {:noreply,
         socket
         |> assign(:plan_input, plan_text)
         |> assign(:patch, parsed)
         |> put_flash(:info, "Plan loaded successfully")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Failed to parse plan: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("preview_diff", _params, socket) do
    base = socket.assigns.base
    current = socket.assigns.current
    patch = socket.assigns.patch

    if map_size(base) == 0 or map_size(patch) == 0 do
      {:noreply, put_flash(socket, :warning, "Load both canon and plan first")}
    else
      case safe_semantic_merge(base, current, patch) do
        {:ok, merged} ->
          diff = safe_semantic_diff(base, merged)
          diff_text = safe_semantic_preview(base, diff)

          {:noreply,
           socket
           |> assign(:diff_preview, diff_text)
           |> assign(:merged, merged)
           |> assign(:conflicts, [])
           |> put_flash(:info, "Diff preview generated (no conflicts)")}

        {:conflict, conflict_paths, partial} ->
          diff = safe_semantic_diff(base, partial)
          diff_text = safe_semantic_preview(base, diff)

          {:noreply,
           socket
           |> assign(:diff_preview, diff_text)
           |> assign(:merged, partial)
           |> assign(:conflicts, conflict_paths)
           |> put_flash(:warning, "Conflicts detected at: #{Enum.join(conflict_paths, ", ")}")}

        {:error, reason} ->
          {:noreply, put_flash(socket, :error, "Merge failed: #{inspect(reason)}")}
      end
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("apply_diff", _params, socket) do
    conflicts = socket.assigns.conflicts
    merged = socket.assigns.merged

    if length(conflicts) > 0 do
      {:noreply, put_flash(socket, :error, "Cannot apply diff with conflicts")}
    else
      if merged do
        # Update current to merged state
        {:noreply,
         socket
         |> assign(:current, merged)
         |> assign(:diff_preview, nil)
         |> put_flash(:info, "Diff applied successfully")
         |> push_event("pane:refresh", %{id: "panel-claude-import"})}
      else
        {:noreply, put_flash(socket, :warning, "No diff to apply")}
      end
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("launch_ab_dry", _params, socket) do
    plan_input = socket.assigns.plan_input

    case parse_yaml_or_json(plan_input) do
      {:ok, plan} ->
        case safe_mendel_launch(plan, mode: :dry) do
          :ok ->
            {:noreply,
             socket
             |> put_flash(:info, "A/B dry-run launched successfully")
             |> push_event("toast", %{level: "info", message: "A/B dry-run complete"})}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Launch failed: #{inspect(reason)}")}
        end

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Invalid plan: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("launch_ab_real", _params, socket) do
    plan_input = socket.assigns.plan_input

    case parse_yaml_or_json(plan_input) do
      {:ok, plan} ->
        case safe_mendel_launch(plan, mode: :real) do
          :ok ->
            {:noreply,
             socket
             |> put_flash(:info, "A/B real launch completed")
             |> push_event("toast", %{level: "success", message: "A/B real launch complete"})}

          {:error, reason} ->
            {:noreply, put_flash(socket, :error, "Launch failed: #{inspect(reason)}")}
        end

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, "Invalid plan: #{inspect(reason)}")}
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <h1 class="text-3xl font-bold text-gray-900 dark:text-white mb-6">
        Claude Import & Diff
      </h1>

      <div class="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-6">
        <!-- Canon Input -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Canon (BASE) - Read Only
          </h2>
          <form phx-submit="load_canon" class="space-y-4">
            <div>
              <label
                for="canon"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                YAML or JSON
              </label>
              <textarea
                id="canon"
                name="canon"
                rows="12"
                class="block w-full rounded-lg border border-gray-300 bg-gray-50 p-2.5 text-sm text-gray-900 focus:border-blue-500 focus:ring-blue-500 dark:border-gray-600 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400 dark:focus:border-blue-500 dark:focus:ring-blue-500"
                placeholder='{"agent": {"name": "example", "version": 1}}'
              ><%= @canon %></textarea>
            </div>
            <button
              type="submit"
              class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
            >
              Load Canon
            </button>
          </form>
        </div>
        
    <!-- Plan Input -->
        <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
          <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
            Mendel/Mycelium Plan (PATCH)
          </h2>
          <form phx-submit="load_plan" class="space-y-4">
            <div>
              <label
                for="plan"
                class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2"
              >
                YAML or JSON
              </label>
              <textarea
                id="plan"
                name="plan"
                rows="12"
                class="block w-full rounded-lg border border-gray-300 bg-gray-50 p-2.5 text-sm text-gray-900 focus:border-blue-500 focus:ring-blue-500 dark:border-gray-600 dark:bg-gray-700 dark:text-white dark:placeholder-gray-400 dark:focus:border-blue-500 dark:focus:ring-blue-500"
                placeholder='{"agent": {"name": "example", "version": 2, "new_field": "value"}}'
              ><%= @plan_input %></textarea>
            </div>
            <button
              type="submit"
              class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
            >
              Load Plan
            </button>
          </form>
        </div>
      </div>
      
    <!-- Diff Preview/Apply Section -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6 mb-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Diff Preview & Apply
        </h2>

        <div class="flex gap-4 mb-4">
          <button
            phx-click="preview_diff"
            class="text-white bg-purple-700 hover:bg-purple-800 focus:ring-4 focus:ring-purple-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-purple-600 dark:hover:bg-purple-700 dark:focus:ring-purple-800"
          >
            Preview Diff
          </button>

          <button
            phx-click="apply_diff"
            disabled={@conflicts != [] or is_nil(@merged)}
            class="text-white bg-green-700 hover:bg-green-800 focus:ring-4 focus:ring-green-300 font-medium rounded-lg text-sm px-5 py-2.5 disabled:opacity-50 disabled:cursor-not-allowed dark:bg-green-600 dark:hover:bg-green-700 dark:focus:ring-green-800"
          >
            Apply (no-conflict)
          </button>
        </div>

        <%= if @conflicts != [] do %>
          <div class="p-4 mb-4 text-sm text-red-800 rounded-lg bg-red-50 dark:bg-gray-800 dark:text-red-400">
            <span class="font-medium">Conflicts detected:</span>
            <ul class="mt-2 list-disc list-inside">
              <%= for path <- @conflicts do %>
                <li>{path}</li>
              <% end %>
            </ul>
          </div>
        <% end %>

        <%= if @diff_preview do %>
          <div class="bg-gray-50 dark:bg-gray-900 rounded-lg p-4 overflow-x-auto">
            <pre class="text-sm text-gray-800 dark:text-gray-200"><%= @diff_preview %></pre>
          </div>
        <% end %>
      </div>
      
    <!-- Launch Buttons -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm p-6">
        <h2 class="text-xl font-semibold text-gray-900 dark:text-white mb-4">
          Launch A/B Testing
        </h2>

        <div class="flex gap-4">
          <button
            phx-click="launch_ab_dry"
            class="text-white bg-yellow-400 hover:bg-yellow-500 focus:ring-4 focus:ring-yellow-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:focus:ring-yellow-900"
          >
            Launch A/B (Dry Run)
          </button>

          <button
            phx-click="launch_ab_real"
            class="text-white bg-red-700 hover:bg-red-800 focus:ring-4 focus:ring-red-300 font-medium rounded-lg text-sm px-5 py-2.5 dark:bg-red-600 dark:hover:bg-red-700 dark:focus:ring-red-900"
          >
            Launch A/B (Real)
          </button>
        </div>
      </div>
    </div>
    """
  end

  # Private helpers

  defp parse_yaml_or_json(text) when is_binary(text) do
    trimmed = String.trim(text)

    cond do
      trimmed == "" ->
        {:ok, %{}}

      String.starts_with?(trimmed, "{") or String.starts_with?(trimmed, "[") ->
        Jason.decode(trimmed)

      true ->
        case YamlElixir.read_from_string(trimmed) do
          {:ok, parsed} -> {:ok, parsed}
          {:error, _} = err -> err
        end
    end
  end

  # Safe PrismaticClaude Calls - Cross-App Defensive Pattern

  defp safe_semantic_merge(base, current, patch) do
    if Code.ensure_loaded?(Semantic) do
      apply(Semantic, :merge, [base, current, patch])
    else
      {:error, :module_not_available}
    end
  end

  defp safe_semantic_diff(base, target) do
    if Code.ensure_loaded?(Semantic) do
      apply(Semantic, :diff, [base, target])
    else
      %{}
    end
  end

  defp safe_semantic_preview(base, diff) do
    if Code.ensure_loaded?(Semantic) do
      apply(Semantic, :preview, [base, diff])
    else
      "Module not available - cannot preview diff"
    end
  end

  defp safe_mendel_launch(plan, opts) do
    if Code.ensure_loaded?(Launcher) do
      apply(Launcher, :launch, [plan, opts])
    else
      {:error, :module_not_available}
    end
  end
end
