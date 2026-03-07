defmodule PrismaticWeb.Components.AcademyTopicHoverComponent do
  @moduledoc """
  Academy Topic Hover Card Component for real-time Academy topic information.

  Connects to real Academy backend systems using PrismaticAcademy.TopicRegistry
  and provides hover cards with actual Academy topic data. Uses shared utilities
  for performance and caching.

  ## Features

  - Real Academy data via TopicRegistry ETS lookup
  - Sub-millisecond response times using HierarchicalCache
  - Bulk operations for multiple topic lookups
  - Markdown content rendering with caching
  - Cross-system interconnection display

  ## Usage

      <%= render_academy_topic_hover("osint-signal-synthesis") %>
      <%= render_bulk_academy_topic_hovers(["osint-signal-synthesis", "advanced-threat-hunting"]) %>

  ## Real Backend Integration

  - PrismaticAcademy.TopicRegistry for topic data (ETS-backed)
  - HierarchicalCache for 3-level caching (ETS→Cachex→external)
  - BulkOperations for concurrent multi-topic processing
  - MarkdownRenderer for cached content rendering
  """

  use Phoenix.Component

  import Phoenix.HTML

  alias Phoenix.LiveView.Rendered
  alias PrismaticAcademy.TopicRegistry
  alias PrismaticWeb.Bulk.Operations
  alias PrismaticWeb.Cache.HierarchicalCache
  alias PrismaticWeb.Content.MarkdownRenderer

  @doc """
  Renders a hover card for a single Academy topic.

  ## Parameters

  - `topic_slug` - Academy topic slug (e.g., "osint-signal-synthesis")
  - `opts` - Options map with:
    - `:theme` - :light or :dark (default: :dark)
    - `:size` - :small, :medium, :large (default: :medium)
    - `:show_interconnections` - boolean (default: false)
    - `:cache_ttl` - cache TTL in seconds (default: 3600)

  ## Examples

      <%= render_academy_topic_hover("osint-signal-synthesis") %>
      <%= render_academy_topic_hover("advanced-threat-hunting", theme: :light, size: :large) %>
  """
  @spec render_academy_topic_hover(String.t(), map()) :: Rendered.t()
  def render_academy_topic_hover(topic_slug, opts \\ %{}) do
    theme = Map.get(opts, :theme, :dark)
    size = Map.get(opts, :size, :medium)
    show_interconnections = Map.get(opts, :show_interconnections, false)

    case get_academy_topic_hover_data(topic_slug, opts) do
      {:ok, topic_data} ->
        render_hover_card(topic_data, theme, size, show_interconnections)

      {:error, :not_found} ->
        render_error_card(topic_slug, "Academy topic not found", theme)

      {:error, reason} ->
        render_error_card(topic_slug, "Error: #{inspect(reason)}", theme)
    end
  end

  @doc """
  Renders hover cards for multiple Academy topics in a grid layout.

  Uses bulk operations for optimal performance when rendering multiple hover cards.

  ## Parameters

  - `topic_slugs` - List of Academy topic slugs
  - `opts` - Options map with same options as single hover + :grid_cols

  ## Examples

      <%= render_bulk_academy_topic_hovers(["osint-signal-synthesis", "advanced-threat-hunting"]) %>
  """
  @spec render_bulk_academy_topic_hovers([String.t()], map()) :: Rendered.t()
  def render_bulk_academy_topic_hovers(topic_slugs, opts \\ %{}) when is_list(topic_slugs) do
    grid_cols = Map.get(opts, :grid_cols, 2)
    theme = Map.get(opts, :theme, :dark)

    # Use bulk operations for concurrent data fetching
    topic_results = get_bulk_academy_topic_hover_data(topic_slugs, opts)

    assigns = %{
      topic_results: topic_results,
      grid_cols: grid_cols,
      theme: theme,
      opts: opts
    }

    ~H"""
    <div class={[
      "grid gap-4",
      grid_class(@grid_cols)
    ]}>
      <%= for {slug, result} <- @topic_results do %>
        <div class="academy-topic-hover-item">
          <%= case result do %>
            <% {:ok, topic_data} -> %>
              {render_hover_card(
                topic_data,
                @theme,
                Map.get(@opts, :size, :medium),
                Map.get(@opts, :show_interconnections, false)
              )}
            <% {:error, reason} -> %>
              {render_error_card(slug, inspect(reason), @theme)}
          <% end %>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Gets Academy topic hover data from real backend systems.

  Uses HierarchicalCache for optimal performance with 3-level caching.

  ## Returns

  - `{:ok, topic_data}` - Successfully retrieved topic data
  - `{:error, :not_found}` - Topic not found
  - `{:error, reason}` - Other errors
  """
  @spec get_academy_topic_hover_data(String.t(), map()) :: {:ok, map()} | {:error, any()}
  def get_academy_topic_hover_data(topic_slug, opts \\ %{}) when is_binary(topic_slug) do
    cache_ttl = Map.get(opts, :cache_ttl, 3600)

    # Use HierarchicalCache for optimal performance
    "academy_hover"
    |> HierarchicalCache.get_or_compute(
      topic_slug,
      cache_ttl,
      fn ->
        fetch_academy_topic_data(topic_slug)
      end
    )
    |> case do
      {:ok, data} when is_map(data) -> {:ok, data}
      {:error, reason} -> {:error, reason}
      data when is_map(data) -> {:ok, data}
      _ -> {:error, :invalid_data}
    end
  end

  @doc """
  Gets bulk Academy topic hover data using concurrent operations.

  Uses BulkOperations for optimal performance when fetching multiple topics.

  ## Returns

  List of {slug, result} tuples where result is {:ok, data} or {:error, reason}
  """
  @spec get_bulk_academy_topic_hover_data([String.t()], map()) ::
          [{String.t(), {:ok, map()} | {:error, any()}}]
  def get_bulk_academy_topic_hover_data(topic_slugs, opts \\ %{}) when is_list(topic_slugs) do
    # Use BulkOperations for concurrent processing
    topic_slugs
    |> Operations.process_concurrent(
      fn slug -> {slug, get_academy_topic_hover_data(slug, opts)} end,
      max_concurrency: 10,
      timeout: 5_000
    )
    |> Enum.map(fn
      {:ok, result} -> result
      {:error, _} -> {nil, {:error, :processing_failed}}
    end)
    |> Enum.reject(fn {slug, _} -> is_nil(slug) end)
  end

  @doc """
  Preload Academy topic hover cards into cache.

  Uses bulk operations to proactively cache commonly accessed Academy topics.
  """
  @spec preload_academy_topic_hovers([String.t()], map()) :: :ok
  def preload_academy_topic_hovers(topic_slugs, opts \\ %{}) when is_list(topic_slugs) do
    cache_ttl = Map.get(opts, :cache_ttl, 3600)

    Operations.preload_bulk(
      "academy_hover",
      topic_slugs,
      fn batch_slugs ->
        Enum.map(batch_slugs, &fetch_academy_topic_data/1)
      end,
      cache_ttl: cache_ttl,
      max_concurrency: 20
    )
  end

  # ---------------------------------------------------------------------------
  # Private: Real backend data fetching
  # ---------------------------------------------------------------------------

  # Fetches Academy topic data from real TopicRegistry backend
  @spec fetch_academy_topic_data(String.t()) :: {:ok, map()} | {:error, any()}
  defp fetch_academy_topic_data(topic_slug) when is_binary(topic_slug) do
    case TopicRegistry.get_topic(topic_slug) do
      {:ok, {module, config}} ->
        # Get additional topic data
        content = get_topic_content(module, config)
        interconnections = get_topic_interconnections(topic_slug)
        related_topics = get_related_topics(topic_slug)

        # Render markdown content if present
        rendered_description =
          case Map.get(config, :description, "") do
            "" -> ""
            desc -> render_topic_description(desc)
          end

        topic_data = %{
          slug: topic_slug,
          title: config.title,
          description: config.description,
          rendered_description: rendered_description,
          category: config.category,
          difficulty: config.difficulty,
          estimated_duration: config.estimated_duration,
          lab_type: Map.get(config, :lab_type, "unknown"),
          learning_objectives: Map.get(config, :learning_objectives, []),
          content_sections: Map.get(config, :content_sections, []),
          interconnections: interconnections,
          related_topics: related_topics,
          content_preview: content,
          module: module
        }

        {:ok, topic_data}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      {:error, {:exception, Exception.message(error)}}
  end

  # Gets topic content from the real topic module
  @spec get_topic_content(module(), map()) :: String.t()
  defp get_topic_content(module, _config) do
    case apply(module, :get_content, []) do
      content when is_map(content) ->
        # Extract preview from content sections
        content
        |> Map.values()
        |> Enum.take(1)
        |> Enum.map_join(" ", &to_string/1)
        |> String.slice(0, 200)
        |> Kernel.<>("...")

      content when is_binary(content) ->
        String.slice(content, 0, 200) <> "..."

      _ ->
        "Content preview unavailable"
    end
  rescue
    _ -> "Content preview unavailable"
  end

  # Gets real topic interconnections via TopicRegistry
  @spec get_topic_interconnections(String.t()) :: map()
  defp get_topic_interconnections(topic_slug) do
    case TopicRegistry.get_interconnections(topic_slug) do
      {:ok, interconnections} ->
        interconnections
        |> Enum.group_by(fn {_from, type, _to} -> type end)
        |> Map.new(fn {type, connections} ->
          items = Enum.map(connections, fn {_from, _type, to} -> to end)
          {type, items}
        end)

      {:error, _} ->
        %{}
    end
  end

  # Gets related topics from real TopicRegistry
  @spec get_related_topics(String.t()) :: [map()]
  defp get_related_topics(topic_slug) do
    case TopicRegistry.get_related_topics(topic_slug, 3) do
      {:ok, related_topics} ->
        Enum.map(related_topics, fn {_module, config} ->
          %{
            slug: config.slug,
            title: config.title,
            category: config.category,
            difficulty: config.difficulty
          }
        end)

      {:error, _} ->
        []
    end
  end

  # Renders topic description using MarkdownRenderer
  @spec render_topic_description(String.t()) :: Phoenix.HTML.safe()
  defp render_topic_description(description) when is_binary(description) and description != "" do
    MarkdownRenderer.render(description,
      theme: :dark,
      cache_ttl: 3600,
      anchor_links: false
    )
  rescue
    _ -> raw(description)
  end

  defp render_topic_description(_), do: raw("")

  # ---------------------------------------------------------------------------
  # Private: Component rendering
  # ---------------------------------------------------------------------------

  # Renders the main hover card component
  @spec render_hover_card(map(), atom(), atom(), boolean()) :: Rendered.t()
  defp render_hover_card(topic_data, theme, size, show_interconnections) do
    assigns = %{
      topic: topic_data,
      theme: theme,
      size: size,
      show_interconnections: show_interconnections
    }

    ~H"""
    <div class={[
      "academy-topic-hover-card",
      "p-4 rounded-lg border shadow-lg transition-all",
      theme_classes(@theme),
      size_classes(@size)
    ]}>
      <!-- Header with category and difficulty -->
      <div class="flex items-center justify-between mb-3">
        <div class="flex items-center gap-2">
          <span class={[
            "px-2 py-1 text-xs font-medium rounded-full",
            category_badge_classes(@topic.category, @theme)
          ]}>
            {humanize(@topic.category)}
          </span>
          <span class={[
            "px-2 py-1 text-xs font-medium rounded-full",
            difficulty_badge_classes(@topic.difficulty, @theme)
          ]}>
            {humanize(@topic.difficulty)}
          </span>
        </div>
        <div class={["text-xs", duration_classes(@theme)]}>
          {@topic.estimated_duration} min
        </div>
      </div>
      
    <!-- Title -->
      <h3 class={["font-semibold mb-2", title_classes(@theme, @size)]}>
        {@topic.title}
      </h3>
      
    <!-- Description -->
      <div class={["text-sm mb-3", description_classes(@theme)]}>
        <%= if @topic.rendered_description != "" do %>
          {@topic.rendered_description}
        <% else %>
          {@topic.description}
        <% end %>
      </div>
      
    <!-- Content preview -->
      <%= if @topic.content_preview && @topic.content_preview != "" do %>
        <div class={["text-xs p-2 rounded border mb-3", preview_classes(@theme)]}>
          {@topic.content_preview}
        </div>
      <% end %>
      
    <!-- Learning objectives -->
      <%= if length(@topic.learning_objectives) > 0 do %>
        <div class="mb-3">
          <div class={["text-xs font-medium mb-1", label_classes(@theme)]}>
            Learning Objectives:
          </div>
          <ul class={["text-xs list-disc list-inside space-y-1", list_classes(@theme)]}>
            <%= for objective <- Enum.take(@topic.learning_objectives, 3) do %>
              <li>{objective}</li>
            <% end %>
          </ul>
        </div>
      <% end %>
      
    <!-- Interconnections -->
      <%= if @show_interconnections && map_size(@topic.interconnections) > 0 do %>
        <div class="mb-3">
          <div class={["text-xs font-medium mb-2", label_classes(@theme)]}>
            Interconnections:
          </div>
          <div class="flex flex-wrap gap-1">
            <%= for {type, items} <- @topic.interconnections do %>
              <%= if length(items) > 0 do %>
                <span class={[
                  "px-2 py-1 text-xs rounded-full",
                  interconnection_classes(type, @theme)
                ]}>
                  {humanize(type)}: {length(items)}
                </span>
              <% end %>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Related topics -->
      <%= if length(@topic.related_topics) > 0 do %>
        <div class="mb-3">
          <div class={["text-xs font-medium mb-1", label_classes(@theme)]}>
            Related Topics:
          </div>
          <div class="flex flex-wrap gap-1">
            <%= for related <- Enum.take(@topic.related_topics, 3) do %>
              <span class={[
                "px-2 py-1 text-xs rounded border",
                related_topic_classes(@theme)
              ]}>
                {related.title}
              </span>
            <% end %>
          </div>
        </div>
      <% end %>
      
    <!-- Footer with lab type -->
      <div class="flex items-center justify-between pt-2 border-t border-opacity-20">
        <div class={["text-xs", footer_classes(@theme)]}>
          Lab Type: <span class="font-medium">{humanize(@topic.lab_type)}</span>
        </div>
        <div class={["text-xs", footer_classes(@theme)]}>
          Module: {module_short_name(@topic.module)}
        </div>
      </div>
    </div>
    """
  end

  # Renders error card for failed topic lookups
  @spec render_error_card(String.t(), String.t(), atom()) :: Rendered.t()
  defp render_error_card(topic_slug, error_message, theme) do
    assigns = %{
      slug: topic_slug,
      error: error_message,
      theme: theme
    }

    ~H"""
    <div class={[
      "academy-topic-hover-error",
      "p-4 rounded-lg border border-red-500 bg-red-50 dark:bg-red-900/20"
    ]}>
      <div class="flex items-center gap-2 mb-2">
        <span class="text-red-500">⚠️</span>
        <span class="font-medium text-red-700 dark:text-red-300">
          Academy Topic Error
        </span>
      </div>
      <div class="text-sm text-red-600 dark:text-red-400 mb-1">
        Slug: <code>{@slug}</code>
      </div>
      <div class="text-xs text-red-500">
        {@error}
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private: CSS class generators
  # ---------------------------------------------------------------------------

  defp grid_class(2), do: "grid-cols-1 md:grid-cols-2"
  defp grid_class(3), do: "grid-cols-1 md:grid-cols-2 lg:grid-cols-3"
  defp grid_class(4), do: "grid-cols-1 md:grid-cols-2 lg:grid-cols-4"
  defp grid_class(_), do: "grid-cols-1"

  defp theme_classes(:light) do
    "bg-white border-gray-200 text-gray-900"
  end

  defp theme_classes(_) do
    "bg-gray-800 border-gray-600 text-gray-100"
  end

  defp size_classes(:small), do: "text-sm max-w-xs"
  defp size_classes(:large), do: "text-base max-w-lg"
  defp size_classes(_), do: "text-sm max-w-md"

  defp category_badge_classes(:osint, :light), do: "bg-blue-100 text-blue-800"
  defp category_badge_classes(:osint, _), do: "bg-blue-900/50 text-blue-300"
  defp category_badge_classes(:security, :light), do: "bg-red-100 text-red-800"
  defp category_badge_classes(:security, _), do: "bg-red-900/50 text-red-300"
  defp category_badge_classes(:ai, :light), do: "bg-purple-100 text-purple-800"
  defp category_badge_classes(:ai, _), do: "bg-purple-900/50 text-purple-300"
  defp category_badge_classes(_, :light), do: "bg-gray-100 text-gray-800"
  defp category_badge_classes(_, _), do: "bg-gray-700 text-gray-300"

  defp difficulty_badge_classes(:beginner, :light), do: "bg-green-100 text-green-800"
  defp difficulty_badge_classes(:beginner, _), do: "bg-green-900/50 text-green-300"
  defp difficulty_badge_classes(:intermediate, :light), do: "bg-yellow-100 text-yellow-800"
  defp difficulty_badge_classes(:intermediate, _), do: "bg-yellow-900/50 text-yellow-300"
  defp difficulty_badge_classes(:advanced, :light), do: "bg-orange-100 text-orange-800"
  defp difficulty_badge_classes(:advanced, _), do: "bg-orange-900/50 text-orange-300"

  defp duration_classes(:light), do: "text-gray-600"
  defp duration_classes(_), do: "text-gray-400"

  defp title_classes(:light, :large), do: "text-gray-900 text-lg"
  defp title_classes(:light, _), do: "text-gray-900 text-base"
  defp title_classes(_, :large), do: "text-gray-100 text-lg"
  defp title_classes(_, _), do: "text-gray-100 text-base"

  defp description_classes(:light), do: "text-gray-700"
  defp description_classes(_), do: "text-gray-300"

  defp preview_classes(:light), do: "bg-gray-50 border-gray-200 text-gray-600"
  defp preview_classes(_), do: "bg-gray-900/50 border-gray-700 text-gray-400"

  defp label_classes(:light), do: "text-gray-700"
  defp label_classes(_), do: "text-gray-300"

  defp list_classes(:light), do: "text-gray-600"
  defp list_classes(_), do: "text-gray-400"

  defp interconnection_classes(:labs, :light), do: "bg-indigo-100 text-indigo-800"
  defp interconnection_classes(:labs, _), do: "bg-indigo-900/50 text-indigo-300"
  defp interconnection_classes(:glossary, :light), do: "bg-teal-100 text-teal-800"
  defp interconnection_classes(:glossary, _), do: "bg-teal-900/50 text-teal-300"
  defp interconnection_classes(_, :light), do: "bg-gray-100 text-gray-700"
  defp interconnection_classes(_, _), do: "bg-gray-700 text-gray-300"

  defp related_topic_classes(:light), do: "border-gray-300 text-gray-700 hover:bg-gray-50"
  defp related_topic_classes(_), do: "border-gray-600 text-gray-300 hover:bg-gray-700"

  defp footer_classes(:light), do: "text-gray-500"
  defp footer_classes(_), do: "text-gray-500"

  # Utility functions
  defp humanize(atom) when is_atom(atom), do: humanize(Atom.to_string(atom))

  defp humanize(string) when is_binary(string) do
    string
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp module_short_name(module) when is_atom(module) do
    module
    |> Atom.to_string()
    |> String.split(".")
    |> List.last()
  end
end
