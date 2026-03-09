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

  @impl true
  @spec mount(map(), map(), Socket.t()) :: {:ok, Socket.t()}
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Glossary Term")
      |> assign(:term, nil)
      |> assign(:related_terms, [])
      |> assign(:academy_courses, [])
      |> assign(:labs_exercises, [])
      |> assign(:interconnections, [])
      |> assign(:analytics_data, %{})
      |> assign(:references, [])
      |> assign(:loading, true)

    {:ok, socket}
  end

  @impl true
  @spec handle_params(map(), String.t(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_params(%{"slug" => slug}, _uri, socket) do
    case GlossaryContext.get_glossary_term_by_slug(slug) do
      {:ok, term} ->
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
        socket =
          socket
          |> put_flash(:error, "Term '#{slug}' not found")
          |> redirect(to: "/glossary")

        {:noreply, socket}
    end
  end

  @impl true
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
        <%= Jason.encode!(%{
          "@context" => "https://schema.org",
          "@type" => "DefinedTerm",
          "name" => @term.title,
          "description" => @term.description,
          "inDefinedTermSet" => %{
            "@type" => "DefinedTermSet",
            "name" => "Prismatic Platform Glossary",
            "description" => "Comprehensive terminology and concepts for the Prismatic Platform"
          },
          "url" => url(PrismaticWeb.Endpoint, ~p"/glossary/#{@term.id}"),
          "dateModified" => to_string(@term.date_updated),
          "publisher" => %{
            "@type" => "Organization",
            "name" => "Prismatic Platform"
          }
        }) %>
      </script>
      
    <!-- Main Content -->
      <div class="min-h-screen bg-gray-900 text-white" id="glossary-term-page" phx-hook="SocialSharing">
        <!-- Breadcrumb Navigation -->
        <nav class="bg-gray-800 border-b border-gray-700">
          <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
            <ol class="flex items-center space-x-4 py-4">
              <li>
                <div class="flex items-center">
                  <a href="/glossary" class="text-gray-400 hover:text-white text-sm font-medium">
                    Glossary
                  </a>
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
              <h1 class="text-4xl font-bold text-white sm:text-5xl md:text-6xl">
                {@term.title}
              </h1>

              <div class="mt-6 flex flex-wrap justify-center gap-4">
                <!-- Domain Badge -->
                <span class="inline-flex items-center px-4 py-2 rounded-full text-sm font-medium bg-indigo-100 text-indigo-800">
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
                <span class="inline-flex items-center px-4 py-2 rounded-full text-sm font-medium bg-gray-100 text-gray-800">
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
                  class="inline-flex items-center px-6 py-3 border border-gray-300 text-base font-medium rounded-md text-gray-700 bg-white hover:bg-gray-50 transition-colors"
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
                <h2 class="text-2xl font-bold text-white mb-6 flex items-center">
                  <.icon name="hero-document-text" class="w-6 h-6 mr-3" /> Definition
                </h2>
                <.prose_content size={:lg}>
                  <%= if has_rendered_content?(@term.rendered_content) do %>
                    {@term.rendered_content}
                  <% else %>
                    <p class="text-gray-300 leading-relaxed">{@term.description}</p>
                  <% end %>
                </.prose_content>
              </section>
              
    <!-- Analytics Visualization -->
              <section>
                <h2 class="text-2xl font-bold text-white mb-6 flex items-center">
                  <.icon name="hero-chart-bar" class="w-6 h-6 mr-3" /> Term Analytics
                </h2>
                <div class="grid grid-cols-1 md:grid-cols-2 gap-6">
                  <!-- Usage Trends Chart -->
                  <div class="bg-gray-800 rounded-lg p-6">
                    <h3 class="text-lg font-semibold text-white mb-4">Usage Trends</h3>
                    <canvas
                      id="usage-trends-chart"
                      phx-hook="TermAnalyticsChart"
                      data-chart-type="line"
                      data-chart-data={Jason.encode!(@analytics_data.usage_trends || %{})}
                      class="w-full h-64"
                    >
                    </canvas>
                  </div>
                  
    <!-- Complexity Distribution -->
                  <div class="bg-gray-800 rounded-lg p-6">
                    <h3 class="text-lg font-semibold text-white mb-4">Complexity Distribution</h3>
                    <canvas
                      id="complexity-chart"
                      phx-hook="TermAnalyticsChart"
                      data-chart-type="doughnut"
                      data-chart-data={Jason.encode!(@analytics_data.complexity_distribution || %{})}
                      class="w-full h-64"
                    >
                    </canvas>
                  </div>
                </div>
              </section>
              
    <!-- Interconnections Network -->
              <section>
                <h2 class="text-2xl font-bold text-white mb-6 flex items-center">
                  <.icon name="hero-share" class="w-6 h-6 mr-3" /> Interconnections Network
                </h2>
                <div class="bg-gray-800 rounded-lg p-6">
                  <div
                    id="interconnections-chart"
                    phx-hook="InterconnectionsNetwork"
                    data-interconnections={Jason.encode!(@interconnections)}
                    data-current-term={@term.id}
                    class="w-full h-96"
                  >
                  </div>
                  <p class="text-sm text-gray-400 mt-4 text-center">
                    Interactive network showing relationships between terms. Click nodes to explore connected concepts.
                  </p>
                </div>
              </section>
              
    <!-- Cross-System Integration -->
              <section>
                <h2 class="text-2xl font-bold text-white mb-6 flex items-center">
                  <.icon name="hero-squares-plus" class="w-6 h-6 mr-3" /> Platform Integration
                </h2>
                <div class="grid grid-cols-1 md:grid-cols-3 gap-6">
                  
    <!-- Academy Integration -->
                  <%= if length(@academy_courses) > 0 do %>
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
                        <%= if length(@academy_courses) > 3 do %>
                          <a href={"/academy?search=#{@term.title}"} class="text-emerald-400 hover:text-emerald-300 text-sm">
                            View all {length(@academy_courses)} related courses →
                          </a>
                        <% end %>
                      </div>
                    </div>
                  <% end %>
                  
    <!-- Labs Integration -->
                  <%= if length(@labs_exercises) > 0 do %>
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
                        <%= if length(@labs_exercises) > 3 do %>
                          <a href={"/labs?search=#{@term.title}"} class="text-cyan-400 hover:text-cyan-300 text-sm">
                            View all {length(@labs_exercises)} exercises →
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
              <%= if length(@references) > 0 do %>
                <section>
                  <h2 class="text-2xl font-bold text-white mb-6 flex items-center">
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
                    <span class="text-white font-medium">{length(@related_terms)}</span>
                  </div>
                  <%= if is_list(@term.tags) and length(@term.tags) > 0 do %>
                    <div class="flex justify-between items-center">
                      <span class="text-gray-400">Tags</span>
                      <span class="text-white font-medium">{length(@term.tags)}</span>
                    </div>
                  <% end %>
                </div>
              </div>
              
    <!-- Related Terms -->
              <%= if length(@related_terms) > 0 do %>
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
                    <%= if length(@related_terms) > 8 do %>
                      <a href={"/glossary?domain=#{@term.domain}"} class="text-indigo-400 hover:text-indigo-300 text-sm">
                        View all related terms →
                      </a>
                    <% end %>
                  </div>
                </div>
              <% end %>
              
    <!-- Tags -->
              <%= if is_list(@term.tags) and length(@term.tags) > 0 do %>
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

  defp load_term_analytics(socket, _term) do
    analytics_data = %{
      usage_trends: generate_usage_trends(),
      complexity_distribution: generate_complexity_distribution(),
      domain_analytics: %{}
    }

    assign(socket, :analytics_data, analytics_data)
  end

  defp load_interconnections(socket, term) do
    related_terms = GlossaryContext.get_related_terms(term.id)

    # Build edge data for D3.js force-directed graph (from/to format)
    interconnections =
      Enum.map(related_terms, fn related ->
        %{
          from: term.id,
          to: related.id,
          label: related.title,
          type: "related",
          domain: related.domain,
          strength: 1
        }
      end)

    socket
    |> assign(:interconnections, interconnections)
    |> assign(:related_terms, related_terms)
  end

  defp load_cross_system_resources(socket, term) do
    cross_system = GlossaryContext.get_cross_system_resources(term.id)

    # Extract topics from academy_courses structure
    academy_courses =
      cross_system
      |> Map.get(:academy_courses, %{})
      |> Map.get(:topics, [])

    # Build labs exercises from term context (domain-based lab suggestions)
    labs_exercises = build_labs_suggestions(term)
    references = extract_references(term)

    socket
    |> assign(:academy_courses, academy_courses)
    |> assign(:labs_exercises, labs_exercises)
    |> assign(:references, references)
  end

  defp generate_usage_trends do
    # Generate real analytics from glossary data
    all_terms = GlossaryContext.list_glossary_terms()

    # Group terms by domain for trend analysis
    domain_counts =
      all_terms
      |> Enum.group_by(& &1.domain)
      |> Enum.map(fn {domain, terms} -> {domain, length(terms)} end)
      |> Enum.sort_by(fn {_, count} -> count end, :desc)
      |> Enum.take(6)

    labels = Enum.map(domain_counts, fn {domain, _} -> String.capitalize(domain) end)
    data = Enum.map(domain_counts, fn {_, count} -> count end)

    %{
      labels: labels,
      datasets: [
        %{
          label: "Terms by Domain",
          data: data,
          borderColor: "rgb(99, 102, 241)",
          backgroundColor: "rgba(99, 102, 241, 0.2)",
          tension: 0.3
        }
      ]
    }
  end

  defp generate_complexity_distribution do
    # Generate real complexity distribution from glossary data
    all_terms = GlossaryContext.list_glossary_terms()

    complexity_counts =
      all_terms
      |> Enum.group_by(& &1.complexity)
      |> Enum.map(fn {complexity, terms} ->
        {complexity || "unknown", length(terms)}
      end)
      |> Enum.into(%{})

    # Ensure all complexity levels are represented
    default_complexities = %{
      "beginner" => 0,
      "intermediate" => 0,
      "advanced" => 0,
      "expert" => 0
    }

    final_counts = Map.merge(default_complexities, complexity_counts)

    labels = ["Beginner", "Intermediate", "Advanced", "Expert"]
    data = [
      Map.get(final_counts, "beginner", 0),
      Map.get(final_counts, "intermediate", 0),
      Map.get(final_counts, "advanced", 0),
      Map.get(final_counts, "expert", 0)
    ]

    %{
      labels: labels,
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

  defp build_labs_suggestions(term) do
    domain = term.domain || ""
    tags = term.tags || []

    lab_types =
      cond do
        String.contains?(domain, "security") or "security" in tags ->
          [%{id: "security-analysis", title: "Security Analysis Lab", type: "playbook", duration: "30 min"}]

        String.contains?(domain, "osint") or "osint" in tags ->
          [%{id: "osint-investigation", title: "OSINT Investigation Lab", type: "blackboard", duration: "45 min"}]

        String.contains?(domain, "data") or "data-science" in tags ->
          [%{id: "data-analysis", title: "Data Analysis Lab", type: "jupyter", duration: "40 min"}]

        true ->
          []
      end

    lab_types
  end

  defp extract_references(term) do
    base_refs = [
      %{
        title: "Prismatic Glossary",
        url: "/glossary",
        author: "Prismatic Platform",
        description: "Browse all #{term.domain || "platform"} terminology"
      }
    ]

    academy_ref =
      if term.domain do
        [
          %{
            title: "Academy: #{String.capitalize(term.domain || "General")} Courses",
            url: "/academy?category=#{term.domain}",
            author: nil,
            description: "Interactive courses related to #{term.title}"
          }
        ]
      else
        []
      end

    base_refs ++ academy_ref
  end

  defp complexity_badge_classes(complexity) do
    case complexity do
      "beginner" -> "bg-green-100 text-green-800"
      "intermediate" -> "bg-blue-100 text-blue-800"
      "advanced" -> "bg-orange-100 text-orange-800"
      "expert" -> "bg-red-100 text-red-800"
      _ -> "bg-gray-100 text-gray-800"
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
