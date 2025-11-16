defmodule PrismaticWeb.FacebookIntelligenceLive do
  @moduledoc """
  Facebook Intelligence Dashboard - Deep dive into Facebook profile and page analysis.

  Provides comprehensive Facebook OSINT capabilities:
  - Profile deep analysis with timeline reconstruction
  - Page intelligence and engagement tracking
  - Post sentiment analysis and engagement metrics
  - Network relationship mapping
  - Photo and media analysis
  - Group membership tracking
  - Event participation monitoring

  ## Features
  - Real-time profile monitoring
  - Historical data analysis
  - Engagement pattern detection
  - Network visualization
  - Export and reporting capabilities
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "facebook_intelligence")
      schedule_metrics_update()
    end

    {:ok,
     socket
     |> assign(:page_title, "Facebook Intelligence")
     |> assign(:current_page, :facebook_intelligence)
     |> assign(:active_section, "profiles")
     |> assign(:selected_profile, nil)
     |> assign(:search_query, "")
     |> assign(:filter_type, "all")
     |> load_facebook_data()}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    section = Map.get(params, "section", "profiles")
    profile_id = Map.get(params, "profile_id")

    socket =
      socket
      |> assign(:active_section, section)
      |> maybe_load_profile(profile_id)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("change_section", %{"section" => section}, socket) do
    {:noreply, push_patch(socket, to: ~p"/osint/social/facebook?section=#{section}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_profile", %{"id" => id}, socket) do
    {:noreply, push_patch(socket, to: ~p"/osint/social/facebook?section=profiles&profile_id=#{id}")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    {:noreply,
     socket
     |> assign(:search_query, query)
     |> filter_facebook_data(query)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_type", %{"type" => type}, socket) do
    {:noreply,
     socket
     |> assign(:filter_type, type)
     |> load_facebook_data()}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh", _params, socket) do
    {:noreply,
     socket
     |> load_facebook_data()
     |> put_flash(:info, "Facebook intelligence refreshed")}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("export_profile", %{"id" => id}, socket) do
    # Export profile data logic
    {:noreply, put_flash(socket, :info, "Exporting profile #{id}...")}
  end

  @impl true
  def handle_info(:update_metrics, socket) do
    schedule_metrics_update()

    # Generate real-time engagement data
    engagement_data = generate_engagement_timeline()
    post_metrics = generate_post_metrics()

    socket =
      socket
      |> push_event("update_engagement_timeline", %{data: engagement_data})
      |> push_event("update_post_metrics", %{data: post_metrics})

    {:noreply, socket}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow-sm border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-6">
          <div class="flex items-center justify-between">
            <div class="flex items-center space-x-4">
              <.link
                navigate="/osint/social"
                class="text-gray-400 hover:text-gray-600 dark:hover:text-gray-300"
              >
                <svg class="h-6 w-6" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M10 19l-7-7m0 0l7-7m-7 7h18"
                  />
                </svg>
              </.link>
              <div>
                <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                  <span class="text-blue-600 dark:text-blue-400">Facebook</span> Intelligence
                </h1>
                <p class="mt-1 text-sm text-gray-600 dark:text-gray-400">
                  Deep profile and page analysis
                </p>
              </div>
            </div>

            <div class="flex items-center gap-3">
              <!-- Filter Type -->
              <select
                phx-change="filter_type"
                name="type"
                class="block px-3 py-2 text-sm border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500"
              >
                <option value="all" selected={@filter_type == "all"}>All</option>
                <option value="profiles" selected={@filter_type == "profiles"}>Profiles</option>
                <option value="pages" selected={@filter_type == "pages"}>Pages</option>
                <option value="groups" selected={@filter_type == "groups"}>Groups</option>
              </select>

              <button
                phx-click="refresh"
                type="button"
                class="inline-flex items-center px-4 py-2 border border-transparent text-sm font-medium rounded-lg shadow-sm text-white bg-indigo-600 hover:bg-indigo-700 focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-indigo-500 transition-all duration-200"
              >
                <svg class="h-5 w-5 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M4 4v5h.582m15.356 2A8.001 8.001 0 004.582 9m0 0H9m11 11v-5h-.581m0 0a8.003 8.003 0 01-15.357-2m15.357 2H15"
                  />
                </svg>
                Refresh
              </button>
            </div>
          </div>
          
    <!-- Search Bar -->
          <div class="mt-6">
            <form phx-submit="search" class="max-w-2xl">
              <div class="relative">
                <input
                  type="search"
                  name="query"
                  value={@search_query}
                  placeholder="Search profiles, pages, or posts..."
                  class="block w-full pl-10 pr-3 py-3 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white placeholder-gray-500 dark:placeholder-gray-400 focus:ring-2 focus:ring-indigo-500 focus:border-indigo-500"
                />
                <div class="absolute inset-y-0 left-0 pl-3 flex items-center">
                  <svg
                    class="h-5 w-5 text-gray-400"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke="currentColor"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M21 21l-6-6m2-5a7 7 0 11-14 0 7 7 0 0114 0z"
                    />
                  </svg>
                </div>
              </div>
            </form>
          </div>
        </div>
      </div>
      
    <!-- Section Navigation -->
      <div class="bg-white dark:bg-gray-800 border-b border-gray-200 dark:border-gray-700">
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <nav class="flex space-x-8" aria-label="Sections">
            <.section_button label="Profiles" section="profiles" active_section={@active_section} />
            <.section_button label="Pages" section="pages" active_section={@active_section} />
            <.section_button label="Posts" section="posts" active_section={@active_section} />
            <.section_button label="Network" section="network" active_section={@active_section} />
            <.section_button label="Timeline" section="timeline" active_section={@active_section} />
          </nav>
        </div>
      </div>
      
    <!-- Main Content -->
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        <%= case @active_section do %>
          <% "profiles" -> %>
            <.profiles_section
              facebook_data={@facebook_data}
              selected_profile={@selected_profile}
            />
          <% "pages" -> %>
            <.pages_section facebook_data={@facebook_data} />
          <% "posts" -> %>
            <.posts_section facebook_data={@facebook_data} />
          <% "network" -> %>
            <.network_section facebook_data={@facebook_data} />
          <% "timeline" -> %>
            <.timeline_section facebook_data={@facebook_data} />
          <% _ -> %>
            <.profiles_section
              facebook_data={@facebook_data}
              selected_profile={@selected_profile}
            />
        <% end %>
      </div>
    </div>
    """
  end

  # Section button component
  defp section_button(assigns) do
    ~H"""
    <button
      phx-click="change_section"
      phx-value-section={@section}
      class={[
        "py-4 px-1 border-b-2 font-medium text-sm transition-all duration-200",
        if(@active_section == @section,
          do: "border-indigo-500 text-indigo-600 dark:text-indigo-400",
          else:
            "border-transparent text-gray-500 dark:text-gray-400 hover:text-gray-700 dark:hover:text-gray-300 hover:border-gray-300"
        )
      ]}
    >
      {@label}
    </button>
    """
  end

  # Profiles section
  defp profiles_section(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Profiles List -->
      <div class="lg:col-span-1 space-y-4">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Monitored Profiles
        </h3>
        <%= for profile <- @facebook_data.profiles do %>
          <.profile_card profile={profile} selected={@selected_profile == profile.id} />
        <% end %>
      </div>
      
    <!-- Profile Details -->
      <div class="lg:col-span-2">
        <%= if @selected_profile do %>
          <.profile_details profile={@selected_profile} />
        <% else %>
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-8 text-center">
            <svg
              class="mx-auto h-12 w-12 text-gray-400"
              fill="none"
              viewBox="0 0 24 24"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M16 7a4 4 0 11-8 0 4 4 0 018 0zM12 14a7 7 0 00-7 7h14a7 7 0 00-7-7z"
              />
            </svg>
            <p class="mt-4 text-sm text-gray-600 dark:text-gray-400">
              Select a profile to view details
            </p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # Profile card component
  defp profile_card(assigns) do
    ~H"""
    <button
      phx-click="select_profile"
      phx-value-id={@profile.id}
      class={[
        "w-full text-left p-4 rounded-lg border transition-all duration-200",
        if(@selected,
          do: "bg-indigo-50 dark:bg-indigo-900/20 border-indigo-500 shadow-md",
          else:
            "bg-white dark:bg-gray-800 border-gray-200 dark:border-gray-700 hover:border-indigo-300 dark:hover:border-indigo-600 hover:shadow-sm"
        )
      ]}
    >
      <div class="flex items-start space-x-3">
        <div class="flex-shrink-0">
          <div class="h-12 w-12 rounded-full bg-gradient-to-br from-blue-500 to-indigo-600 flex items-center justify-center text-white font-semibold">
            {String.first(@profile.name)}
          </div>
        </div>
        <div class="flex-1 min-w-0">
          <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
            {@profile.name}
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400">
            {@profile.username}
          </p>
          <div class="mt-2 flex items-center space-x-2">
            <span class="inline-flex items-center px-2 py-0.5 rounded text-xs font-medium bg-green-100 dark:bg-green-900/30 text-green-800 dark:text-green-300">
              Active
            </span>
            <span class="text-xs text-gray-500 dark:text-gray-400">
              {@profile.activity_count} activities
            </span>
          </div>
        </div>
      </div>
    </button>
    """
  end

  # Profile details component
  defp profile_details(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Profile Header Card -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <div class="flex items-start justify-between">
          <div class="flex items-start space-x-4">
            <div class="h-20 w-20 rounded-full bg-gradient-to-br from-blue-500 to-indigo-600 flex items-center justify-center text-white text-2xl font-bold">
              {String.first(@profile.name)}
            </div>
            <div>
              <h2 class="text-2xl font-bold text-gray-900 dark:text-white">
                {@profile.name}
              </h2>
              <p class="text-sm text-gray-500 dark:text-gray-400">
                @{@profile.username}
              </p>
              <div class="mt-2 flex items-center space-x-4 text-sm text-gray-600 dark:text-gray-400">
                <span><strong>{@profile.friends_count}</strong> friends</span>
                <span><strong>{@profile.followers_count}</strong> followers</span>
              </div>
            </div>
          </div>
          <button
            phx-click="export_profile"
            phx-value-id={@profile.id}
            class="inline-flex items-center px-3 py-2 border border-gray-300 dark:border-gray-600 shadow-sm text-sm font-medium rounded-lg text-gray-700 dark:text-gray-300 bg-white dark:bg-gray-700 hover:bg-gray-50 dark:hover:bg-gray-600"
          >
            <svg class="h-4 w-4 mr-2" fill="none" viewBox="0 0 24 24" stroke="currentColor">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M4 16v1a3 3 0 003 3h10a3 3 0 003-3v-1m-4-4l-4 4m0 0l-4-4m4 4V4"
              />
            </svg>
            Export
          </button>
        </div>
      </div>
      
    <!-- Engagement Timeline Chart -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
          Engagement Timeline
        </h3>
        <div
          id="engagement-timeline-chart"
          phx-hook="EngagementTimelineChart"
          class="h-64"
          data-initial={Jason.encode!(%{labels: [], data: []})}
        >
        </div>
      </div>
      
    <!-- Post Metrics -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Post Metrics</h3>
        <div
          id="post-metrics-chart"
          phx-hook="PostMetricsChart"
          class="h-64"
          data-initial={Jason.encode!(%{labels: [], datasets: []})}
        >
        </div>
      </div>
      
    <!-- Recent Activity -->
      <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
        <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Recent Activity</h3>
        <div class="space-y-4">
          <%= for activity <- @profile.recent_activity do %>
            <.activity_item activity={activity} />
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Pages section (placeholder)
  defp pages_section(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">Facebook Pages</h3>
      <div class="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        <%= for page <- @facebook_data.pages do %>
          <.page_card page={page} />
        <% end %>
      </div>
    </div>
    """
  end

  # Page card component
  defp page_card(assigns) do
    ~H"""
    <div class="p-4 border border-gray-200 dark:border-gray-700 rounded-lg hover:border-indigo-300 dark:hover:border-indigo-600 transition-colors duration-200">
      <div class="flex items-start space-x-3">
        <div class="flex-shrink-0">
          <div class="h-12 w-12 rounded-lg bg-gradient-to-br from-blue-500 to-purple-600 flex items-center justify-center text-white font-semibold">
            {String.first(@page.name)}
          </div>
        </div>
        <div class="flex-1 min-w-0">
          <p class="text-sm font-medium text-gray-900 dark:text-white truncate">
            {@page.name}
          </p>
          <p class="text-xs text-gray-500 dark:text-gray-400">
            {@page.category}
          </p>
          <p class="mt-1 text-xs text-gray-600 dark:text-gray-400">
            <strong>{@page.likes_count}</strong> likes
          </p>
        </div>
      </div>
    </div>
    """
  end

  # Posts, Network, and Timeline sections (placeholders)
  defp posts_section(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Posts Analysis</h3>
      <p class="mt-2 text-sm text-gray-600 dark:text-gray-400">
        Post sentiment analysis and engagement tracking
      </p>
    </div>
    """
  end

  defp network_section(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Network Graph</h3>
      <div
        id="facebook-network-graph"
        phx-hook="FacebookNetworkGraph"
        class="h-96"
        data-initial={Jason.encode!(%{nodes: [], edges: []})}
      >
      </div>
    </div>
    """
  end

  defp timeline_section(assigns) do
    ~H"""
    <div class="bg-white dark:bg-gray-800 rounded-lg shadow-sm border border-gray-200 dark:border-gray-700 p-6">
      <h3 class="text-lg font-semibold text-gray-900 dark:text-white">Activity Timeline</h3>
      <div class="mt-4 space-y-4">
        <%= for event <- @facebook_data.timeline_events do %>
          <.timeline_event event={event} />
        <% end %>
      </div>
    </div>
    """
  end

  # Activity item component
  defp activity_item(assigns) do
    ~H"""
    <div class="flex items-start space-x-3 py-3 border-b border-gray-200 dark:border-gray-700 last:border-0">
      <div class="flex-shrink-0">
        <div class="h-2 w-2 mt-2 rounded-full bg-blue-500"></div>
      </div>
      <div class="flex-1">
        <p class="text-sm font-medium text-gray-900 dark:text-white">
          {@activity.type}
        </p>
        <p class="text-sm text-gray-600 dark:text-gray-400">
          {@activity.description}
        </p>
        <p class="mt-1 text-xs text-gray-400 dark:text-gray-500">
          {@activity.timestamp}
        </p>
      </div>
    </div>
    """
  end

  defp timeline_event(assigns) do
    ~H"""
    <div class="flex items-start space-x-4">
      <div class="flex-shrink-0">
        <div class="h-2 w-2 mt-2 rounded-full bg-blue-500"></div>
      </div>
      <div class="flex-1">
        <p class="text-sm font-medium text-gray-900 dark:text-white">
          {@event.title}
        </p>
        <p class="text-sm text-gray-500 dark:text-gray-400">
          {@event.description}
        </p>
        <p class="mt-1 text-xs text-gray-400 dark:text-gray-500">
          {@event.timestamp}
        </p>
      </div>
    </div>
    """
  end

  # Private helper functions

  defp schedule_metrics_update do
    Process.send_after(self(), :update_metrics, 5000)
  end

  defp load_facebook_data(socket) do
    # Mock Facebook data - replace with actual data fetching
    facebook_data = %{
      profiles: [
        %{
          id: "1",
          name: "John Doe",
          username: "john.doe",
          friends_count: 847,
          followers_count: 1234,
          activity_count: 156,
          recent_activity: [
            %{
              type: "Post",
              description: "Posted a new status update",
              timestamp: "2 hours ago"
            },
            %{
              type: "Comment",
              description: "Commented on a friend's post",
              timestamp: "5 hours ago"
            },
            %{type: "Like", description: "Liked a photo", timestamp: "8 hours ago"}
          ]
        },
        %{
          id: "2",
          name: "Jane Smith",
          username: "jane.smith",
          friends_count: 623,
          followers_count: 892,
          activity_count: 98,
          recent_activity: []
        }
      ],
      pages: [
        %{
          id: "1",
          name: "Tech Company Inc",
          category: "Technology",
          likes_count: 12_534
        },
        %{
          id: "2",
          name: "Local Restaurant",
          category: "Food & Dining",
          likes_count: 3421
        }
      ],
      timeline_events: [
        %{
          title: "Profile Updated",
          description: "User updated profile picture",
          timestamp: "3 hours ago"
        },
        %{
          title: "New Post",
          description: "User published a new post",
          timestamp: "6 hours ago"
        }
      ]
    }

    assign(socket, :facebook_data, facebook_data)
  end

  defp maybe_load_profile(socket, nil), do: socket

  defp maybe_load_profile(socket, profile_id) do
    profile =
      Enum.find(socket.assigns.facebook_data.profiles, fn p -> p.id == profile_id end)

    assign(socket, :selected_profile, profile)
  end

  defp filter_facebook_data(socket, _query) do
    # Implement filtering logic
    socket
  end

  defp generate_engagement_timeline do
    now = System.system_time(:second)

    labels =
      Enum.map(0..23, fn h ->
        (now - (23 - h) * 3600)
        |> DateTime.from_unix!()
        |> Calendar.strftime("%H:%M")
      end)

    data = Enum.map(0..23, fn _ -> :rand.uniform(50) end)

    %{labels: labels, data: data}
  end

  defp generate_post_metrics do
    labels = ["Posts", "Comments", "Reactions", "Shares"]

    datasets = [
      %{
        label: "This Week",
        data: [45, 123, 234, 67],
        backgroundColor: "rgba(59, 130, 246, 0.8)"
      }
    ]

    %{labels: labels, datasets: datasets}
  end
end
