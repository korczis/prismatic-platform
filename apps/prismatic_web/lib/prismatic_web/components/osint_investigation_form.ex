defmodule PrismaticWeb.Components.OsintInvestigationForm do
  @moduledoc """
  Reusable form component for creating OSINT investigation cases.

  Provides a complete form with validation for creating new investigation cases
  with support for different identifier types (email, URL, IČO, person, etc.).

  ## Usage

      <.live_component
        module={PrismaticWeb.Components.OsintInvestigationForm}
        id="investigation-form"
        on_submit={&handle_create_case/1}
      />
  """

  use PrismaticWeb, :live_component

  alias Prismatic.Investigations.Case

  @impl true
  def mount(socket) do
    {:ok,
     socket
     |> assign(:changeset, Case.changeset(%Case{}, %{}))
     |> assign(:show_advanced, false)}
  end

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, assigns)}
  end

  @impl true
  def handle_event("validate", %{"case" => case_params}, socket) do
    changeset =
      %Case{}
      |> Case.changeset(case_params)
      |> Map.put(:action, :validate)

    {:noreply, assign(socket, :changeset, changeset)}
  end

  def handle_event("toggle_advanced", _params, socket) do
    {:noreply, assign(socket, :show_advanced, !socket.assigns.show_advanced)}
  end

  def handle_event("submit", %{"case" => case_params}, socket) do
    changeset = Case.changeset(%Case{}, case_params)

    if changeset.valid? do
      # Notify parent LiveView via callback
      send(self(), {:create_case, case_params})
      {:noreply, assign(socket, :changeset, Case.changeset(%Case{}, %{}))}
    else
      {:noreply, assign(socket, :changeset, Map.put(changeset, :action, :insert))}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="w-full">
      <.form
        for={@changeset}
        id={"#{@id}-form"}
        phx-target={@myself}
        phx-change="validate"
        phx-submit="submit"
        class="space-y-6"
      >
        <!-- Identifier Input -->
        <div>
          <label for="case_identifier" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
            Investigation Target
          </label>
          <.input
            field={@changeset[:identifier]}
            type="text"
            placeholder="email@example.com, https://example.com, 12345678, etc."
            required
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:placeholder-gray-400 dark:text-white"
          />
          <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
            Enter email, URL, IČO, domain, phone, IP address, or person name
          </p>
        </div>
        
    <!-- Identifier Type Selection -->
        <div>
          <label for="case_identifier_type" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
            Target Type
          </label>
          <.input
            field={@changeset[:identifier_type]}
            type="select"
            options={[
              {"Email Address", :email},
              {"URL / Website", :url},
              {"IČO (Company ID)", :ico},
              {"Person Name", :person},
              {"Organization", :organization},
              {"Phone Number", :phone},
              {"Domain", :domain},
              {"IP Address", :ip}
            ]}
            required
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
          />
        </div>
        
    <!-- Priority Selection -->
        <div>
          <label for="case_priority" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
            Priority
          </label>
          <.input
            field={@changeset[:priority]}
            type="select"
            options={[
              {"Low", :low},
              {"Normal", :normal},
              {"High", :high},
              {"Critical", :critical}
            ]}
            class="bg-gray-50 border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
          />
        </div>
        
    <!-- Advanced Options Toggle -->
        <div>
          <button
            type="button"
            phx-click="toggle_advanced"
            phx-target={@myself}
            class="text-sm font-medium text-blue-600 hover:text-blue-700 dark:text-blue-500 dark:hover:text-blue-400"
          >
            {if @show_advanced, do: "Hide", else: "Show"} Advanced Options
          </button>
        </div>
        
    <!-- Advanced Options (Collapsible) -->
        <div :if={@show_advanced} class="space-y-4 p-4 bg-gray-50 dark:bg-gray-800 rounded-lg">
          <!-- Title -->
          <div>
            <label for="case_title" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Case Title (Optional)
            </label>
            <.input
              field={@changeset[:title]}
              type="text"
              placeholder="Descriptive title for this investigation"
              class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            />
          </div>
          
    <!-- Description -->
          <div>
            <label for="case_description" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Description (Optional)
            </label>
            <.input
              field={@changeset[:description]}
              type="textarea"
              placeholder="Additional context or notes about this investigation"
              rows="3"
              class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            />
          </div>
          
    <!-- Tags -->
          <div>
            <label for="case_tags" class="block mb-2 text-sm font-medium text-gray-900 dark:text-white">
              Tags (Optional)
            </label>
            <.input
              field={@changeset[:tags]}
              type="text"
              placeholder="comma, separated, tags"
              class="bg-white border border-gray-300 text-gray-900 text-sm rounded-lg focus:ring-blue-500 focus:border-blue-500 block w-full p-2.5 dark:bg-gray-700 dark:border-gray-600 dark:text-white"
            />
            <p class="mt-1 text-xs text-gray-500 dark:text-gray-400">
              Comma-separated list of tags for categorization
            </p>
          </div>
        </div>
        
    <!-- Submit Button -->
        <div class="flex items-center justify-end space-x-3">
          <button
            type="button"
            phx-click="close"
            class="text-gray-700 bg-white hover:bg-gray-100 focus:ring-4 focus:outline-none focus:ring-gray-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center dark:bg-gray-600 dark:text-white dark:hover:bg-gray-700 dark:focus:ring-gray-800"
          >
            Cancel
          </button>
          <button
            type="submit"
            disabled={!@changeset.valid?}
            class="text-white bg-blue-700 hover:bg-blue-800 focus:ring-4 focus:outline-none focus:ring-blue-300 font-medium rounded-lg text-sm px-5 py-2.5 text-center disabled:bg-gray-400 disabled:cursor-not-allowed dark:bg-blue-600 dark:hover:bg-blue-700 dark:focus:ring-blue-800"
          >
            Create Investigation
          </button>
        </div>
      </.form>
    </div>
    """
  end
end
