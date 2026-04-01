defmodule PrismaticWeb.Skills.DashboardLive do
  @moduledoc """
  Skills Dashboard LiveView - Main entry point for the Skills Ecosystem UI.

  Provides overview of all skills with filtering, search, and execution capabilities.
  Features real-time analytics, usage statistics, and interactive skill management.
  """

  use PrismaticWeb, :live_view

  alias PrismaticWeb.Skills.SkillParser
  alias PrismaticWeb.Skills.SkillRegistry

  ## LiveView Lifecycle

  def mount(_params, _session, socket) do
    # Subscribe to skill events for real-time updates
    Phoenix.PubSub.subscribe(PrismaticPlatform.PubSub, "skills:updates")

    # Load initial data
    skills = load_skills_data()
    categories = SkillRegistry.list_categories()
    statistics = SkillRegistry.get_statistics()

    socket =
      socket
      |> assign_form_defaults()
      |> assign(
        skills: skills,
        filtered_skills: skills,
        categories: categories,
        statistics: statistics,
        view_mode: :grid,
        loading: false,
        search_query: "",
        selected_category: :all,
        selected_authority: :all,
        sort_by: :usage_frequency,
        sort_order: :desc,
        page_title: "Skills Dashboard",
        execution_status: %{}
      )

    {:ok, socket}
  end

  def handle_params(params, _url, socket) do
    # Handle URL parameters for deep linking
    socket =
      socket
      |> apply_url_filters(params)
      |> filter_skills()

    {:noreply, socket}
  end

  ## Event Handlers

  def handle_event("search_skills", %{"search" => query}, socket) do
    socket =
      socket
      |> assign(search_query: query)
      |> filter_skills()

    # Update URL without navigation
    push_patch_params = build_filter_params(socket)
    {:noreply, push_patch(socket, to: ~p"/skills?#{push_patch_params}")}
  end

  def handle_event("filter_category", %{"category" => category}, socket) do
    category_atom = if category == "all", do: :all, else: String.to_existing_atom(category)

    socket =
      socket
      |> assign(selected_category: category_atom)
      |> filter_skills()

    push_patch_params = build_filter_params(socket)
    {:noreply, push_patch(socket, to: ~p"/skills?#{push_patch_params}")}
  end

  def handle_event("filter_authority", %{"authority" => authority}, socket) do
    authority_atom = if authority == "all", do: :all, else: String.to_existing_atom(authority)

    socket =
      socket
      |> assign(selected_authority: authority_atom)
      |> filter_skills()

    push_patch_params = build_filter_params(socket)
    {:noreply, push_patch(socket, to: ~p"/skills?#{push_patch_params}")}
  end

  def handle_event("change_view_mode", %{"mode" => mode}, socket) do
    view_mode = String.to_existing_atom(mode)
    {:noreply, assign(socket, view_mode: view_mode)}
  end

  def handle_event("change_sort", %{"sort_by" => sort_by, "sort_order" => sort_order}, socket) do
    socket =
      socket
      |> assign(sort_by: String.to_existing_atom(sort_by))
      |> assign(sort_order: String.to_existing_atom(sort_order))
      |> filter_skills()

    {:noreply, socket}
  end

  def handle_event("execute_skill", %{"skill" => skill_slug}, socket) do
    case SkillRegistry.get_skill(skill_slug) do
      {:ok, _skill} ->
        # Redirect to skill execution page
        {:noreply, push_navigate(socket, to: ~p"/skills/#{skill_slug}/execute")}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Skill not found: #{skill_slug}")}
    end
  end

  def handle_event("refresh_skills", _params, socket) do
    # Refresh skills data from files
    skills = load_skills_data()
    statistics = SkillRegistry.get_statistics()

    socket =
      socket
      |> assign(skills: skills, statistics: statistics)
      |> filter_skills()
      |> put_flash(:info, "Skills refreshed successfully")

    {:noreply, socket}
  end

  ## PubSub Event Handlers

  def handle_info({:skill_executed, skill_slug, result}, socket) do
    execution_status = Map.put(socket.assigns.execution_status, skill_slug, result)
    {:noreply, assign(socket, execution_status: execution_status)}
  end

  def handle_info({:skills_updated}, socket) do
    # Reload skills when registry is updated
    skills = load_skills_data()
    statistics = SkillRegistry.get_statistics()

    socket =
      socket
      |> assign(skills: skills, statistics: statistics)
      |> filter_skills()

    {:noreply, socket}
  end

  ## Function Components

  attr :skill, :map, required: true

  def skill_card(assigns) do
    ~H"""
    <div class="skill-card bg-gray-900 border border-gray-800 rounded-xl p-6 hover:border-indigo-500 transition-all duration-300 transform hover:-translate-y-1">
      <div class="flex items-center justify-between mb-4">
        <.authority_badge level={@skill.authority_level} />
        <.category_badge category={@skill.category} />
      </div>
      <div class="mb-4">
        <h3 class="text-xl font-bold text-white mb-2 truncate" title={@skill.name}>
          {@skill.name}
        </h3>
        <p class="text-gray-400 text-sm leading-relaxed line-clamp-3">
          {@skill.description}
        </p>
      </div>
      <div class="mb-4">
        <div class="flex items-center justify-between text-xs text-gray-500 mb-1">
          <span>Usage Frequency</span>
          <span>{Float.round(@skill.usage_frequency * 100, 1)}%</span>
        </div>
        <div class="w-full bg-gray-800 rounded-full h-2">
          <div
            class="bg-gradient-to-r from-indigo-500 to-purple-500 h-2 rounded-full"
            style={"width: #{@skill.usage_frequency * 100}%"}
          >
          </div>
        </div>
      </div>
      <div class="flex items-center justify-between">
        <.link
          href="#"
          title={"Skill details: #{@skill.slug} (route pending)"}
          class="text-indigo-400 hover:text-indigo-300 text-sm font-medium"
        >
          View Details →
        </.link>
        <button class="btn-primary text-sm" phx-click="execute_skill" phx-value-skill={@skill.slug}>
          Execute
        </button>
      </div>
    </div>
    """
  end

  attr :skill, :map, required: true

  def skill_list_item(assigns) do
    ~H"""
    <div class="bg-gray-900 border border-gray-800 rounded-lg p-4 hover:border-indigo-500 transition-colors">
      <div class="flex items-center justify-between">
        <div class="flex-1">
          <div class="flex items-center space-x-3">
            <h3 class="text-lg font-semibold text-white">{@skill.name}</h3>
            <.authority_badge level={@skill.authority_level} />
            <.category_badge category={@skill.category} />
          </div>
          <p class="text-gray-400 text-sm mt-1">{@skill.description}</p>
          <div class="flex items-center space-x-4 mt-2 text-xs text-gray-500">
            <span>Usage: {Float.round(@skill.usage_frequency * 100, 1)}%</span>
            <span>•</span>
            <span>Slug: {@skill.slug}</span>
          </div>
        </div>
        <div class="flex items-center space-x-3">
          <.link href="#" title={"Skill details: #{@skill.slug} (route pending)"} class="btn-secondary text-sm">
            Details
          </.link>
          <button class="btn-primary text-sm" phx-click="execute_skill" phx-value-skill={@skill.slug}>
            Execute
          </button>
        </div>
      </div>
    </div>
    """
  end

  attr :level, :atom, required: true

  def authority_badge(assigns) do
    ~H"""
    <span class={["px-3 py-1 rounded-full text-xs font-semibold border", authority_classes(@level)]}>
      {authority_text(@level)}
    </span>
    """
  end

  attr :category, :atom, required: true

  def category_badge(assigns) do
    ~H"""
    <span class={["px-2 py-1 rounded text-xs font-medium border", category_classes(@category)]}>
      {category_text(@category)}
    </span>
    """
  end

  defp authority_classes(:cosmic), do: "bg-purple-900/50 text-purple-300 border-purple-700"
  defp authority_classes(:enterprise), do: "bg-blue-900/50 text-blue-300 border-blue-700"
  defp authority_classes(:technical), do: "bg-green-900/50 text-green-300 border-green-700"
  defp authority_classes(_), do: "bg-gray-900/50 text-gray-300 border-gray-700"

  defp authority_text(:cosmic), do: "Cosmic"
  defp authority_text(:enterprise), do: "Enterprise"
  defp authority_text(:technical), do: "Technical"
  defp authority_text(:foundation), do: "Foundation"
  defp authority_text(level), do: level |> to_string() |> String.capitalize()

  defp category_classes(:core), do: "bg-indigo-900/50 text-indigo-300 border-indigo-700"
  defp category_classes(:specialized), do: "bg-amber-900/50 text-amber-300 border-amber-700"
  defp category_classes(_), do: "bg-gray-900/50 text-gray-300 border-gray-700"

  defp category_text(:core), do: "Core"
  defp category_text(:specialized), do: "Specialized"
  defp category_text(:foundation), do: "Foundation"
  defp category_text(category), do: category |> to_string() |> String.capitalize()

  ## Private Functions

  defp assign_form_defaults(socket) do
    assign(socket, [])
  end

  defp load_skills_data do
    # Load skills from both registry and markdown files
    registry_skills = SkillRegistry.list_skills()

    if Enum.empty?(registry_skills) do
      # Fallback to file parsing if registry is empty
      SkillParser.parse_all_skills()
    else
      registry_skills
    end
  end

  defp apply_url_filters(socket, params) do
    socket
    |> assign(search_query: Map.get(params, "search", ""))
    |> assign(selected_category: parse_category_param(Map.get(params, "category", "all")))
    |> assign(selected_authority: parse_authority_param(Map.get(params, "authority", "all")))
    |> assign(sort_by: parse_sort_param(Map.get(params, "sort_by", "usage_frequency")))
    |> assign(sort_order: parse_sort_order_param(Map.get(params, "sort_order", "desc")))
  end

  defp filter_skills(socket) do
    %{
      skills: skills,
      search_query: search_query,
      selected_category: selected_category,
      selected_authority: selected_authority,
      sort_by: sort_by,
      sort_order: sort_order
    } = socket.assigns

    filters = %{}
    filters = if selected_category == :all, do: filters, else: Map.put(filters, :category, selected_category)
    filters = if selected_authority == :all, do: filters, else: Map.put(filters, :authority_level, selected_authority)
    filters = if search_query == "", do: filters, else: Map.put(filters, :search, search_query)
    filters = Map.merge(filters, %{sort_by: sort_by, sort_order: sort_order})

    filtered_skills =
      case skills do
        [] ->
          # Use registry if skills list is empty
          SkillRegistry.list_skills(filters)

        skills_list ->
          # Apply filters manually for file-based skills
          skills_list
          |> filter_skills_by_category(selected_category)
          |> filter_skills_by_authority(selected_authority)
          |> filter_skills_by_search(search_query)
          |> sort_skills(sort_by, sort_order)
      end

    assign(socket, filtered_skills: filtered_skills)
  end

  defp filter_skills_by_category(skills, :all), do: skills

  defp filter_skills_by_category(skills, category) do
    Enum.filter(skills, &(&1.category == category))
  end

  defp filter_skills_by_authority(skills, :all), do: skills

  defp filter_skills_by_authority(skills, authority) do
    Enum.filter(skills, &(&1.authority_level == authority))
  end

  defp filter_skills_by_search(skills, ""), do: skills

  defp filter_skills_by_search(skills, query) do
    query_lower = String.downcase(query)

    Enum.filter(skills, fn skill ->
      String.contains?(String.downcase(skill.name), query_lower) or
        String.contains?(String.downcase(skill.description), query_lower) or
        String.contains?(skill.slug, query_lower)
    end)
  end

  defp sort_skills(skills, sort_by, sort_order) do
    sorted = Enum.sort_by(skills, &Map.get(&1, sort_by))

    case sort_order do
      :desc -> Enum.reverse(sorted)
      :asc -> sorted
    end
  end

  defp build_filter_params(socket) do
    %{
      "search" => socket.assigns.search_query,
      "category" => to_string(socket.assigns.selected_category),
      "authority" => to_string(socket.assigns.selected_authority),
      "sort_by" => to_string(socket.assigns.sort_by),
      "sort_order" => to_string(socket.assigns.sort_order)
    }
    |> Enum.reject(fn {_key, value} -> value in ["", "all"] end)
    |> Map.new()
  end

  defp parse_category_param("all"), do: :all

  defp parse_category_param(param) when param in ["core", "specialized", "foundation"] do
    String.to_existing_atom(param)
  end

  defp parse_category_param(_), do: :all

  defp parse_authority_param("all"), do: :all

  defp parse_authority_param(param) when param in ["cosmic", "enterprise", "technical", "foundation"] do
    String.to_existing_atom(param)
  end

  defp parse_authority_param(_), do: :all

  defp parse_sort_param(param) when param in ["name", "usage_frequency", "category"] do
    String.to_existing_atom(param)
  end

  defp parse_sort_param(_), do: :usage_frequency

  defp parse_sort_order_param(param) when param in ["asc", "desc"] do
    String.to_existing_atom(param)
  end

  defp parse_sort_order_param(_), do: :desc
end
