defmodule PrismaticWeb.Academy.LearnLive do
  @moduledoc """
  Academy AI Learn Viewer LiveView.

  Universal AI content viewer that generates and displays learning content
  for any LearnTarget. Connects to the Universal Learn/Try system.

  Route: /academy/learn/:type/:slug

  ## Features

  - Parse type and slug from URL params
  - Validate type is one of the 8 valid LearnTarget types
  - Generate AI content on mount with loading state
  - User level selector (beginner/intermediate/advanced)
  - Format selector (tutorial/reference/interactive/quick_start)
  - Regenerate content when level or format changes
  - Learning objectives sidebar
  - Examples section with code blocks
  """

  use PrismaticWeb, :live_view

  alias PrismaticAcademy.LearnTarget
  alias PrismaticWeb.Content.MarkdownRenderer

  @impl true
  def mount(%{"type" => type_str, "slug" => slug}, _session, socket) do
    valid_type_strings = Enum.map(LearnTarget.valid_types(), &Atom.to_string/1)

    if type_str in valid_type_strings do
      type = String.to_existing_atom(type_str)
      target = LearnTarget.new(type, slug)

      socket =
        socket
        |> assign(:page_title, "Learn: #{humanize(slug)}")
        |> assign(:type, type)
        |> assign(:type_str, type_str)
        |> assign(:slug, slug)
        |> assign(:target, target)
        |> assign(:user_level, :intermediate)
        |> assign(:format, :tutorial)
        |> assign(:content, nil)
        |> assign(:objectives, [])
        |> assign(:examples, nil)
        |> assign(:loading, true)
        |> assign(:error, nil)

      if connected?(socket) do
        send(self(), :generate_content)
      end

      {:ok, socket}
    else
      socket =
        socket
        |> put_flash(:error, "Invalid learn type: #{type_str}. Valid types: #{Enum.join(valid_type_strings, ", ")}")
        |> push_navigate(to: ~p"/hub/academy")

      {:ok, socket}
    end
  end

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> put_flash(:error, "Invalid learn URL. Expected /academy/learn/:type/:slug")
      |> push_navigate(to: ~p"/hub/academy")

    {:ok, socket}
  end

  @impl true
  def handle_event("change_level", %{"level" => level_str}, socket) do
    case parse_level(level_str) do
      {:ok, level} ->
        socket =
          socket
          |> assign(:user_level, level)
          |> assign(:loading, true)
          |> assign(:error, nil)

        send(self(), :generate_content)
        {:noreply, socket}

      :error ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_event("change_format", %{"format" => format_str}, socket) do
    case parse_format(format_str) do
      {:ok, fmt} ->
        socket =
          socket
          |> assign(:format, fmt)
          |> assign(:loading, true)
          |> assign(:error, nil)

        send(self(), :generate_content)
        {:noreply, socket}

      :error ->
        {:noreply, socket}
    end
  end

  @impl true
  def handle_info(:generate_content, socket) do
    target = socket.assigns.target
    user_level = socket.assigns.user_level
    format = socket.assigns.format

    objectives = PrismaticAcademy.AIContentGenerator.TypeStrategy.learning_objectives(target.type, target.slug)

    case LearnTarget.generate_ai_content(target, user_level: user_level, format: format) do
      {:ok, generated} ->
        {:ok, examples_result} =
          PrismaticAcademy.AIContentGenerator.generate_examples(target, user_level)

        socket =
          socket
          |> assign(:content, generated)
          |> assign(:objectives, objectives)
          |> assign(:examples, examples_result)
          |> assign(:loading, false)
          |> assign(:error, nil)
          |> assign(:page_title, "Learn: #{generated.title}")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:loading, false)
          |> assign(:error, "Failed to generate content: #{inspect(reason)}")
          |> assign(:objectives, objectives)

        {:noreply, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page_chrome
      title={if @content, do: @content.title, else: "Learn: #{humanize(@slug)}"}
      subtitle={"Type: #{humanize_type(@type)} | #{@slug}"}
      breadcrumbs={[
        %{label: "Dashboard", href: "/hub/dashboard"},
        %{label: "Academy", href: "/hub/academy"},
        %{label: "Learn"}
      ]}
    >
      <div class="min-h-screen bg-gray-950 text-gray-100">
        <div class="max-w-7xl mx-auto px-6 py-8">
          <!-- Header with controls -->
          <div class="flex flex-col lg:flex-row lg:items-center lg:justify-between mb-8 gap-4">
            <div>
              <h1 class="text-2xl font-bold text-white">
                {if @content, do: @content.title, else: "Loading..."}
              </h1>
              <p class="mt-1 text-sm text-gray-400">
                Type: <span class="text-blue-400">{humanize_type(@type)}</span>
                | Slug: <span class="text-gray-300">{@slug}</span>
              </p>
            </div>

            <div class="flex items-center gap-4">
              <!-- Level selector -->
              <div>
                <label class="block text-xs text-gray-500 mb-1">Level</label>
                <select
                  phx-change="change_level"
                  name="level"
                  class="bg-white/[0.05] border border-white/10 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-blue-500 focus:border-blue-500"
                >
                  <option value="beginner" selected={@user_level == :beginner}>Beginner</option>
                  <option value="intermediate" selected={@user_level == :intermediate}>Intermediate</option>
                  <option value="advanced" selected={@user_level == :advanced}>Advanced</option>
                </select>
              </div>
              
    <!-- Format selector -->
              <div>
                <label class="block text-xs text-gray-500 mb-1">Format</label>
                <select
                  phx-change="change_format"
                  name="format"
                  class="bg-white/[0.05] border border-white/10 text-gray-200 text-sm rounded-lg px-3 py-2 focus:ring-blue-500 focus:border-blue-500"
                >
                  <option value="tutorial" selected={@format == :tutorial}>Tutorial</option>
                  <option value="reference" selected={@format == :reference}>Reference</option>
                  <option value="interactive" selected={@format == :interactive}>Interactive</option>
                  <option value="quick_start" selected={@format == :quick_start}>Quick Start</option>
                </select>
              </div>
              
    <!-- Back link -->
              <.link
                navigate={~p"/hub/academy"}
                class="inline-flex items-center px-4 py-2 text-sm font-medium text-gray-300 bg-white/[0.05] border border-white/10 rounded-lg hover:bg-white/[0.08] hover:text-white transition-colors"
              >
                Back to Academy
              </.link>
            </div>
          </div>
          
    <!-- Loading state -->
          <div :if={@loading} class="flex items-center justify-center py-20">
            <div class="text-center">
              <svg
                class="animate-spin h-10 w-10 text-blue-500 mx-auto mb-4"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 24 24"
              >
                <circle class="opacity-25" cx="12" cy="12" r="10" stroke="currentColor" stroke-width="4"></circle>
                <path
                  class="opacity-75"
                  fill="currentColor"
                  d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                >
                </path>
              </svg>
              <p class="text-gray-400 text-lg">Generating content...</p>
              <p class="text-gray-500 text-sm mt-1">
                Level: {@user_level} | Format: {@format}
              </p>
            </div>
          </div>
          
    <!-- Error state -->
          <div :if={@error && !@loading} class="mb-6 p-4 bg-red-900/30 border border-red-700 rounded-lg">
            <p class="text-red-400">{@error}</p>
          </div>
          
    <!-- Content area -->
          <div :if={!@loading && @content} class="grid grid-cols-1 lg:grid-cols-4 gap-8">
            <!-- Main content (3 columns) -->
            <div class="lg:col-span-3 space-y-8">
              <!-- Generated content body -->
              <div class="bg-white/[0.03] rounded-lg border border-white/5 p-6">
                <div class="flex items-center justify-between mb-4">
                  <h2 class="text-lg font-semibold text-white">Content</h2>
                  <div :if={@content.metadata} class="flex items-center gap-3 text-xs text-gray-500">
                    <span>{@content.metadata[:word_count] || 0} words</span>
                    <span>{@content.metadata[:section_count] || 0} sections</span>
                    <span :if={@content.metadata[:generation_time_ms]}>
                      {@content.metadata[:generation_time_ms]}ms
                    </span>
                    <span :if={@content.metadata[:cache_hit]} class="text-green-500">cached</span>
                  </div>
                </div>
                <.prose_content size={:sm}>
                  {MarkdownRenderer.render(@content.content, theme: :dark)}
                </.prose_content>
              </div>
              
    <!-- Examples section -->
              <div :if={@examples && @examples.examples != []} class="bg-white/[0.03] rounded-lg border border-white/5 p-6">
                <h2 class="text-lg font-semibold text-white mb-4">
                  Examples
                  <span class="text-sm font-normal text-gray-500 ml-2">
                    ({@examples.total_examples} at {@examples.complexity_level} level)
                  </span>
                </h2>
                <div class="space-y-6">
                  <div :for={example <- @examples.examples} class="border-b border-white/5 pb-4 last:border-0 last:pb-0">
                    <h3 class="text-sm font-medium text-blue-400 mb-2">{example.title}</h3>
                    <pre class="bg-gray-900 rounded-lg p-4 text-sm text-green-400 font-mono overflow-x-auto mb-2"><%= example.code %></pre>
                    <p class="text-sm text-gray-400">{example.explanation}</p>
                  </div>
                </div>
              </div>
            </div>
            
    <!-- Sidebar (1 column) -->
            <div class="space-y-6">
              <!-- Learning objectives -->
              <div class="bg-white/[0.03] rounded-lg border border-white/5 p-5">
                <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                  Learning Objectives
                </h3>
                <ul class="space-y-2">
                  <li :for={objective <- @objectives} class="flex items-start gap-2 text-sm text-gray-300">
                    <span class="text-green-500 mt-0.5 flex-shrink-0">&#10003;</span>
                    <span>{objective}</span>
                  </li>
                </ul>
              </div>
              
    <!-- Target info -->
              <div class="bg-white/[0.03] rounded-lg border border-white/5 p-5">
                <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                  Target Info
                </h3>
                <dl class="space-y-2 text-sm">
                  <div class="flex justify-between">
                    <dt class="text-gray-500">Type</dt>
                    <dd class="text-gray-300">{humanize_type(@type)}</dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-gray-500">Slug</dt>
                    <dd class="text-gray-300">{@slug}</dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-gray-500">Level</dt>
                    <dd class="text-gray-300">{@user_level}</dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-gray-500">Format</dt>
                    <dd class="text-gray-300">{humanize_format(@format)}</dd>
                  </div>
                  <div class="flex justify-between">
                    <dt class="text-gray-500">Mode</dt>
                    <dd class="text-gray-300">{@target.mode}</dd>
                  </div>
                </dl>
              </div>
              
    <!-- Quick links -->
              <div class="bg-white/[0.03] rounded-lg border border-white/5 p-5">
                <h3 class="text-sm font-semibold text-white uppercase tracking-wider mb-3">
                  Quick Links
                </h3>
                <ul class="space-y-2 text-sm">
                  <li>
                    <.link navigate={~p"/hub/academy"} class="text-blue-400 hover:text-blue-300 transition-colors">
                      Academy Dashboard
                    </.link>
                  </li>
                  <li>
                    <.link navigate={~p"/hub/academy/cases"} class="text-blue-400 hover:text-blue-300 transition-colors">
                      All Cases
                    </.link>
                  </li>
                  <li>
                    <.link
                      navigate={~p"/learn/#{@type_str}/#{@slug}"}
                      class="text-blue-400 hover:text-blue-300 transition-colors"
                    >
                      Open in Learn Drawer
                    </.link>
                  </li>
                </ul>
              </div>
            </div>
          </div>
        </div>
      </div>
    </.page_chrome>
    """
  end

  # -- Private Helpers --

  defp parse_level(str) when str in ["beginner", "intermediate", "advanced"] do
    {:ok, String.to_existing_atom(str)}
  end

  defp parse_level(_), do: :error

  defp parse_format(str) when str in ["tutorial", "reference", "interactive", "quick_start"] do
    {:ok, String.to_existing_atom(str)}
  end

  defp parse_format(_), do: :error

  defp humanize(slug) do
    slug
    |> String.replace(~r/[-_]/, " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp humanize_type(type) do
    type
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp humanize_format(format) do
    format
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map_join(" ", &String.capitalize/1)
  end
end
