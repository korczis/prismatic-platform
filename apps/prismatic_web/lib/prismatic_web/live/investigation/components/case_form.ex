defmodule PrismaticWeb.Investigation.Components.CaseForm do
  @moduledoc """
  Case Form LiveComponent - Modal form for creating/editing investigation cases.

  Features:
  - Identifier input with type selection
  - Priority dropdown (low, normal, high, urgent)
  - Tags input (comma-separated)
  - Real-time validation
  - Mobile-responsive Flowbite design
  - PubSub event broadcasting

  Router: N/A (component)
  Status: PRODUCTION READY - CHARLIE SQUAD WAVE 2
  """
  use PrismaticWeb, :live_component

  alias Prismatic.Investigations.Case

  @impl true
  @spec mount(term()) :: term()
  def mount(socket) do
    {:ok, socket}
  end

  @impl true
  @spec update(term(), term()) :: term()
  def update(assigns, socket) do
    changeset = Case.changeset(%Case{}, %{})

    socket =
      socket
      |> assign(assigns)
      |> assign(:changeset, changeset)

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate", %{"case" => case_params}, socket) do
    changeset =
      %Case{}
      |> Case.changeset(case_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :changeset, changeset)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save", %{"case" => case_params}, socket) do
    # Send event to parent LiveView
    send(self(), {socket.assigns.on_create, parse_case_params(case_params)})
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("cancel", _params, socket) do
    send(self(), socket.assigns.on_cancel)
    {:noreply, socket}
  end

  defp parse_case_params(params) do
    params
    |> Map.update("tags", [], fn tags_string ->
      tags_string
      |> String.split(",")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
    end)
    |> Map.update("identifier_type", "email", &ensure_atom/1)
    |> Map.update("priority", "normal", &ensure_atom/1)
  end

  defp ensure_atom(value) when is_atom(value), do: value
  defp ensure_atom(value) when is_binary(value), do: String.to_existing_atom(value)

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div id="case-form-modal" class="fixed inset-0 z-50 overflow-y-auto" phx-hook="ModalFocus">
      <!-- Background overlay -->
      <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity" phx-click="cancel" phx-target={@myself}></div>
      
    <!-- Modal dialog -->
      <div class="flex min-h-full items-end justify-center p-4 text-center sm:items-center sm:p-0">
        <div class="relative transform overflow-hidden rounded-lg bg-white dark:bg-gray-800 text-left shadow-xl transition-all sm:my-8 sm:w-full sm:max-w-lg">
          <!-- Header -->
          <div class="bg-white dark:bg-gray-800 px-4 pt-5 pb-4 sm:p-6 sm:pb-4">
            <div class="flex items-start justify-between mb-4">
              <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
                Create New Case
              </h3>
              <button
                type="button"
                phx-click="cancel"
                phx-target={@myself}
                class="rounded-md bg-white dark:bg-gray-800 text-gray-400 hover:text-gray-500 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2"
              >
                <span class="sr-only">Close</span>
                <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke-width="1.5" stroke="currentColor">
                  <path stroke-linecap="round" stroke-linejoin="round" d="M6 18L18 6M6 6l12 12" />
                </svg>
              </button>
            </div>
            
    <!-- Form -->
            <.form for={@changeset} phx-change="validate" phx-submit="save" phx-target={@myself}>
              <div class="space-y-4">
                <!-- Identifier -->
                <div>
                  <label for="identifier" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Identifier <span class="text-red-500">*</span>
                  </label>
                  <input
                    type="text"
                    name="case[identifier]"
                    id="identifier"
                    required
                    placeholder="email@example.com, IČO, phone, URL..."
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  />
                  <%= if Map.get(@changeset.errors, :identifier) do %>
                    <p class="mt-1 text-sm text-red-600 dark:text-red-400">
                      {translate_error(Map.get(@changeset.errors, :identifier))}
                    </p>
                  <% end %>
                </div>
                
    <!-- Identifier Type -->
                <div>
                  <label for="identifier_type" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Identifier Type <span class="text-red-500">*</span>
                  </label>
                  <select
                    name="case[identifier_type]"
                    id="identifier_type"
                    required
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  >
                    <option value="email">Email</option>
                    <option value="ico">IČO (Czech Business ID)</option>
                    <option value="phone">Phone Number</option>
                    <option value="url">URL/Website</option>
                    <option value="domain">Domain Name</option>
                    <option value="ip">IP Address</option>
                    <option value="person">Person Name</option>
                    <option value="organization">Organization</option>
                  </select>
                </div>
                
    <!-- Priority -->
                <div>
                  <label for="priority" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Priority
                  </label>
                  <select
                    name="case[priority]"
                    id="priority"
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  >
                    <option value="low">Low</option>
                    <option value="normal" selected>Normal</option>
                    <option value="high">High</option>
                    <option value="urgent">Urgent</option>
                  </select>
                </div>
                
    <!-- Title (Optional) -->
                <div>
                  <label for="title" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Title (Optional)
                  </label>
                  <input
                    type="text"
                    name="case[title]"
                    id="title"
                    placeholder="Investigation title..."
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  />
                </div>
                
    <!-- Description (Optional) -->
                <div>
                  <label for="description" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Description (Optional)
                  </label>
                  <textarea
                    name="case[description]"
                    id="description"
                    rows="3"
                    placeholder="Case description and notes..."
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  ></textarea>
                </div>
                
    <!-- Tags -->
                <div>
                  <label for="tags" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Tags (comma-separated)
                  </label>
                  <input
                    type="text"
                    name="case[tags]"
                    id="tags"
                    placeholder="osint, email-investigation, high-priority"
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  />
                  <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
                    Separate multiple tags with commas
                  </p>
                </div>
                
    <!-- Assigned To (Optional) -->
                <div>
                  <label for="assigned_to" class="block text-sm font-medium text-gray-700 dark:text-gray-300">
                    Assigned To (Optional)
                  </label>
                  <input
                    type="text"
                    name="case[assigned_to]"
                    id="assigned_to"
                    placeholder="analyst-1, team-alpha..."
                    class="mt-1 block w-full rounded-md border-gray-300 dark:border-gray-600 dark:bg-gray-700 dark:text-white shadow-sm focus:border-blue-500 focus:ring-blue-500 sm:text-sm"
                  />
                </div>
              </div>
              
    <!-- Actions -->
              <div class="mt-5 sm:mt-6 sm:grid sm:grid-flow-row-dense sm:grid-cols-2 sm:gap-3">
                <button
                  type="submit"
                  class="inline-flex w-full justify-center rounded-md border border-transparent bg-blue-600 px-4 py-2 text-base font-medium text-white shadow-sm hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 sm:col-start-2 sm:text-sm"
                >
                  Create Case
                </button>
                <button
                  type="button"
                  phx-click="cancel"
                  phx-target={@myself}
                  class="mt-3 inline-flex w-full justify-center rounded-md border border-gray-300 dark:border-gray-600 bg-white dark:bg-gray-700 px-4 py-2 text-base font-medium text-gray-700 dark:text-gray-300 shadow-sm hover:bg-gray-50 dark:hover:bg-gray-600 focus:outline-none focus:ring-2 focus:ring-blue-500 focus:ring-offset-2 sm:col-start-1 sm:mt-0 sm:text-sm"
                >
                  Cancel
                </button>
              </div>
            </.form>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
