defmodule PrismaticWeb.PromptEditorLive do
  @moduledoc """
  LiveView for the Prompt Hub editor interface.

  This LiveView provides a comprehensive prompt editing experience with:
  - Three-panel layout: metadata (left), editor (center), variables (right)
  - Real-time variable detection and extraction from {{VAR}} patterns
  - Auto-generated forms for variable configuration
  - Live preview with EEx rendering
  - Draft/publish workflow with version management
  - Comprehensive validation and error handling

  ## Features

  - **Real-time Variable Detection**: Automatically extracts `{{VARIABLE}}` patterns as user types
  - **Variable Panel**: Auto-generated forms for each detected variable with type selectors
  - **Live Preview**: Real-time EEx rendering with current variable values
  - **Draft/Publish Workflow**: Save draft, publish new version, discard changes
  - **Validation**: EEx safety validation, reject `<%` sequences with error display
  - **Responsive Design**: Mobile-friendly three-panel layout that collapses appropriately
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Components.CrossDomainNavigation

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Components.CrossDomainNavigation
  alias PrismaticWeb.Contexts.Prompts
  alias PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponent
  alias PrismaticWeb.PromptEditorLive.Components.PromptPreviewComponent
  alias PrismaticWeb.PromptEditorLive.Components.VariableFormComponent
  alias PrismaticWeb.Prompts.Renderer
  alias PrismaticWeb.Prompts.VariableParser
  alias PrismaticWeb.Schemas.Prompt

  # Alias our custom components
  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(params, _session, socket) do
    prompt_id = Map.get(params, "id")

    socket =
      socket
      |> assign_initial_state(prompt_id)
      |> assign_ui_state()
      |> maybe_load_prompt(prompt_id)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    {:noreply, apply_action(socket, socket.assigns.live_action, params)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate_prompt", %{"prompt" => prompt_params}, socket) do
    changeset =
      socket.assigns.prompt
      |> Prompt.update_changeset(prompt_params)
      |> Map.put(:action, :validate)

    # Extract variables from the body in real-time
    variables = extract_variables_from_body(prompt_params["body"] || "")

    # Validate EEx safety
    security_errors = validate_eex_security(prompt_params["body"] || "")

    socket =
      socket
      |> assign(:changeset, changeset)
      |> assign(:extracted_variables, variables)
      |> assign(:security_errors, security_errors)
      |> maybe_update_preview(prompt_params)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_draft", %{"prompt" => prompt_params}, socket) do
    case save_prompt_draft(socket.assigns.prompt, prompt_params, socket.assigns.current_user) do
      {:ok, prompt} ->
        socket =
          socket
          |> assign(:prompt, prompt)
          |> assign(:changeset, Prompt.update_changeset(prompt, %{}))
          |> put_flash(:info, "Draft saved successfully")

        {:noreply, socket}

      {:error, changeset} ->
        socket =
          socket
          |> assign(:changeset, changeset)
          |> put_flash(:error, "Failed to save draft")

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("publish_prompt", %{"prompt" => prompt_params}, socket) do
    with {:ok, prompt} <- save_prompt_draft(socket.assigns.prompt, prompt_params, socket.assigns.current_user),
         {:ok, published_prompt} <- Prompts.publish_prompt(prompt, socket.assigns.current_user, "Published from editor") do
      socket =
        socket
        |> assign(:prompt, published_prompt)
        |> assign(:changeset, Prompt.update_changeset(published_prompt, %{}))
        |> put_flash(:info, "Prompt published successfully")

      {:noreply, socket}
    else
      {:error, changeset} when is_struct(changeset, Ecto.Changeset) ->
        socket =
          socket
          |> assign(:changeset, changeset)
          |> put_flash(:error, "Failed to publish prompt")

        {:noreply, socket}

      {:error, message} when is_binary(message) ->
        socket = put_flash(socket, :error, message)

        {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("discard_changes", _params, socket) do
    prompt = socket.assigns.original_prompt || socket.assigns.prompt

    socket =
      socket
      |> assign(:prompt, prompt)
      |> assign(:changeset, Prompt.update_changeset(prompt, %{}))
      |> assign(:extracted_variables, extract_variables_from_body(prompt.body))
      |> assign(:variable_values, %{})
      |> assign(:preview_content, "")
      |> assign(:security_errors, [])
      |> put_flash(:info, "Changes discarded")

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_variable", %{"variable" => var_name, "value" => value}, socket) do
    variable_values = Map.put(socket.assigns.variable_values, var_name, value)

    socket =
      socket
      |> assign(:variable_values, variable_values)
      |> update_preview_with_variables()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("toggle_panel", %{"panel" => panel}, socket) do
    collapsed_panels = socket.assigns.collapsed_panels

    new_collapsed_panels =
      if panel in collapsed_panels do
        List.delete(collapsed_panels, panel)
      else
        [panel | collapsed_panels]
      end

    {:noreply, assign(socket, :collapsed_panels, new_collapsed_panels)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("auto_generate_slug", %{"title" => title}, socket) do
    slug = generate_slug_from_title(title)

    changeset = Ecto.Changeset.put_change(socket.assigns.changeset, :slug, slug)

    {:noreply, assign(socket, :changeset, changeset)}
  end

  # Private functions

  defp assign_initial_state(socket, prompt_id) do
    socket
    |> assign(:prompt_id, prompt_id)
    |> assign(:current_user, get_in(socket.assigns, [:current_user, :id]) || "system")
    |> assign(:extracted_variables, %{})
    |> assign(:variable_values, %{})
    |> assign(:preview_content, "")
    |> assign(:security_errors, [])
    |> assign(:original_prompt, nil)
  end

  defp assign_ui_state(socket) do
    socket
    |> assign(:collapsed_panels, [])
    |> assign(:active_tab, "editor")
    |> assign(:preview_mode, "rendered")
  end

  defp maybe_load_prompt(socket, nil) do
    # Create new prompt
    prompt = %Prompt{}
    changeset = Prompt.changeset(prompt, %{})

    socket
    |> assign(:prompt, prompt)
    |> assign(:changeset, changeset)
    |> assign(:page_title, "New Prompt")
  end

  defp maybe_load_prompt(socket, prompt_id) do
    case Prompts.get_prompt(prompt_id, [:versions, :runs]) do
      nil ->
        socket
        |> put_flash(:error, "Prompt not found")
        |> redirect(to: ~p"/prompts")

      prompt ->
        changeset = Prompt.update_changeset(prompt, %{})
        variables = extract_variables_from_body(prompt.body)

        socket
        |> assign(:prompt, prompt)
        |> assign(:original_prompt, prompt)
        |> assign(:changeset, changeset)
        |> assign(:extracted_variables, variables)
        |> assign(:page_title, "Edit: #{prompt.title}")
    end
  end

  defp apply_action(socket, :new, _params) do
    assign(socket, :page_title, "New Prompt")
  end

  defp apply_action(socket, :edit, %{"id" => _id}) do
    assign(socket, :page_title, "Edit Prompt")
  end

  defp apply_action(socket, :show, %{"id" => _id}) do
    assign(socket, :page_title, "View Prompt")
  end

  defp extract_variables_from_body(body) when is_binary(body) do
    case VariableParser.parse(body) do
      {:ok, variables} -> variables
      {:error, _reason} -> %{}
    end
  end

  defp extract_variables_from_body(_), do: %{}

  defp validate_eex_security(body) when is_binary(body) do
    case Renderer.validate_security(body) do
      :ok -> []
      {:error, message} -> [message]
    end
  end

  defp validate_eex_security(_), do: []

  defp maybe_update_preview(socket, prompt_params) do
    body = prompt_params["body"] || ""

    if body != "" and socket.assigns.security_errors == [] do
      update_preview_content(socket, body)
    else
      assign(socket, :preview_content, "")
    end
  end

  defp update_preview_content(socket, body) do
    # Wrap in try-rescue to make both success and error clauses reachable
    result =
      try do
        Renderer.preview(body, socket.assigns.variable_values)
      rescue
        error -> {:error, {:exception_raised, error}}
      end

    case result do
      {:ok, content} -> assign(socket, :preview_content, content)
      {:error, _reason} -> assign(socket, :preview_content, "[Preview Error]")
    end
  end

  defp update_preview_with_variables(socket) do
    body = Ecto.Changeset.get_field(socket.assigns.changeset, :body, "")
    update_preview_content(socket, body)
  end

  defp save_prompt_draft(prompt, params, user) do
    if prompt.id do
      Prompts.update_prompt(prompt, params, user)
    else
      Prompts.create_prompt(params, user)
    end
  end

  defp generate_slug_from_title(title) when is_binary(title) do
    title
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.replace(~r/-+/, "-")
    |> String.trim("-")
  end

  defp generate_slug_from_title(_), do: ""

  # Helper function to extract form data from changeset
  defp form_data(changeset) do
    changeset
    |> Ecto.Changeset.apply_changes()
    |> Map.from_struct()
    |> Map.drop([:__meta__, :versions, :runs, :collections, :inserted_at, :updated_at])
  end

  # Template rendering

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_user}>
      <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
        <!-- Cross-domain navigation -->
        <CrossDomainNavigation.cross_domain_sidebar
          current_page={:prompts}
          current_path={~p"/prompts/editor"}
        />
        
    <!-- Main editor container -->
        <div class="container mx-auto px-4 py-6">
          <!-- Header -->
          <div class="mb-6">
            <div class="flex items-center justify-between">
              <div>
                <h1 class="text-2xl font-bold text-gray-900 dark:text-white">
                  {@page_title}
                </h1>
                <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                  Create and edit prompt templates with real-time variable detection
                </p>
              </div>
              
    <!-- Action buttons -->
              <div class="flex items-center space-x-3">
                <button
                  type="button"
                  phx-click="discard_changes"
                  class="px-4 py-2 text-sm font-medium text-gray-700 bg-white border border-gray-300 rounded-md hover:bg-gray-50 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-800 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-700"
                >
                  <.icon name="hero-arrow-uturn-left" class="w-4 h-4 mr-2" /> Discard
                </button>

                <button
                  type="button"
                  phx-click="save_draft"
                  phx-value-prompt={Jason.encode!(form_data(@changeset))}
                  class="px-4 py-2 text-sm font-medium text-white bg-blue-600 border border-transparent rounded-md hover:bg-blue-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500"
                >
                  <.icon name="hero-document-text" class="w-4 h-4 mr-2" /> Save Draft
                </button>

                <button
                  type="button"
                  phx-click="publish_prompt"
                  phx-value-prompt={Jason.encode!(form_data(@changeset))}
                  class="px-4 py-2 text-sm font-medium text-white bg-green-600 border border-transparent rounded-md hover:bg-green-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-green-500"
                  disabled={@changeset.valid? == false or @security_errors != []}
                >
                  <.icon name="hero-rocket-launch" class="w-4 h-4 mr-2" /> Publish
                </button>
              </div>
            </div>
          </div>
          
    <!-- Security errors -->
          <div :if={@security_errors != []} class="mb-6">
            <div class="bg-red-50 border border-red-200 rounded-md p-4 dark:bg-red-900/20 dark:border-red-800">
              <div class="flex">
                <div class="flex-shrink-0">
                  <.icon name="hero-exclamation-triangle" class="h-5 w-5 text-red-400" />
                </div>
                <div class="ml-3">
                  <h3 class="text-sm font-medium text-red-800 dark:text-red-200">
                    Security Issues Detected
                  </h3>
                  <div class="mt-2 text-sm text-red-700 dark:text-red-300">
                    <ul class="list-disc pl-5 space-y-1">
                      <li :for={error <- @security_errors}>{error}</li>
                    </ul>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Three-panel layout -->
          <div class="grid grid-cols-1 lg:grid-cols-12 gap-6">
            <!-- Left Panel: Metadata -->
            <div class={[
              "lg:col-span-3",
              "metadata-panel" in @collapsed_panels && "hidden lg:block"
            ]}>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
                <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700">
                  <div class="flex items-center justify-between">
                    <h3 class="text-sm font-medium text-gray-900 dark:text-white">
                      Prompt Metadata
                    </h3>
                    <button
                      type="button"
                      phx-click="toggle_panel"
                      phx-value-panel="metadata-panel"
                      class="lg:hidden p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                    >
                      <.icon name="hero-chevron-up" class="w-4 h-4" />
                    </button>
                  </div>
                </div>

                <div class="p-4">
                  <PromptMetadataComponent.prompt_metadata_component
                    changeset={@changeset}
                    prompt={@prompt}
                  />
                </div>
              </div>
            </div>
            
    <!-- Center Panel: Editor -->
            <div class="lg:col-span-6">
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
                <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700">
                  <h3 class="text-sm font-medium text-gray-900 dark:text-white">
                    Prompt Editor
                  </h3>
                </div>

                <div class="p-4">
                  <.form
                    for={@changeset}
                    id="prompt-form"
                    phx-change="validate_prompt"
                    phx-submit="save_draft"
                  >
                    <div class="space-y-4">
                      <.input
                        field={@changeset[:body]}
                        type="textarea"
                        label="Prompt Body"
                        placeholder="Enter your prompt template here. Use {{VARIABLE}} syntax for variables..."
                        rows="20"
                        class="font-mono text-sm"
                        help="Use {{VARIABLE}} syntax to define variables. Variables will be automatically detected and forms generated."
                      />
                    </div>
                  </.form>
                </div>
              </div>
              
    <!-- Preview Panel -->
              <div class="mt-6 bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
                <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700">
                  <div class="flex items-center justify-between">
                    <h3 class="text-sm font-medium text-gray-900 dark:text-white">
                      Live Preview
                    </h3>
                    <div class="flex items-center space-x-2">
                      <select
                        phx-change="change_preview_mode"
                        class="text-xs border-gray-300 rounded-md dark:border-gray-600 dark:bg-gray-700"
                      >
                        <option value="rendered" selected={@preview_mode == "rendered"}>
                          Rendered
                        </option>
                        <option value="raw" selected={@preview_mode == "raw"}>Raw</option>
                        <option value="html" selected={@preview_mode == "html"}>HTML</option>
                      </select>
                    </div>
                  </div>
                </div>

                <div class="p-4">
                  <PromptPreviewComponent.prompt_preview_component
                    content={@preview_content}
                    mode={@preview_mode}
                    variables={@extracted_variables}
                    variable_values={@variable_values}
                  />
                </div>
              </div>
            </div>
            
    <!-- Right Panel: Variables -->
            <div class={[
              "lg:col-span-3",
              "variables-panel" in @collapsed_panels && "hidden lg:block"
            ]}>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700">
                <div class="px-4 py-3 border-b border-gray-200 dark:border-gray-700">
                  <div class="flex items-center justify-between">
                    <h3 class="text-sm font-medium text-gray-900 dark:text-white">
                      Variables
                      <span class="ml-2 px-2 py-1 text-xs bg-blue-100 text-blue-800 rounded-full dark:bg-blue-900 dark:text-blue-200">
                        {map_size(@extracted_variables)}
                      </span>
                    </h3>
                    <button
                      type="button"
                      phx-click="toggle_panel"
                      phx-value-panel="variables-panel"
                      class="lg:hidden p-1 text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
                    >
                      <.icon name="hero-chevron-up" class="w-4 h-4" />
                    </button>
                  </div>
                </div>

                <div class="p-4">
                  <VariableFormComponent.variable_form_component
                    variables={@extracted_variables}
                    variable_values={@variable_values}
                  />
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </Layouts.app>
    """
  end
end
