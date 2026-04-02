defmodule PrismaticWeb.GlossaryTermLive do
  @moduledoc """
  SEO-Friendly Glossary Term Detail Page - Comprehensive term exploration with
  Chart.js visualizations, interconnections, references, and detailed descriptions.

  Route: /glossary/:slug

  Features:
  - SEO-optimized with proper meta tags and structured data
  - Chart.js visualizations for term analytics and interconnections
  - Cross-system integration (Academy, Labs, API)
  - Related terms network visualization
  - Comprehensive references and citations
  - Social sharing optimization
  - Breadcrumb navigation
  - Print-friendly layout
  - Responsive design with mobile-first approach
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias PrismaticWeb.Contexts.GlossaryContext

  require Logger

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Glossary Term")
      |> assign(:term, nil)
      |> assign(:related_terms, [])
      |> assign(:related_terms_count, 0)
      |> assign(:academy_courses, [])
      |> assign(:academy_courses_count, 0)
      |> assign(:labs_exercises, [])
      |> assign(:labs_exercises_count, 0)
      |> assign(:interconnections, [])
      |> assign(:analytics_data, %{})
      |> assign(:references, [])
      |> assign(:loading, true)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_params(%{"slug" => slug}, _uri, socket) do
    start_time = System.monotonic_time(:microsecond)

    case GlossaryContext.get_glossary_term_by_slug(slug) do
      {:ok, term} ->
        duration_us = System.monotonic_time(:microsecond) - start_time
        Logger.debug("[GlossaryTermLive] Loaded term '#{slug}' in #{duration_us}us")

        socket =
          socket
          |> assign(:term, term)
          |> assign(:page_title, "#{term.title} - Glossary")
          |> assign(:loading, false)
          |> load_term_analytics(term)
          |> load_interconnections(term)
          |> load_cross_system_resources(term)

        {:noreply, socket}

      {:error, :not_found} ->
        Logger.warning("[GlossaryTermLive] Term not found: '#{slug}'")

        socket =
          socket
          |> put_flash(:error, "Term '#{slug}' not found")
          |> redirect(to: "/hub/glossary")

        {:noreply, socket}
    end
  end

  @impl true
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <%= if @loading do %>
      <div class="min-h-screen flex items-center justify-center">
        <div class="animate-spin rounded-full h-32 w-32 border-b-2 border-white"></div>
      </div>
    <% else %>
      <!-- SEO Head Tags -->
      <.live_title suffix=" - Prismatic Platform">
        {@term.title}
      </.live_title>
      
    <!-- Structured Data for SEO -->
      <script type="application/ld+json">
        {
          "@context": "https://schema.org",
          "@type": "DefinedTerm",
          "name": "<%= @term.title %>",
          "description": "<%= @term.description %>",
          "inDefinedTermSet": {
            "@type": "DefinedTermSet",
            "name": "Prismatic Platform Glossary",
            "description": "Comprehensive terminology and concepts for the Prismatic Platform"
          },
          "url": "<%= url(PrismaticWeb.Endpoint, ~p"/glossary/#{@term.id}") %>",
          "dateModified": "<%= @term.date_updated %>",
          "publisher": {
            "@type": "Organization",
            "name": "Prismatic Platform"
          }
        }
      </script>
      
    <!-- Main Content -->
      <div class="min-h-screen bg-gray-900 text-white">
        <!-- Breadcrumb Navigation -->
        <nav class="bg-gray-800 border-b border-gray-700">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <ol class="flex items-center space-x-4 py-4">
              <li>
                <div class="flex items-center">
                  <.link navigate={~p"/glossary"} class="text-gray-400 hover:text-white text-sm font-medium">
                    Glossary
                  </.link>
                </div>
              </li>
              <li>
                <div class="flex items-center">
                  <.icon name="hero-chevron-right" class="w-5 h-5 text-gray-400" />
                  <span class="ml-4 text-sm font-medium text-white">{@term.title}</span>
                </div>
              </li>
            </ol>
          </div>
        </nav>
        
    <!-- Hero Section -->
        <div class="bg-gradient-to-br from-gray-900 via-gray-800 to-indigo-900">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
            <div class="text-center">
              <h1 class="text-2xl font-bold text-white sm:text-4xl md:text-5xl">
                {@term.title}
              </h1>

              <div class="mt-6 flex flex-wrap justify-center gap-4">
                <!-- Domain Badge -->
                <span class="inline-flex items-center px-4 py-2 rounded-full text-sm font-medium bg-indigo-500/20 text-indigo-300">
                  <.icon name="hero-tag" class="w-4 h-4 mr-2" />
                  {@term.domain}
                </span>
                
    <!-- Complexity Badge -->
                <span class={[
                  "inline-flex items-center px-4 py-2 rounded-full text-sm font-medium",
                  complexity_badge_classes(@term.complexity)
                ]}>
                  <.icon name="hero-academic-cap" class="w-4 h-4 mr-2" />
                  {String.capitalize(@term.complexity)}
                </span>
                
    <!-- Last Updated -->
                <span class="inline-flex items-center px-4 py-2 rounded-full text-sm font-medium bg-white/[0.05] text-gray-300">
                  <.icon name="hero-clock" class="w-4 h-4 mr-2" /> Updated {format_date(@term.date_updated)}
                </span>
              </div>
              
    <!-- Quick Actions -->
              <div class="mt-8 flex flex-wrap justify-center gap-4">
                <button
                  class="inline-flex items-center px-6 py-3 border border-transparent text-base font-medium rounded-md text-white bg-indigo-600 hover:bg-indigo-700 transition-colors"
                  phx-click={
                    JS.dispatch("share-term",
                      detail: %{title: @term.title, url: url(PrismaticWeb.Endpoint, ~p"/glossary/#{@term.id}")}
                    )
                  }
                >
                  <.icon name="hero-share" class="w-5 h-5 mr-2" /> Share
                </button>

                <button
                  class="inline-flex items-center px-6 py-3 border border-gray-600 text-base font-medium rounded-md text-gray-300 hover:text-white hover:border-gray-500 transition-colors"
                  onclick="window.print()"
                >
                  <.icon name="hero-printer" class="w-5 h-5 mr-2" /> Print
                </button>

                <a
                  href="/glossary"
                  class="inline-flex items-center px-6 py-3 border border-gray-300 text-base font-medium rounded-md text-gray-300 hover:text-white border-gray-600 hover:border-gray-500 transition-colors"
                >
                  <.icon name="hero-arrow-left" class="w-5 h-5 mr-2" /> Back to Glossary
                </a>
              </div>
            </div>
          </div>
        </div>
        
    <!-- Main Content Grid -->
        <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-12">
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-12">
            
    <!-- Main Content Column -->
            <div class="lg:col-span-2 space-y-12">
              
    <!-- Definition Section -->
              <section>
                <h2 class="text-xl sm:text-2xl font-bold text-white mb-4 sm:mb-6 flex items-center">
                  <.icon name="hero-document-text" class="w-6 h-6 mr-3" /> Definition
                </h2>
                <div class="prose prose-invert prose-lg max-w-none">
                  <%= if has_rendered_content?(@term.rendered_content) do %>
                    {@term.rendered_content}
                  <% else %>
                    <p class="text-gray-300 leading-relaxed">{@term.description}</p>
                  <% end %>
                </div>
              </section>
              
    <!-- Analytics Visualization -->
              <section>
                <h2 class="text-xl sm:text-2xl font-bold text-white mb-4 sm:mb-6 flex items-center">
                  <.icon name="hero-chart-bar" class="w-6 h-6 mr-3" /> Term Analytics
                </h2>
                <div class="grid grid-cols-1 sm:grid-cols-2 gap-4 sm:gap-6">
                  <!-- Domain Distribution Chart -->
                  <div class="bg-gray-800 rounded-lg p-4 sm:p-6">
                    <h3 class="text-base sm:text-lg font-semibold text-white mb-3 sm:mb-4">
                      Domain Distribution
                    </h3>
                    <div class="relative h-48 sm:h-64">
                      <canvas
                        id="domain-distribution-chart"
                        phx-hook="TermAnalyticsChart"
                        data-chart-type="bar"
                        data-chart-data={Jason.encode!(Map.get(@analytics_data, :domain_distribution, %{}))}
                        class="absolute inset-0 w-full h-full"
                      >
                      </canvas>
                    </div>
                  </div>
                  <!-- Complexity Distribution -->
                  <div class="bg-gray-800 rounded-lg p-4 sm:p-6">
                    <h3 class="text-base sm:text-lg font-semibold text-white mb-3 sm:mb-4">
                      Complexity Distribution
                    </h3>
                    <div class="relative h-48 sm:h-64">
                      <canvas
                        id="complexity-chart"
                        phx-hook="TermAnalyticsChart"
                        data-chart-type="doughnut"
                        data-chart-data={Jason.encode!(Map.get(@analytics_data, :complexity_distribution, %{}))}
                        class="absolute inset-0 w-full h-full"
                      >
                      </canvas>
                    </div>
                  </div>
                </div>
              </section>
              
    <!-- Interconnections Network -->
              <section>
                <h2 class="text-xl sm:text-2xl font-bold text-white mb-4 sm:mb-6 flex items-center">
                  <.icon name="hero-share" class="w-6 h-6 mr-3" /> Interconnections Network
                </h2>
                <div class="bg-gray-800 rounded-lg p-4 sm:p-6">
                  <div
                    id="interconnections-chart"
                    phx-hook="InterconnectionsNetwork"
                    data-interconnections={Jason.encode!(@interconnections)}
                    data-current-term={@term.id}
                    class="w-full h-56 sm:h-72 md:h-96 touch-manipulation"
                  >
                  </div>
                  <p class="text-xs sm:text-sm text-gray-400 mt-3 text-center">
                    Tap nodes to explore connections. Pinch to zoom.
                  </p>
                </div>
              </section>
              
    <!-- Cross-System Integration -->
              <section>
                <h2 class="text-xl sm:text-2xl font-bold text-white mb-4 sm:mb-6 flex items-center">
                  <.icon name="hero-squares-plus" class="w-6 h-6 mr-3" /> Platform Integration
                </h2>
                <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
                  
    <!-- Academy Integration -->
                  <%= if @academy_courses != [] do %>
                    <div class="bg-emerald-900/20 border border-emerald-500/30 rounded-lg p-6">
                      <h3 class="text-lg font-semibold text-emerald-300 mb-4 flex items-center">
                        <.icon name="hero-academic-cap" class="w-5 h-5 mr-2" /> Academy Courses
                      </h3>
                      <div class="space-y-3">
                        <%= for course <- Enum.take(@academy_courses, 3) do %>
                          <a
                            href={"/academy/courses/#{course.slug}"}
                            class="block p-3 bg-emerald-800/20 hover:bg-emerald-700/30 rounded-md transition-colors"
                          >
                            <div class="font-medium text-emerald-200">{course.title}</div>
                            <div class="text-sm text-emerald-400">
                              {Map.get(course, :category, "")} • {Map.get(course, :duration, "")}
                            </div>
                          </a>
                        <% end %>
                        <%= if @academy_courses_count > 3 do %>
                          <a href={"/academy?search=#{@term.title}"} class="text-emerald-400 hover:text-emerald-300 text-sm">
                            View all {@academy_courses_count} related courses →
                          </a>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                  
    <!-- Labs Integration -->
                  <%= if @labs_exercises != [] do %>
                    <div class="bg-cyan-900/20 border border-cyan-500/30 rounded-lg p-6">
                      <h3 class="text-lg font-semibold text-cyan-300 mb-4 flex items-center">
                        <.icon name="hero-beaker" class="w-5 h-5 mr-2" /> Labs Exercises
                      </h3>
                      <div class="space-y-3">
                        <%= for exercise <- Enum.take(@labs_exercises, 3) do %>
                          <a
                            href={"/labs/#{exercise.id}"}
                            class="block p-3 bg-cyan-800/20 hover:bg-cyan-700/30 rounded-md transition-colors"
                          >
                            <div class="font-medium text-cyan-200">{exercise.title}</div>
                            <div class="text-sm text-cyan-400">{exercise.type} • {exercise.duration}</div>
                          </a>
                        <% end %>
                        <%= if @labs_exercises_count > 3 do %>
                          <a href={"/labs?search=#{@term.title}"} class="text-cyan-400 hover:text-cyan-300 text-sm">
                            View all {@labs_exercises_count} exercises →
                          </a>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                  
    <!-- API Reference -->
                  <div class="bg-amber-900/20 border border-amber-500/30 rounded-lg p-6">
                    <h3 class="text-lg font-semibold text-amber-300 mb-4 flex items-center">
                      <.icon name="hero-code-bracket" class="w-5 h-5 mr-2" /> API Reference
                    </h3>
                    <div class="space-y-3">
                      <a
                        href={"/api/swaggerui#/glossary/#{@term.id}"}
                        class="block p-3 bg-amber-800/20 hover:bg-amber-700/30 rounded-md transition-colors"
                        target="_blank"
                      >
                        <div class="font-medium text-amber-200">OpenAPI Specification</div>
                        <div class="text-sm text-amber-400">Interactive API documentation</div>
                      </a>
                      <a
                        href={"/api/v1/glossary/#{@term.id}"}
                        class="block p-3 bg-amber-800/20 hover:bg-amber-700/30 rounded-md transition-colors"
                        target="_blank"
                      >
                        <div class="font-medium text-amber-200">JSON Endpoint</div>
                        <div class="text-sm text-amber-400">Raw data access</div>
                      </a>
                    </div>
                  </div>
                </div>
              </section>
              
    <!-- References -->
              <%= if @references != [] do %>
                <section>
                  <h2 class="text-xl sm:text-2xl font-bold text-white mb-4 sm:mb-6 flex items-center">
                    <.icon name="hero-book-open" class="w-6 h-6 mr-3" /> References & Citations
                  </h2>
                  <div class="bg-gray-800 rounded-lg p-6">
                    <ol class="space-y-4">
                      <%= for {reference, index} <- Enum.with_index(@references, 1) do %>
                        <li class="flex">
                          <span class="font-medium text-indigo-400 mr-3">[{index}]</span>
                          <div>
                            <a
                              href={reference.url}
                              target="_blank"
                              class="text-indigo-300 hover:text-indigo-200 font-medium"
                            >
                              {reference.title}
                            </a>
                            <%= if reference.author do %>
                              <span class="text-gray-400 ml-2">by {reference.author}</span>
                            <% end %>
                            <%= if reference.description do %>
                              <p class="text-gray-300 text-sm mt-1">{reference.description}</p>
                            <% end %>
                          </div>
                        </li>
                      <% end %>
                    </ol>
                  </div>
                </section>
              <% end %>
            </div>
            
    <!-- Sidebar -->
            <div class="lg:col-span-1 space-y-8">
              
    <!-- Quick Stats -->
              <div class="bg-gray-800 rounded-lg p-6">
                <h3 class="text-lg font-semibold text-white mb-4">Quick Stats</h3>
                <div class="space-y-4">
                  <div class="flex justify-between items-center">
                    <span class="text-gray-400">Domain</span>
                    <span class="text-white font-medium">{@term.domain}</span>
                  </div>
                  <div class="flex justify-between items-center">
                    <span class="text-gray-400">Complexity</span>
                    <span class="text-white font-medium">{String.capitalize(@term.complexity)}</span>
                  </div>
                  <div class="flex justify-between items-center">
                    <span class="text-gray-400">Related Terms</span>
                    <span class="text-white font-medium">{@related_terms_count}</span>
                  </div>
                  <%= if is_list(@term.tags) && @term.tags != [] do %>
                    <div class="flex justify-between items-center">
                      <span class="text-gray-400">Tags</span>
                      <span class="text-white font-medium">{length(@term.tags)}</span>
                    </div>
                  <% end %>
                </div>
              </div>
              
    <!-- Related Terms -->
              <%= if @related_terms != [] do %>
                <div class="bg-gray-800 rounded-lg p-6">
                  <h3 class="text-lg font-semibold text-white mb-4">Related Terms</h3>
                  <div class="space-y-3">
                    <%= for term <- Enum.take(@related_terms, 8) do %>
                      <a
                        href={"/glossary/#{term.id}"}
                        class="block p-3 bg-gray-700 hover:bg-gray-600 rounded-md transition-colors"
                      >
                        <div class="font-medium text-white">{term.title}</div>
                        <div class="text-sm text-gray-400">{term.domain}</div>
                      </a>
                    <% end %>
                    <%= if @related_terms_count > 8 do %>
                      <a href={"/glossary?domain=#{@term.domain}"} class="text-indigo-400 hover:text-indigo-300 text-sm">
                        View all related terms →
                      </a>
                    <% end %>
                  </div>
                </div>
              <% end %>
              
    <!-- Tags -->
              <%= if is_list(@term.tags) && @term.tags != [] do %>
                <div class="bg-gray-800 rounded-lg p-6">
                  <h3 class="text-lg font-semibold text-white mb-4">Tags</h3>
                  <div class="flex flex-wrap gap-2">
                    <%= for tag <- @term.tags do %>
                      <a
                        href={"/glossary?search=#{tag}"}
                        class="inline-flex items-center px-3 py-1 rounded-full text-sm font-medium bg-gray-700 text-gray-300 hover:bg-gray-600 hover:text-white transition-colors"
                      >
                        #{tag}
                      </a>
                    <% end %>
                  </div>
                </div>
              <% end %>
              
    <!-- Social Sharing -->
              <div class="bg-gray-800 rounded-lg p-6">
                <h3 class="text-lg font-semibold text-white mb-4">Share This Term</h3>
                <div class="space-y-3">
                  <button
                    class="w-full flex items-center justify-center px-4 py-2 bg-blue-600 hover:bg-blue-700 text-white rounded-md transition-colors"
                    phx-click={
                      JS.dispatch("share-twitter",
                        detail: %{
                          text: "Check out this glossary term: #{@term.title}",
                          url: url(PrismaticWeb.Endpoint, ~p"/glossary/#{@term.id}")
                        }
                      )
                    }
                  >
                    <.icon name="hero-share" class="w-4 h-4 mr-2" /> Share on Twitter
                  </button>

                  <button
                    class="w-full flex items-center justify-center px-4 py-2 bg-indigo-600 hover:bg-indigo-700 text-white rounded-md transition-colors"
                    phx-click={
                      JS.dispatch("copy-link",
                        detail: %{
                          url: url(PrismaticWeb.Endpoint, ~p"/glossary/#{@term.id}")
                        }
                      )
                    }
                  >
                    <.icon name="hero-link" class="w-4 h-4 mr-2" /> Copy Link
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    <% end %>
    """
  end

  # Private helper functions

  defp load_term_analytics(socket, term) do
    all_terms = GlossaryContext.list_glossary_terms([])
    complexity_counts = Enum.frequencies_by(all_terms, & &1.complexity)
    domain_counts = Enum.frequencies_by(all_terms, & &1.domain)

    analytics_data = %{
      domain_distribution: build_domain_distribution(domain_counts, term.domain),
      complexity_distribution: build_complexity_distribution(complexity_counts)
    }

    assign(socket, :analytics_data, analytics_data)
  end

  defp load_interconnections(socket, term) do
    raw_interconnections = GlossaryContext.get_term_interconnections(term.id)

    # Transform context format (target_id/target_title) to JS hook format (from/to/label)
    interconnections =
      Enum.map(raw_interconnections, fn conn ->
        %{
          from: term.id,
          to: Map.get(conn, :target_id),
          label: Map.get(conn, :target_title, ""),
          type: Map.get(conn, :relationship_type, "related"),
          strength: Map.get(conn, :strength, 0.5)
        }
      end)

    related_terms = GlossaryContext.get_related_terms(term.id)

    socket
    |> assign(:interconnections, interconnections)
    |> assign(:related_terms, related_terms)
    |> assign(:related_terms_count, length(related_terms))
  end

  defp load_cross_system_resources(socket, term) do
    cross_system = GlossaryContext.get_cross_system_resources(term.id)

    # Extract topics from academy_courses structure
    academy_courses =
      cross_system
      |> Map.get(:academy_courses, %{})
      |> Map.get(:topics, [])

    # Labs exercises - for now return empty list as this system is not fully implemented
    labs_exercises = []
    references = extract_references_from(term.id, cross_system)

    socket
    |> assign(:academy_courses, academy_courses)
    |> assign(:academy_courses_count, length(academy_courses))
    |> assign(:labs_exercises, labs_exercises)
    |> assign(:labs_exercises_count, length(labs_exercises))
    |> assign(:references, references)
  end

  defp build_domain_distribution(domain_counts, current_domain) do
    {labels, data} =
      domain_counts
      |> Enum.sort_by(fn {_k, v} -> v end, :desc)
      |> Enum.take(8)
      |> Enum.unzip()

    labels = Enum.map(labels, &humanize_label/1)

    colors =
      domain_counts
      |> Map.keys()
      |> Enum.take(8)
      |> Enum.map(fn domain ->
        if domain == current_domain,
          do: "rgba(99, 102, 241, 0.8)",
          else: "rgba(99, 102, 241, 0.3)"
      end)

    %{
      labels: labels,
      datasets: [
        %{label: "Terms per Domain", data: data, backgroundColor: colors, borderWidth: 0}
      ]
    }
  end

  defp build_complexity_distribution(complexity_counts) do
    levels = ["beginner", "intermediate", "advanced", "expert"]
    data = Enum.map(levels, fn level -> Map.get(complexity_counts, level, 0) end)

    %{
      labels: ["Beginner", "Intermediate", "Advanced", "Expert"],
      datasets: [
        %{
          data: data,
          backgroundColor: [
            "rgba(34, 197, 94, 0.8)",
            "rgba(59, 130, 246, 0.8)",
            "rgba(245, 158, 11, 0.8)",
            "rgba(239, 68, 68, 0.8)"
          ],
          borderWidth: 0
        }
      ]
    }
  end

  defp extract_references_from(term_id, cross_system) do
    api_ref = %{
      title: "API Reference - #{term_id}",
      url: "/api/v1/glossary/#{term_id}",
      author: nil,
      description: "JSON API endpoint for this glossary term"
    }

    academy_refs =
      cross_system
      |> Map.get(:academy_courses, %{})
      |> Map.get(:topics, [])
      |> Enum.take(3)
      |> Enum.map(fn topic ->
        %{
          title: Map.get(topic, :title, "Academy Topic"),
          url: "/academy/courses/#{Map.get(topic, :slug, "")}",
          author: nil,
          description: "Related Academy learning resource"
        }
      end)

    [api_ref | academy_refs]
  end

  defp humanize_label(nil), do: "Unknown"

  defp humanize_label(label) when is_binary(label) do
    label |> String.replace(~r/[_-]/, " ") |> String.split(" ") |> Enum.map_join(" ", &String.capitalize/1)
  end

  defp humanize_label(label), do: to_string(label)

  defp complexity_badge_classes(complexity) do
    case complexity do
      "beginner" -> "bg-green-500/20 text-green-300"
      "intermediate" -> "bg-blue-500/20 text-blue-300"
      "advanced" -> "bg-orange-500/20 text-orange-300"
      "expert" -> "bg-red-500/20 text-red-300"
      _ -> "bg-white/[0.05] text-gray-300"
    end
  end

  defp has_rendered_content?({:safe, content}) when is_list(content), do: content != []
  defp has_rendered_content?({:safe, content}) when is_binary(content), do: content != ""
  defp has_rendered_content?(content) when is_binary(content), do: content != ""
  defp has_rendered_content?(_), do: false

  defp format_date(date_string) when is_binary(date_string) and date_string != "" do
    case Date.from_iso8601(date_string) do
      {:ok, date} ->
        days_ago = Date.diff(Date.utc_today(), date)

        cond do
          days_ago == 0 -> "today"
          days_ago == 1 -> "yesterday"
          days_ago < 7 -> "#{days_ago} days ago"
          days_ago < 30 -> "#{div(days_ago, 7)} weeks ago"
          days_ago < 365 -> "#{div(days_ago, 30)} months ago"
          true -> date_string
        end

      {:error, _} ->
        date_string
    end
  end

  defp format_date(_), do: "recently"
end
