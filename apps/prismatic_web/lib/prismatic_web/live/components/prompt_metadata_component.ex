defmodule PrismaticWeb.PromptEditorLive.Components.PromptMetadataComponent do
  @moduledoc """
  Component for prompt metadata management in the Prompt Hub editor.

  This component handles all metadata aspects of prompt editing including:
  - Title and slug management with auto-generation
  - Tag management with autocomplete and validation
  - Description editing with character limits
  - Engine selection with descriptions
  - Visibility settings and draft status

  ## Features

  - **Title and slug management**: Auto-generate slug from title
  - **Tag management**: Add/remove tags with autocomplete
  - **Description editing**: Rich text description with character count
  - **Engine selection**: Choose rendering engine (EEx default)
  - **Visibility settings**: Draft/published status
  - **Validation**: Real-time validation with error display
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  @doc """
  Renders the prompt metadata component.

  ## Assigns

  - `changeset` - Ecto changeset for the prompt
  - `prompt` - The prompt struct
  - `available_tags` - List of available tags for autocomplete (optional)
  - `target` - LiveView target for events (optional)
  """
  attr :changeset, :any, required: true, doc: "Ecto changeset for the prompt"
  attr :prompt, :map, required: true, doc: "The prompt struct"
  attr :available_tags, :list, default: [], doc: "Available tags for autocomplete"
  attr :target, :any, default: nil, doc: "LiveView target for events"

  @spec prompt_metadata_component(term()) :: term()
  def prompt_metadata_component(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Title and Slug -->
      <div class="space-y-4">
        <div>
          <.input
            field={Map.get(@changeset, :title)}
            type="text"
            label="Title"
            placeholder="Enter prompt title..."
            required
            help="A descriptive title for your prompt template"
          />
        </div>

        <div class="flex space-x-2">
          <div class="flex-1">
            <.input
              field={Map.get(@changeset, :slug)}
              type="text"
              label="Slug"
              placeholder="auto-generated-from-title"
              help="URL-friendly identifier for this prompt"
            />
          </div>
          <div class="flex items-end">
            <button
              type="button"
              phx-click="auto_generate_slug"
              phx-value-title={Ecto.Changeset.get_field(@changeset, :title, "")}
              phx-target={@target}
              class="px-3 py-2 text-xs font-medium text-gray-700 bg-gray-100 border border-gray-300 rounded-md hover:bg-gray-200 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-blue-500 dark:bg-gray-700 dark:text-gray-300 dark:border-gray-600 dark:hover:bg-gray-600"
              title="Auto-generate slug from title"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>
      
    <!-- Description -->
      <div>
        <.input
          field={Map.get(@changeset, :description)}
          type="textarea"
          label="Description"
          placeholder="Describe what this prompt does and when to use it..."
          rows="4"
          help={description_help_text(@changeset)}
        />
      </div>
      
    <!-- Tags -->
      <div>
        <.input
          field={Map.get(@changeset, :tags)}
          type="text"
          label="Tags"
          placeholder="Enter tags separated by commas..."
          help="Use tags to organize and categorize your prompts"
        />
        
    <!-- Tag suggestions -->
        <div :if={@available_tags != []} class="mt-2">
          <p class="text-xs text-gray-500 dark:text-gray-400 mb-2">Suggested tags:</p>
          <div class="flex flex-wrap gap-1">
            <button
              :for={tag <- Enum.take(@available_tags, 10)}
              type="button"
              phx-click="add_tag"
              phx-value-tag={tag}
              phx-target={@target}
              class="inline-flex items-center px-2 py-1 text-xs font-medium text-blue-700 bg-blue-100 rounded-full hover:bg-blue-200 focus:outline-none focus:ring-2 focus:ring-blue-500 dark:bg-blue-900 dark:text-blue-200 dark:hover:bg-blue-800"
            >
              <.icon name="hero-plus" class="w-3 h-3 mr-1" />
              {tag}
            </button>
          </div>
        </div>
      </div>
      
    <!-- Engine Selection -->
      <div>
        <.input
          field={Map.get(@changeset, :engine)}
          type="select"
          label="Rendering Engine"
          options={engine_options()}
          help="Choose the template engine for rendering this prompt"
        />
        
    <!-- Engine description -->
        <div class="mt-2 p-3 bg-blue-50 dark:bg-blue-900/20 rounded-md">
          <p class="text-xs text-blue-700 dark:text-blue-300">
            {get_engine_description(Ecto.Changeset.get_field(@changeset, :engine, "eex"))}
          </p>
        </div>
      </div>
      
    <!-- Status and Version Info -->
      <div class="border-t border-gray-200 dark:border-gray-600 pt-4">
        <div class="space-y-3">
          <!-- Draft status -->
          <div class="flex items-center justify-between">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Status</span>
            <span class={[
              "inline-flex items-center px-2 py-1 rounded-full text-xs font-medium",
              status_class(@prompt)
            ]}>
              <span class={["w-1.5 h-1.5 rounded-full mr-1.5", status_dot_class(@prompt)]}></span>
              {if @prompt.draft, do: "Draft", else: "Published"}
            </span>
          </div>
          
    <!-- Version info -->
          <div :if={@prompt.id} class="flex items-center justify-between">
            <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Version</span>
            <span class="text-sm text-gray-600 dark:text-gray-400">
              v{@prompt.version || 1}
            </span>
          </div>
          
    <!-- Created/Updated info -->
          <div :if={@prompt.inserted_at} class="text-xs text-gray-500 dark:text-gray-400 space-y-1">
            <div class="flex justify-between">
              <span>Created:</span>
              <span>{format_datetime(@prompt.inserted_at)}</span>
            </div>
            <div :if={@prompt.updated_at != @prompt.inserted_at} class="flex justify-between">
              <span>Updated:</span>
              <span>{format_datetime(@prompt.updated_at)}</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end

  # Helper functions

  defp engine_options do
    [
      {"EEx (Embedded Elixir)", "eex"},
      {"Plain Text", "plain"},
      {"Liquid", "liquid"},
      {"Mustache", "mustache"},
      {"Handlebars", "handlebars"}
    ]
  end

  defp get_engine_description("eex") do
    "EEx (Embedded Elixir) - Full Elixir template support with {{VARIABLE}} syntax. Recommended for most use cases."
  end

  defp get_engine_description("plain") do
    "Plain Text - Simple variable substitution without template processing. Fast and secure."
  end

  defp get_engine_description("liquid") do
    "Liquid - Shopify's template language. Good for user-generated content with safety controls."
  end

  defp get_engine_description("mustache") do
    "Mustache - Logic-less templates. Simple and portable across languages."
  end

  defp get_engine_description("handlebars") do
    "Handlebars - Extended Mustache with helpers and block expressions."
  end

  defp get_engine_description(_), do: "Unknown engine"

  defp description_help_text(changeset) do
    current_length = changeset |> Ecto.Changeset.get_field(:description, "") |> String.length()
    max_length = 1000
    remaining = max_length - current_length

    "#{current_length}/#{max_length} characters (#{remaining} remaining)"
  end

  defp status_class(prompt) do
    if prompt.draft do
      "bg-yellow-100 text-yellow-800 dark:bg-yellow-900 dark:text-yellow-200"
    else
      "bg-green-100 text-green-800 dark:bg-green-900 dark:text-green-200"
    end
  end

  defp status_dot_class(prompt) do
    if prompt.draft do
      "bg-yellow-500"
    else
      "bg-green-500"
    end
  end

  defp format_datetime(nil), do: "Never"

  defp format_datetime(datetime) do
    datetime
    |> DateTime.to_date()
    |> Date.to_string()
  end
end
