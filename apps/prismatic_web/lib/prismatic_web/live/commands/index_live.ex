defmodule PrismaticWeb.Commands.IndexLive do
  @moduledoc """
  Commands Registry LiveView - Interactive command browser with advanced filtering and execution.

  Provides comprehensive access to all 216+ AIAD commands across 14 domains:
  - Search by name, description, or domain
  - Filter by domain categories (Intelligence, Security, Quality, etc.)
  - Advanced table view with sorting and pagination
  - Command execution examples and documentation
  - Agent cross-references and related commands

  Path: /commands
  """

  use PrismaticWeb, :live_view

  require Logger

  @type command :: %{
          name: String.t(),
          description: String.t(),
          domain: String.t(),
          category: String.t(),
          agent: String.t(),
          parameters: list(String.t()),
          examples: list(String.t()),
          complexity: String.t(),
          popularity: integer(),
          last_modified: String.t()
        }

  @type view_mode :: :grid | :table

  # Command domains with improved categorization
  @domains %{
    "development" => %{name: "Development", color: "blue", icon: "code-bracket"},
    "intelligence" => %{name: "Intelligence", color: "purple", icon: "magnifying-glass"},
    "security" => %{name: "Security", color: "red", icon: "shield-check"},
    "quality" => %{name: "Quality", color: "green", icon: "check-badge"},
    "orchestration" => %{name: "Orchestration", color: "yellow", icon: "command-line"},
    "automation" => %{name: "Automation", color: "indigo", icon: "cog-8-tooth"},
    "analysis" => %{name: "Analysis", color: "cyan", icon: "chart-bar"},
    "deployment" => %{name: "Deployment", color: "orange", icon: "rocket-launch"},
    "evolution" => %{name: "Evolution", color: "pink", icon: "arrow-path"},
    "monitoring" => %{name: "Monitoring", color: "emerald", icon: "eye"},
    "collaboration" => %{name: "Collaboration", color: "violet", icon: "user-group"},
    "investigation" => %{name: "Investigation", color: "amber", icon: "document-magnifying-glass"},
    "compliance" => %{name: "Compliance", color: "teal", icon: "clipboard-document-check"},
    "utility" => %{name: "Utility", color: "gray", icon: "wrench-screwdriver"}
  }

  @complexity_levels %{
    "beginner" => %{name: "Beginner", color: "green", weight: 1},
    "intermediate" => %{name: "Intermediate", color: "yellow", weight: 2},
    "advanced" => %{name: "Advanced", color: "orange", weight: 3},
    "expert" => %{name: "Expert", color: "red", weight: 4}
  }

  @impl true
  def mount(_params, _session, socket) do
    if connected?(socket), do: send(self(), :load_commands)

    socket =
      socket
      |> assign(:page_title, "Command Registry")
      |> assign(:commands, [])
      |> assign(:filtered_commands, [])
      |> assign(:search_query, "")
      |> assign(:selected_domain, nil)
      |> assign(:selected_complexity, nil)
      |> assign(:view_mode, :grid)
      |> assign(:sort_by, :name)
      |> assign(:sort_order, :asc)
      |> assign(:loading, true)
      |> assign(:domains, Map.keys(@domains))
      |> assign(:page, 1)
      |> assign(:per_page, 24)
      |> assign(:total_pages, 1)
      |> assign(:selected_command, nil)

    {:ok, socket}
  end

  @impl true
  def handle_info(:load_commands, socket) do
    commands = load_commands_data()

    socket =
      socket
      |> assign(:commands, commands)
      |> assign(:filtered_commands, commands)
      |> assign(:loading, false)
      |> calculate_pagination()

    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"value" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:page, 1)
      |> apply_filters()
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("filter_domain", %{"domain" => ""}, socket) do
    socket =
      socket
      |> assign(:selected_domain, nil)
      |> assign(:page, 1)
      |> apply_filters()
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("filter_domain", %{"domain" => domain}, socket) do
    socket =
      socket
      |> assign(:selected_domain, domain)
      |> assign(:page, 1)
      |> apply_filters()
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("filter_complexity", %{"complexity" => ""}, socket) do
    socket =
      socket
      |> assign(:selected_complexity, nil)
      |> assign(:page, 1)
      |> apply_filters()
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("filter_complexity", %{"complexity" => complexity}, socket) do
    socket =
      socket
      |> assign(:selected_complexity, complexity)
      |> assign(:page, 1)
      |> apply_filters()
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("toggle_view", %{"mode" => mode}, socket) do
    view_mode = String.to_existing_atom(mode)
    {:noreply, assign(socket, :view_mode, view_mode)}
  end

  def handle_event("sort", %{"field" => field}, socket) do
    field_atom = String.to_existing_atom(field)

    {sort_by, sort_order} =
      if socket.assigns.sort_by == field_atom do
        {field_atom, toggle_sort_order(socket.assigns.sort_order)}
      else
        {field_atom, :asc}
      end

    socket =
      socket
      |> assign(:sort_by, sort_by)
      |> assign(:sort_order, sort_order)
      |> apply_filters()
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("page", %{"page" => page_str}, socket) do
    page = String.to_integer(page_str)

    socket =
      socket
      |> assign(:page, page)
      |> calculate_pagination()

    {:noreply, socket}
  end

  def handle_event("select_command", %{"command" => command_name}, socket) do
    command = Enum.find(socket.assigns.commands, &(&1.name == command_name))
    {:noreply, assign(socket, :selected_command, command)}
  end

  def handle_event("execute_command", %{"command" => command_name}, socket) do
    # TODO: Integrate with Skill tool execution
    Logger.info("Executing command: #{command_name}")
    {:noreply, put_flash(socket, :info, "Command execution started: /#{command_name}")}
  end

  # Private functions

  defp apply_filters(socket) do
    filtered =
      socket.assigns.commands
      |> filter_by_search(socket.assigns.search_query)
      |> filter_by_domain(socket.assigns.selected_domain)
      |> filter_by_complexity(socket.assigns.selected_complexity)
      |> sort_commands(socket.assigns.sort_by, socket.assigns.sort_order)

    assign(socket, :filtered_commands, filtered)
  end

  defp filter_by_search(commands, ""), do: commands

  defp filter_by_search(commands, query) do
    query_lower = String.downcase(query)

    Enum.filter(commands, fn command ->
      String.contains?(String.downcase(command.name), query_lower) ||
        String.contains?(String.downcase(command.description), query_lower) ||
        String.contains?(String.downcase(command.agent), query_lower)
    end)
  end

  defp filter_by_domain(commands, nil), do: commands

  defp filter_by_domain(commands, domain) do
    Enum.filter(commands, &(&1.domain == domain))
  end

  defp filter_by_complexity(commands, nil), do: commands

  defp filter_by_complexity(commands, complexity) do
    Enum.filter(commands, &(&1.complexity == complexity))
  end

  defp sort_commands(commands, :name, order) do
    Enum.sort_by(commands, &String.downcase(&1.name), order)
  end

  defp sort_commands(commands, :domain, order) do
    Enum.sort_by(commands, &String.downcase(&1.domain), order)
  end

  defp sort_commands(commands, :complexity, order) do
    weight_map = Map.new(@complexity_levels, fn {k, v} -> {k, v.weight} end)

    Enum.sort_by(
      commands,
      fn command ->
        Map.get(weight_map, command.complexity, 0)
      end,
      order
    )
  end

  defp sort_commands(commands, :popularity, order) do
    Enum.sort_by(commands, & &1.popularity, order)
  end

  defp sort_commands(commands, _field, _order), do: commands

  defp calculate_pagination(socket) do
    total = length(socket.assigns.filtered_commands)
    per_page = socket.assigns.per_page
    total_pages = max(1, ceil(total / per_page))
    current_page = min(socket.assigns.page, total_pages)

    start_index = (current_page - 1) * per_page
    end_index = min(start_index + per_page - 1, total - 1)

    paginated_commands =
      if end_index >= start_index and start_index < total do
        Enum.slice(socket.assigns.filtered_commands, start_index, per_page)
      else
        []
      end

    socket
    |> assign(:total_pages, total_pages)
    |> assign(:page, current_page)
    |> assign(:paginated_commands, paginated_commands)
    |> assign(:showing_start, if(total > 0, do: start_index + 1, else: 0))
    |> assign(:showing_end, if(total > 0, do: min(end_index + 1, total), else: 0))
    |> assign(:total_commands, total)
  end

  defp toggle_sort_order(:asc), do: :desc
  defp toggle_sort_order(:desc), do: :asc

  defp load_commands_data do
    # Static data for now - will integrate with actual command registry API
    expand_mock_commands([
      %{
        name: "orchestrate",
        description: "Supreme orchestration command for complex multi-agent operations",
        domain: "orchestration",
        category: "Strategic Command",
        agent: "archer-supreme",
        parameters: ["--domain", "--agents", "--parallel"],
        examples: ["/orchestrate intelligence-gathering", "/orchestrate quality-gates"],
        complexity: "expert",
        popularity: 95,
        last_modified: "2026-02-23"
      },
      %{
        name: "investigate",
        description: "Comprehensive intelligence investigation with multiple sources",
        domain: "intelligence",
        category: "Intelligence Command",
        agent: "strategic-command",
        parameters: ["target", "--type", "--depth"],
        examples: ["/investigate email@domain.com", "/investigate domain.com --type comprehensive"],
        complexity: "intermediate",
        popularity: 87,
        last_modified: "2026-02-22"
      },
      %{
        name: "fix",
        description: "Automated bug fixing with regression test generation",
        domain: "development",
        category: "Development Command",
        agent: "fix-specialist",
        parameters: ["error_description", "--implement", "--depth"],
        examples: ["/fix 'compilation error'", "/fix 'test failure' --implement auto"],
        complexity: "beginner",
        popularity: 92,
        last_modified: "2026-02-23"
      },
      %{
        name: "security-audit",
        description: "Comprehensive security analysis with OWASP compliance checks",
        domain: "security",
        category: "Security Command",
        agent: "security-specialist",
        parameters: ["--scope", "--standards", "--export"],
        examples: ["/security-audit", "/security-audit --scope web --standards owasp"],
        complexity: "advanced",
        popularity: 78,
        last_modified: "2026-02-21"
      },
      %{
        name: "quality-gates",
        description: "Quality gate validation across all platform domains",
        domain: "quality",
        category: "Quality Command",
        agent: "quality-enforcer",
        parameters: ["--level", "--fix", "--report"],
        examples: ["/quality-gates", "/quality-gates --level strict --fix"],
        complexity: "intermediate",
        popularity: 84,
        last_modified: "2026-02-23"
      }
    ])

    # Add more mock commands to demonstrate filtering/pagination
  end

  defp expand_mock_commands(base_commands) do
    # Expand the base set to demonstrate filtering and pagination
    domains = ["development", "intelligence", "security", "quality", "orchestration", "automation"]
    complexities = ["beginner", "intermediate", "advanced", "expert"]

    for_result =
      for i <- 1..50,
          domain <- Enum.take_random(domains, 1),
          complexity <- Enum.take_random(complexities, 1) do
        %{
          name: "command-#{i}",
          description: "Example #{domain} command for demonstration purposes",
          domain: domain,
          category: "#{String.capitalize(domain)} Command",
          agent: "#{domain}-specialist",
          parameters: ["--example", "--param#{i}"],
          examples: ["/command-#{i} example"],
          complexity: complexity,
          popularity: Enum.random(1..100),
          last_modified: "2026-02-#{1..23 |> Enum.random() |> Integer.to_string() |> String.pad_leading(2, "0")}"
        }
      end

    additional_commands = Enum.uniq_by(for_result, & &1.name)

    base_commands ++ additional_commands
  end

  # Helper functions for templates

  def domain_info(domain) do
    Map.get(@domains, domain, %{name: String.capitalize(domain), color: "gray", icon: "command-line"})
  end

  def complexity_info(complexity) do
    Map.get(@complexity_levels, complexity, %{name: String.capitalize(complexity), color: "gray", weight: 0})
  end

  def domain_badge_class(domain) do
    color = domain_info(domain).color
    "bg-#{color}-500/10 text-#{color}-400 border-#{color}-500/20"
  end

  def complexity_badge_class(complexity) do
    color = complexity_info(complexity).color
    "bg-#{color}-500/10 text-#{color}-400 border-#{color}-500/20"
  end

  def sort_icon(field, current_field, current_order) when field == current_field do
    case current_order do
      :asc -> "chevron-up"
      :desc -> "chevron-down"
    end
  end

  def sort_icon(_field, _current_field, _current_order), do: "chevron-up-down"
end
