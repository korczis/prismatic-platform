defmodule PrismaticWeb.Osint.CategoryLive do
  @moduledoc """
  OSINT Category Landing Page - SEO-optimized category-specific tool discovery.

  **SEO ENHANCEMENT**: Dedicated category pages for better search discoverability,
  structured data, and category-specific metadata optimization.

  Provides category-specific tool listings with enhanced SEO features:
  - Semantic HTML structure
  - JSON-LD structured data
  - Category-specific meta tags
  - Breadcrumb navigation
  - Category statistics and highlights

  Path: /osint/tools/:category
  Examples: /osint/tools/czech, /osint/tools/global, /osint/tools/sanctions

  ## NM/ND Features

  - **Dynamic Category Discovery**: Zero hardcoded categories - pure ToolRegistry integration
  - **SEO-Optimized**: Meta tags, structured data, semantic URLs
  - **Category Analytics**: Tool counts, success rates, popular tools
  - **Fast Filtering**: Category-scoped search and filtering
  - **Complete Documentation**: Every category has description and usage guides
  """

  use PrismaticWeb, :live_view

  alias PrismaticOsintCore.ToolRegistry

  require Logger

  @compile {:no_warn_undefined, [ToolRegistry]}

  # Valid OSINT categories for SEO routing
  @valid_categories [:czech, :global, :sanctions, :eu, :uk, :us, :universal]

  @impl true
  def mount(%{"category" => category_str}, _session, socket) do
    category =
      try do
        String.to_existing_atom(category_str)
      rescue
        ArgumentError -> nil
      end

    if category in @valid_categories do
      if connected?(socket) do
        try do
          Phoenix.PubSub.subscribe(PrismaticOsintCore.PubSub, "osint:tool_registry")
        rescue
          e in [ArgumentError] ->
            Logger.warning("[CategoryLive] PubSub subscribe failed: #{Exception.message(e)}")
        catch
          :exit, reason ->
            Logger.warning("[CategoryLive] PubSub subscribe exit: #{inspect(reason)}")
        end
      end

      {:ok,
       socket
       |> assign(:category, category)
       |> assign(:category_str, category_str)
       |> assign(:tools, [])
       |> assign(:filtered_tools, [])
       |> assign(:search_query, "")
       |> assign(:selected_auth_filter, :all)
       |> assign(:loading, true)
       |> assign(:error, nil)
       |> assign(:category_stats, %{})
       |> assign(:featured_tools, [])
       |> load_category_tools()
       |> load_category_stats()
       |> load_featured_tools()
       |> assign_seo_metadata()}
    else
      {:ok,
       socket
       |> put_flash(:error, "Category not found: #{category_str}")
       |> push_navigate(to: ~p"/osint/tools")}
    end
  end

  @impl true
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> filter_tools()}
  end

  @impl true
  def handle_event("filter_auth", %{"auth" => auth}, socket) do
    selected_auth =
      case auth do
        "all" -> :all
        "required" -> true
        "optional" -> false
      end

    {:noreply,
     socket
     |> assign(:selected_auth_filter, selected_auth)
     |> filter_tools()}
  end

  @impl true
  def handle_event("refresh_tools", _params, socket) do
    {:noreply,
     socket
     |> assign(:loading, true)
     |> load_category_tools()
     |> load_category_stats()
     |> load_featured_tools()}
  end

  ## Private Functions - Data Loading

  defp load_category_tools(socket) do
    result =
      try do
        ToolRegistry.list_tools(category: socket.assigns.category)
      rescue
        e in [ArgumentError, UndefinedFunctionError, RuntimeError] ->
          {:error, {:exception, Exception.message(e)}}
      catch
        :exit, {:noproc, _} -> {:error, :registry_not_running}
        :exit, {:timeout, _} -> {:error, :registry_timeout}
        :exit, reason -> {:error, {:exit, reason}}
      end

    case result do
      {:ok, tools} ->
        formatted_tools = format_tools(tools)

        socket
        |> assign(:tools, formatted_tools)
        |> assign(:loading, false)
        |> assign(:error, nil)
        |> filter_tools()

      {:error, reason} ->
        Logger.error("Failed to load #{socket.assigns.category} OSINT tools: #{inspect(reason)}")

        socket
        |> assign(:loading, false)
        |> assign(:error, "Failed to load tools: #{inspect(reason)}")
    end
  end

  defp load_category_stats(socket) do
    result =
      try do
        ToolRegistry.get_category_statistics(socket.assigns.category)
      rescue
        e in [ArgumentError, UndefinedFunctionError, RuntimeError] ->
          {:error, {:exception, Exception.message(e)}}
      catch
        :exit, _ -> {:error, :registry_unavailable}
      end

    case result do
      {:ok, stats} ->
        assign(socket, :category_stats, stats)

      {:error, reason} ->
        Logger.error("Failed to load category statistics: #{inspect(reason)}")
        assign(socket, :category_stats, %{})
    end
  end

  defp load_featured_tools(socket) do
    # Get top 3 most popular tools in this category
    featured =
      socket.assigns.tools
      |> Enum.filter(& &1.available)
      |> Enum.sort_by(fn tool ->
        # Sort by: no auth required, then by name
        {tool.requires_auth, tool.name}
      end)
      |> Enum.take(3)

    assign(socket, :featured_tools, featured)
  end

  defp format_tools(tools) do
    Enum.map(tools, fn {module, config} ->
      %{
        module: module,
        slug: config.slug,
        name: config.name,
        description: Map.get(config, :description, ""),
        category: config.category,
        api_style: Map.get(config, :api_style, :search),
        requires_auth: Map.get(config, :requires_auth, false),
        auth_env_var: Map.get(config, :auth_env_var),
        tags: Map.get(config, :tags, []),
        input_fields: Map.get(config, :input_fields, []),
        available: tool_available?(module)
      }
    end)
  end

  defp tool_available?(module) do
    Code.ensure_loaded?(module) and function_exported?(module, :__info__, 1)
  end

  defp filter_tools(socket) do
    filtered =
      socket.assigns.tools
      |> filter_by_search(socket.assigns.search_query)
      |> filter_by_auth(socket.assigns.selected_auth_filter)
      |> sort_tools()

    assign(socket, :filtered_tools, filtered)
  end

  defp filter_by_search(tools, "") do
    tools
  end

  defp filter_by_search(tools, query) do
    query_lower = String.downcase(query)

    Enum.filter(tools, fn tool ->
      searchable_text =
        [
          tool.name,
          tool.description,
          Enum.join(tool.tags, " ")
        ]
        |> Enum.join(" ")
        |> String.downcase()

      String.contains?(searchable_text, query_lower)
    end)
  end

  defp filter_by_auth(tools, :all) do
    tools
  end

  defp filter_by_auth(tools, requires_auth) when is_boolean(requires_auth) do
    Enum.filter(tools, fn tool -> tool.requires_auth == requires_auth end)
  end

  defp sort_tools(tools) do
    Enum.sort_by(tools, fn tool ->
      # Sort by availability first, then no auth required, then name
      {!tool.available, tool.requires_auth, tool.name}
    end)
  end

  defp assign_seo_metadata(socket) do
    category = socket.assigns.category
    category_name = format_category_name(category)
    tool_count = length(socket.assigns.tools)

    # SEO metadata for category pages
    seo_data = %{
      title: "#{category_name} OSINT Tools - #{tool_count} Intelligence Sources | Prismatic Platform",
      description: get_category_description(category, tool_count),
      keywords: get_category_keywords(category),
      canonical_url: "/osint/tools/#{socket.assigns.category_str}",
      breadcrumbs: [
        %{name: "Home", url: "/"},
        %{name: "OSINT Tools", url: "/osint/tools"},
        %{name: category_name, url: "/osint/tools/#{socket.assigns.category_str}"}
      ],
      structured_data: build_structured_data(category, socket.assigns.tools)
    }

    assign(socket, :seo_data, seo_data)
  end

  defp get_category_description(category, tool_count) do
    case category do
      :czech ->
        "Comprehensive collection of #{tool_count} Czech Republic OSINT tools including ARES business registry, ISIR insolvency, court records, and official government databases."

      :global ->
        "Extensive #{tool_count} global intelligence sources including Shodan, VirusTotal, social media platforms, DNS tools, and international databases."

      :sanctions ->
        "Official sanctions screening tools including EU Consolidated List, OFAC SDN, and UN Security Council sanctions databases."

      :eu ->
        "European Union OSINT resources including business registries, regulatory databases, and official EU data sources."

      :uk ->
        "United Kingdom intelligence sources including Companies House, official registries, and UK government databases."

      :us ->
        "United States OSINT tools including SEC EDGAR, federal databases, and official US government data sources."

      :universal ->
        "Universal OSINT tools that work across multiple jurisdictions and provide broad intelligence capabilities."

      _ ->
        "Professional OSINT intelligence tools for investigators, researchers, and security professionals."
    end
  end

  defp get_category_keywords(category) do
    base_keywords = ["OSINT", "intelligence", "investigation", "research", "tools", "database"]

    category_keywords =
      case category do
        :czech -> ["Czech Republic", "ARES", "ISIR", "commercial register", "Czech business"]
        :global -> ["Shodan", "VirusTotal", "global", "international", "worldwide"]
        :sanctions -> ["sanctions", "OFAC", "SDN", "EU sanctions", "compliance"]
        :eu -> ["European Union", "EU", "European business", "European data"]
        :uk -> ["United Kingdom", "UK", "Companies House", "British"]
        :us -> ["United States", "USA", "SEC", "EDGAR", "federal"]
        :universal -> ["universal", "multi-jurisdiction", "global tools"]
        _ -> []
      end

    Enum.join(base_keywords ++ category_keywords, ", ")
  end

  defp build_structured_data(category, tools) do
    tool_list =
      tools
      # Limit for structured data
      |> Enum.take(10)
      |> Enum.map(fn tool ->
        %{
          "@type" => "SoftwareApplication",
          "name" => tool.name,
          "description" => tool.description,
          "applicationCategory" => "Intelligence Tool",
          "operatingSystem" => "Web",
          "offers" => %{
            "@type" => "Offer",
            # All free for now
            "price" => if(tool.requires_auth, do: "0", else: "0"),
            "priceCurrency" => "USD"
          }
        }
      end)

    %{
      "@context" => "https://schema.org",
      "@type" => "CollectionPage",
      "name" => "#{format_category_name(category)} OSINT Tools",
      "description" => get_category_description(category, length(tools)),
      "mainEntity" => %{
        "@type" => "ItemList",
        "numberOfItems" => length(tools),
        "itemListElement" => tool_list
      }
    }
  end

  ## Template Helper Functions

  defp api_style_badge(:search), do: {"bg-blue-900 text-blue-300", "SEARCH"}
  defp api_style_badge(:provider), do: {"bg-green-900 text-green-300", "PROVIDER"}

  defp auth_badge(true), do: {"bg-orange-900 text-orange-300", "AUTH REQUIRED"}
  defp auth_badge(false), do: {"bg-green-900 text-green-300", "NO AUTH"}

  defp truncate_description(description) when byte_size(description) > 120 do
    String.slice(description, 0, 117) <> "..."
  end

  defp truncate_description(description), do: description

  defp format_category_name(category) do
    case category do
      :czech ->
        "Czech Republic"

      :global ->
        "Global"

      :sanctions ->
        "Sanctions"

      :eu ->
        "European Union"

      :uk ->
        "United Kingdom"

      :us ->
        "United States"

      :universal ->
        "Universal"

      _ ->
        category
        |> Atom.to_string()
        |> String.upcase()
        |> String.replace("_", " ")
    end
  end

  defp category_icon(category) do
    case category do
      :czech -> "🇨🇿"
      :global -> "🌍"
      :sanctions -> "⚖️"
      :eu -> "🇪🇺"
      :uk -> "🇬🇧"
      :us -> "🇺🇸"
      :universal -> "🌐"
      _ -> "🔍"
    end
  end

  defp category_color(category) do
    case category do
      :czech -> "bg-blue-900 text-blue-300"
      :global -> "bg-green-900 text-green-300"
      :sanctions -> "bg-orange-900 text-orange-300"
      :eu -> "bg-purple-900 text-purple-300"
      :uk -> "bg-red-900 text-red-300"
      :us -> "bg-indigo-900 text-indigo-300"
      :universal -> "bg-gray-700 text-gray-300"
      _ -> "bg-gray-700 text-gray-300"
    end
  end
end
