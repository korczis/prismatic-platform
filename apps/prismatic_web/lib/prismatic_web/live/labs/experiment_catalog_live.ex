defmodule PrismaticWeb.Labs.ExperimentCatalogLive do
  @moduledoc """
  Interactive Lab Experiment Catalog

  Showcases all available experiments with:
  - Category filtering and search
  - Quick launch and preview
  - Experiment difficulty and duration indicators
  - Integration with executive dashboard
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    experiments = get_all_experiments()

    socket =
      socket
      |> assign(:page_title, "Interactive Lab Experiments")
      |> assign(:experiments, experiments)
      |> assign(:filtered_experiments, experiments)
      |> assign(:selected_category, "all")
      |> assign(:search_query, "")
      |> assign(:categories, get_experiment_categories(experiments))

    {:ok, socket}
  end

  @impl true
  def handle_event("filter_category", %{"category" => category}, socket) do
    experiments = filter_experiments_by_category(socket.assigns.experiments, category)

    socket =
      socket
      |> assign(:selected_category, category)
      |> assign(:filtered_experiments, experiments)

    {:noreply, socket}
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    experiments = search_experiments(socket.assigns.experiments, query)

    socket =
      socket
      |> assign(:search_query, query)
      |> assign(:filtered_experiments, experiments)

    {:noreply, socket}
  end

  @impl true
  def handle_event("launch_experiment", %{"id" => experiment_id}, socket) do
    {:noreply, push_navigate(socket, to: ~p"/labs/experiment/#{experiment_id}")}
  end

  @impl true
  def handle_event("quick_preview", %{"id" => experiment_id}, socket) do
    # Show quick preview modal (would implement modal system)
    {:noreply, push_event(socket, "show_preview", %{experiment_id: experiment_id})}
  end

  # Get all available experiments
  defp get_all_experiments do
    [
      %{
        id: "ai-governance-simulator",
        title: "AI Governance Simulator",
        short_description: "Simulate AI governance scenarios across regulatory frameworks",
        category: "compliance",
        difficulty: "intermediate",
        estimated_duration: "10-15 minutes",
        icon: "shield-check",
        tags: ["ai-governance", "compliance", "regulation"],
        featured: true
      },
      %{
        id: "security-scanner",
        title: "Security Vulnerability Scanner",
        short_description: "Comprehensive security scanning and vulnerability assessment",
        category: "security",
        difficulty: "beginner",
        estimated_duration: "5-10 minutes",
        icon: "shield-exclamation",
        tags: ["security", "vulnerability", "scanning"],
        featured: true
      },
      %{
        id: "osint-intelligence",
        title: "OSINT Intelligence Gatherer",
        short_description: "Gather intelligence from 120+ OSINT sources with analysis",
        category: "intelligence",
        difficulty: "advanced",
        estimated_duration: "15-25 minutes",
        icon: "chart-bar",
        tags: ["osint", "intelligence", "investigation"],
        featured: true
      },
      %{
        id: "compliance-simulator",
        title: "Multi-Framework Compliance Simulator",
        short_description: "Assess organizational compliance across multiple frameworks",
        category: "compliance",
        difficulty: "intermediate",
        estimated_duration: "12-20 minutes",
        icon: "scale",
        tags: ["compliance", "regulation", "audit"],
        featured: false
      },
      %{
        id: "penetration-tester",
        title: "Penetration Testing Simulator",
        short_description: "Simulate penetration testing scenarios and attack vectors",
        category: "security",
        difficulty: "advanced",
        estimated_duration: "20-30 minutes",
        icon: "bug-ant",
        tags: ["penetration-testing", "red-team", "cybersecurity"],
        featured: false
      },
      %{
        id: "financial-analyzer",
        title: "Financial Intelligence Analyzer",
        short_description: "Analyze financial patterns and detect suspicious activities",
        category: "intelligence",
        difficulty: "intermediate",
        estimated_duration: "8-15 minutes",
        icon: "banknotes",
        tags: ["financial", "aml", "analysis"],
        featured: false
      },
      %{
        id: "social-media-analyzer",
        title: "Social Media Intelligence Platform",
        short_description: "Gather and analyze social media intelligence across platforms",
        category: "intelligence",
        difficulty: "beginner",
        estimated_duration: "5-12 minutes",
        icon: "user-group",
        tags: ["social-media", "osint", "monitoring"],
        featured: false
      },
      %{
        id: "threat-modeling",
        title: "Automated Threat Modeling",
        short_description: "Generate threat models and attack trees for applications",
        category: "security",
        difficulty: "advanced",
        estimated_duration: "15-25 minutes",
        icon: "shield-exclamation",
        tags: ["threat-modeling", "security-design", "risk"],
        featured: false
      }
    ]
  end

  defp get_experiment_categories(experiments) do
    experiments
    |> Enum.map(& &1.category)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp filter_experiments_by_category(experiments, "all"), do: experiments

  defp filter_experiments_by_category(experiments, category) do
    Enum.filter(experiments, fn exp -> exp.category == category end)
  end

  defp search_experiments(experiments, ""), do: experiments

  defp search_experiments(experiments, query) do
    query_lower = String.downcase(query)

    Enum.filter(experiments, fn exp ->
      String.contains?(String.downcase(exp.title), query_lower) or
        String.contains?(String.downcase(exp.short_description), query_lower) or
        Enum.any?(exp.tags, fn tag -> String.contains?(String.downcase(tag), query_lower) end)
    end)
  end

  defp difficulty_badge_class("beginner"), do: "bg-green-900/50 text-green-300 border-green-700"
  defp difficulty_badge_class("intermediate"), do: "bg-yellow-900/50 text-yellow-300 border-yellow-700"
  defp difficulty_badge_class("advanced"), do: "bg-red-900/50 text-red-300 border-red-700"

  defp category_badge_class("compliance"), do: "bg-blue-900/50 text-blue-300"
  defp category_badge_class("security"), do: "bg-red-900/50 text-red-300"
  defp category_badge_class("intelligence"), do: "bg-emerald-900/50 text-emerald-300"
  defp category_badge_class(_), do: "bg-gray-900/50 text-gray-300"
end
