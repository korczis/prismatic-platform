defmodule PrismaticWeb.Lab.GlossaryLiveComponents do
  @moduledoc """
  Interactive components for the Glossary Lab system.

  Provides specialized LiveView components for:
  - Advanced term search with real-time filtering
  - Cross-reference integrity testing and validation
  - Quality analysis with content scoring
  - Network visualization with D3.js integration
  - Performance benchmarking and profiling
  - Comprehensive integrity checking
  """

  use Phoenix.Component

  import PrismaticWeb.CoreComponents

  # ---------------------------------------------------------------------------
  # Public tab components
  # ---------------------------------------------------------------------------

  def search_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Advanced Search Interface -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white flex items-center">
              <span class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-indigo-500/10 mr-3">
                <.icon name="hero-magnifying-glass" class="w-4 h-4 text-indigo-400" />
              </span>
              Term Search & Discovery
            </h2>
            <p class="text-sm text-gray-400 mt-1 ml-11">
              Advanced search with real-time filtering and content analysis
            </p>
          </div>

          <%= if @analysis_state.loading do %>
            <div class="flex items-center px-3 py-1.5 rounded-lg bg-indigo-500/10 text-indigo-400">
              <div class="animate-spin rounded-full h-4 w-4 border-2 border-indigo-400/30 border-t-indigo-400 mr-2"></div>
              <span class="text-sm font-medium">Searching...</span>
            </div>
          <% end %>
        </div>
        
    <!-- Search Form -->
        <form phx-submit="search_terms" phx-change="update_search" class="space-y-4">
          <!-- Main Search Input -->
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <div class="lg:col-span-2">
              <label for="search_query" class="block text-sm font-medium text-gray-300 mb-2">
                Search Terms
              </label>
              <div class="relative">
                <div class="absolute inset-y-0 left-0 pl-4 flex items-center pointer-events-none">
                  <.icon name="hero-magnifying-glass" class="w-5 h-5 text-gray-500" />
                </div>
                <input
                  type="text"
                  id="search_query"
                  name="query"
                  value={@search_query}
                  placeholder="Search by title, description, keywords..."
                  class="w-full pl-12 pr-4 py-3 bg-white/5 border border-white/10 rounded-lg text-white placeholder-gray-500 focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
                  autocomplete="off"
                />
              </div>
            </div>

            <div class="flex items-end">
              <button
                type="submit"
                disabled={@analysis_state.loading}
                class="w-full px-6 py-3 bg-gradient-to-r from-indigo-600 to-indigo-500 hover:from-indigo-500 hover:to-indigo-400 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg font-medium transition-all flex items-center justify-center shadow-lg shadow-indigo-500/20"
              >
                <.icon name="hero-magnifying-glass" class="w-5 h-5 mr-2" /> Search
              </button>
            </div>
          </div>
          
    <!-- Advanced Filters -->
          <div class="grid grid-cols-2 lg:grid-cols-5 gap-4">
            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">Category</label>
              <select
                name="category"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
              >
                <option value="all">All Categories</option>
                <option value="architecture">Architecture</option>
                <option value="security">Security</option>
                <option value="storage">Storage</option>
                <option value="osint">OSINT</option>
                <option value="quality">Quality</option>
                <option value="agents">Agents</option>
                <option value="epistemic">Epistemic</option>
              </select>
            </div>

            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">Complexity</label>
              <select
                name="complexity"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
              >
                <option value="all">All Levels</option>
                <option value="basic">Basic</option>
                <option value="intermediate">Intermediate</option>
                <option value="advanced">Advanced</option>
                <option value="expert">Expert</option>
              </select>
            </div>

            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">Domain</label>
              <select
                name="domain"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
              >
                <option value="all">All Domains</option>
                <option value="agent-systems">Agent Systems</option>
                <option value="security-operations">Security Operations</option>
                <option value="storage-systems">Storage Systems</option>
                <option value="osint-intelligence">OSINT Intelligence</option>
              </select>
            </div>

            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">BEAM Related</label>
              <select
                name="beam_related"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
              >
                <option value="all">All</option>
                <option value="true">BEAM Only</option>
                <option value="false">Non-BEAM</option>
              </select>
            </div>

            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">Security</label>
              <select
                name="security_relevant"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-indigo-500 focus:border-transparent transition-all"
              >
                <option value="all">All</option>
                <option value="true">Security Terms</option>
                <option value="false">Non-Security</option>
              </select>
            </div>
          </div>
        </form>
      </div>
      
    <!-- Search Results -->
      <%= if @analysis_state.result do %>
        <.search_results_display results={@analysis_state.result} selected_terms={@selected_terms} />
      <% end %>

      <%= if @analysis_state.error do %>
        <.error_display error={@analysis_state.error} />
      <% end %>
    </div>
    """
  end

  def cross_reference_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Cross-Reference Testing Interface -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white flex items-center">
              <span class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-purple-500/10 mr-3">
                <.icon name="hero-link" class="w-4 h-4 text-purple-400" />
              </span>
              Cross-Reference Integrity
            </h2>
            <p class="text-sm text-gray-400 mt-1 ml-11">
              Test and validate cross-reference links between glossary terms
            </p>
          </div>
        </div>
        
    <!-- Term Selection for Testing -->
        <div class="space-y-4">
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-3">
              Select Term to Test
              <span class="ml-2 inline-flex items-center px-2 py-0.5 rounded-full text-xs font-medium bg-purple-500/10 text-purple-300">
                {length(@selected_terms)} selected
              </span>
            </label>

            <%= if @selected_terms == [] do %>
              <div class="text-center py-12 rounded-lg border border-dashed border-white/10 bg-white/[0.02]">
                <.icon name="hero-link" class="w-12 h-12 mx-auto mb-3 text-gray-600" />
                <p class="text-gray-400 font-medium">No terms selected</p>
                <p class="text-sm text-gray-500 mt-1">Select terms from the Search tab to test their cross-references</p>
              </div>
            <% else %>
              <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
                <%= for term_id <- @selected_terms do %>
                  <div class="bg-white/5 rounded-lg p-4 border border-white/5 hover:border-purple-500/30 transition-all group">
                    <div class="flex items-center justify-between mb-3">
                      <span class="text-white font-medium truncate mr-2">{term_id}</span>
                      <button
                        phx-click="test_cross_references"
                        phx-value-term_id={term_id}
                        disabled={@analysis_state.loading}
                        class="px-3 py-1.5 bg-purple-600 hover:bg-purple-500 disabled:opacity-50 disabled:cursor-not-allowed text-white text-xs font-medium rounded-md transition-colors flex items-center shrink-0"
                      >
                        <.icon name="hero-play" class="w-3 h-3 mr-1" /> Test Links
                      </button>
                    </div>

                    <%= if @analysis_state.term_id == term_id and @analysis_state.loading do %>
                      <div class="flex items-center text-purple-400 text-sm bg-purple-500/5 rounded-md px-3 py-2">
                        <div class="animate-spin rounded-full h-3 w-3 border-2 border-purple-400/30 border-t-purple-400 mr-2">
                        </div>
                        <span class="font-medium">Testing references...</span>
                      </div>
                    <% else %>
                      <div class="h-1.5 w-full bg-white/5 rounded-full overflow-hidden">
                        <div
                          class="h-full bg-purple-500/30 rounded-full group-hover:bg-purple-500/50 transition-colors"
                          style="width: 0%"
                        >
                        </div>
                      </div>
                    <% end %>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
          
    <!-- Batch Testing Options -->
          <div class="flex items-center justify-between pt-4 border-t border-white/10">
            <div class="flex items-center space-x-3">
              <button
                phx-click="test_all_cross_references"
                disabled={@selected_terms == [] or @analysis_state.loading}
                class="px-4 py-2.5 bg-gradient-to-r from-blue-600 to-blue-500 hover:from-blue-500 hover:to-blue-400 disabled:opacity-50 disabled:cursor-not-allowed text-white text-sm font-medium rounded-lg transition-all flex items-center shadow-lg shadow-blue-500/10"
              >
                <.icon name="hero-play" class="w-4 h-4 mr-2" /> Test All Selected
              </button>

              <button
                phx-click="test_random_sample"
                disabled={@analysis_state.loading}
                class="px-4 py-2.5 bg-gradient-to-r from-green-600 to-green-500 hover:from-green-500 hover:to-green-400 disabled:opacity-50 disabled:cursor-not-allowed text-white text-sm font-medium rounded-lg transition-all flex items-center shadow-lg shadow-green-500/10"
              >
                <.icon name="hero-sparkles" class="w-4 h-4 mr-2" /> Test Random Sample
              </button>
            </div>

            <div class="flex items-center text-sm text-gray-400">
              <.icon name="hero-link" class="w-4 h-4 mr-1.5 text-gray-500" /> Total cross-references:
              <span class="font-semibold text-gray-300 ml-1">1,847</span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Cross-Reference Results -->
      <%= if @analysis_state.result do %>
        <.cross_reference_results_display results={@analysis_state.result} />
      <% end %>

      <%= if @analysis_state.error do %>
        <.error_display error={@analysis_state.error} />
      <% end %>
    </div>
    """
  end

  def quality_analysis_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Quality Analysis Interface -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white flex items-center">
              <span class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-green-500/10 mr-3">
                <.icon name="hero-shield-check" class="w-4 h-4 text-green-400" />
              </span>
              Content Quality Analysis
            </h2>
            <p class="text-sm text-gray-400 mt-1 ml-11">
              Analyze and validate content quality across glossary terms
            </p>
          </div>

          <%= if @analysis_state.loading do %>
            <div class="flex items-center px-3 py-1.5 rounded-lg bg-green-500/10 text-green-400">
              <div class="animate-spin rounded-full h-4 w-4 border-2 border-green-400/30 border-t-green-400 mr-2"></div>
              <span class="text-sm font-medium">Analyzing...</span>
            </div>
          <% end %>
        </div>
        
    <!-- Quality Analysis Controls -->
        <form phx-submit="validate_quality" class="space-y-4">
          <div class="grid grid-cols-1 lg:grid-cols-3 gap-4">
            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">Batch Size</label>
              <select
                name="batch_size"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-green-500 focus:border-transparent transition-all"
              >
                <option value="5">5 terms</option>
                <option value="10" selected>10 terms</option>
                <option value="25">25 terms</option>
                <option value="50">50 terms</option>
                <option value="100">100 terms</option>
              </select>
            </div>

            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-2">Analysis Type</label>
              <select
                name="analysis_type"
                class="w-full px-3 py-2.5 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-green-500 focus:border-transparent transition-all"
              >
                <option value="comprehensive">Comprehensive</option>
                <option value="content_only">Content Only</option>
                <option value="metadata_only">Metadata Only</option>
                <option value="cross_refs_only">Cross-refs Only</option>
              </select>
            </div>

            <div class="flex items-end">
              <button
                type="submit"
                disabled={@analysis_state.loading}
                class="w-full px-6 py-3 bg-gradient-to-r from-green-600 to-emerald-500 hover:from-green-500 hover:to-emerald-400 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg font-medium transition-all flex items-center justify-center shadow-lg shadow-green-500/20"
              >
                <.icon name="hero-shield-check" class="w-5 h-5 mr-2" /> Analyze Quality
              </button>
            </div>
          </div>
          
    <!-- Quality Metrics Summary -->
          <%= if @quality_metrics != %{} do %>
            <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 pt-4 border-t border-white/10">
              <.quality_metric_card
                title="Content Score"
                value={Map.get(@quality_metrics, :content_score, 0)}
                max_value={100}
                color="green"
                icon="hero-document-text"
              />
              <.quality_metric_card
                title="Completeness"
                value={Map.get(@quality_metrics, :completeness, 0)}
                max_value={100}
                color="blue"
                icon="hero-check-badge"
              />
              <.quality_metric_card
                title="Cross-ref Integrity"
                value={Map.get(@quality_metrics, :cross_ref_integrity, 0)}
                max_value={100}
                color="purple"
                icon="hero-link"
              />
              <.quality_metric_card
                title="Metadata Quality"
                value={Map.get(@quality_metrics, :metadata_quality, 0)}
                max_value={100}
                color="amber"
                icon="hero-tag"
              />
            </div>
          <% end %>
        </form>
      </div>
      
    <!-- Quality Analysis Results -->
      <%= if @analysis_state.result do %>
        <.quality_analysis_results_display results={@analysis_state.result} />
      <% end %>

      <%= if @analysis_state.error do %>
        <.error_display error={@analysis_state.error} />
      <% end %>
    </div>
    """
  end

  def network_visualization_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Network Visualization Controls -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white flex items-center">
              <span class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-cyan-500/10 mr-3">
                <.icon name="hero-squares-2x2" class="w-4 h-4 text-cyan-400" />
              </span>
              Term Network Visualization
            </h2>
            <p class="text-sm text-gray-400 mt-1 ml-11">
              Interactive network view of term relationships and cross-references
            </p>
          </div>

          <div class="flex items-center space-x-3">
            <%= if @analysis_state.loading do %>
              <div class="flex items-center px-3 py-1.5 rounded-lg bg-cyan-500/10 text-cyan-400">
                <div class="animate-spin rounded-full h-4 w-4 border-2 border-cyan-400/30 border-t-cyan-400 mr-2"></div>
                <span class="text-sm font-medium">Building network...</span>
              </div>
            <% end %>

            <button
              phx-click="analyze_network"
              disabled={@analysis_state.loading}
              class="px-4 py-2.5 bg-gradient-to-r from-cyan-600 to-cyan-500 hover:from-cyan-500 hover:to-cyan-400 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg text-sm font-medium transition-all flex items-center shadow-lg shadow-cyan-500/20"
            >
              <.icon name="hero-squares-2x2" class="w-4 h-4 mr-2" /> Analyze Network
            </button>
          </div>
        </div>
        
    <!-- Network Statistics -->
        <%= if @network_data.nodes != [] do %>
          <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mb-6">
            <.network_stat_card
              title="Nodes"
              value={length(@network_data.nodes)}
              icon="hero-square-3-stack-3d"
              color="cyan"
            />
            <.network_stat_card
              title="Links"
              value={length(@network_data.links)}
              icon="hero-link"
              color="blue"
            />
            <.network_stat_card
              title="Clusters"
              value={Map.get(@network_data, :cluster_count, 0)}
              icon="hero-squares-2x2"
              color="green"
            />
            <.network_stat_card
              title="Isolated Nodes"
              value={Map.get(@network_data, :isolated_count, 0)}
              icon="hero-exclamation-triangle"
              color="amber"
            />
          </div>
        <% end %>
        
    <!-- Visualization Controls -->
        <div class="flex items-center justify-between p-4 bg-white/[0.02] rounded-lg border border-white/5">
          <div class="flex items-center space-x-4">
            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-1.5">Layout</label>
              <select class="px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-cyan-500 focus:border-transparent transition-all">
                <option value="force">Force-Directed</option>
                <option value="circular">Circular</option>
                <option value="hierarchical">Hierarchical</option>
              </select>
            </div>

            <div>
              <label class="block text-xs font-medium text-gray-400 uppercase tracking-wider mb-1.5">Filter</label>
              <select class="px-3 py-2 bg-white/5 border border-white/10 rounded-lg text-white text-sm focus:ring-2 focus:ring-cyan-500 focus:border-transparent transition-all">
                <option value="all">All Terms</option>
                <option value="high_connectivity">High Connectivity</option>
                <option value="central_nodes">Central Nodes</option>
                <option value="isolated">Isolated Terms</option>
              </select>
            </div>
          </div>

          <div class="flex items-center space-x-1.5">
            <button
              class="p-2 bg-white/5 hover:bg-white/10 rounded-lg text-gray-400 hover:text-white transition-all"
              title="Zoom In"
            >
              <.icon name="hero-magnifying-glass-plus" class="w-4 h-4" />
            </button>
            <button
              class="p-2 bg-white/5 hover:bg-white/10 rounded-lg text-gray-400 hover:text-white transition-all"
              title="Zoom Out"
            >
              <.icon name="hero-magnifying-glass-minus" class="w-4 h-4" />
            </button>
            <button
              class="p-2 bg-white/5 hover:bg-white/10 rounded-lg text-gray-400 hover:text-white transition-all"
              title="Reset View"
            >
              <.icon name="hero-arrow-path" class="w-4 h-4" />
            </button>
          </div>
        </div>
      </div>
      
    <!-- Network Visualization Canvas -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 overflow-hidden">
        <div id="network-visualization" class="w-full h-96 bg-gray-900/50" phx-hook="NetworkVisualization">
          <%= if @network_data.nodes == [] do %>
            <div class="flex items-center justify-center h-full">
              <div class="text-center">
                <div class="inline-flex items-center justify-center w-20 h-20 rounded-2xl bg-white/[0.03] border border-white/5 mb-4">
                  <.icon name="hero-squares-2x2" class="w-10 h-10 text-gray-600" />
                </div>
                <p class="text-gray-400 text-lg font-medium">Network Visualization</p>
                <p class="text-gray-500 text-sm mt-2 max-w-xs mx-auto">
                  Click "Analyze Network" to generate the interactive term relationship graph
                </p>
              </div>
            </div>
          <% end %>
        </div>
      </div>
      
    <!-- Network Analysis Results -->
      <%= if @analysis_state.result do %>
        <.network_analysis_results_display results={@analysis_state.result} />
      <% end %>

      <%= if @analysis_state.error do %>
        <.error_display error={@analysis_state.error} />
      <% end %>
    </div>
    """
  end

  def performance_testing_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Performance Testing Interface -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white flex items-center">
              <span class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-yellow-500/10 mr-3">
                <.icon name="hero-bolt" class="w-4 h-4 text-yellow-400" />
              </span>
              Performance Benchmarking
            </h2>
            <p class="text-sm text-gray-400 mt-1 ml-11">
              Benchmark search performance, load testing, and response times
            </p>
          </div>

          <%= if @analysis_state.loading do %>
            <div class="flex items-center px-3 py-1.5 rounded-lg bg-yellow-500/10 text-yellow-400">
              <div class="animate-spin rounded-full h-4 w-4 border-2 border-yellow-400/30 border-t-yellow-400 mr-2"></div>
              <span class="text-sm font-medium">Running benchmarks...</span>
            </div>
          <% end %>
        </div>
        
    <!-- Performance Test Controls -->
        <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <div class="bg-white/[0.02] rounded-lg border border-white/5 p-5 hover:border-yellow-500/20 transition-all group">
            <div class="flex items-center mb-3">
              <span class="inline-flex items-center justify-center w-10 h-10 rounded-lg bg-yellow-500/10 mr-3 group-hover:bg-yellow-500/20 transition-colors">
                <.icon name="hero-magnifying-glass" class="w-5 h-5 text-yellow-400" />
              </span>
              <h3 class="text-lg font-medium text-white">Search Performance</h3>
            </div>
            <p class="text-sm text-gray-400 mb-4">
              Test search response times across different query types and complexity levels
            </p>
            <button
              phx-click="run_search_benchmark"
              disabled={@analysis_state.loading}
              class="w-full px-4 py-2.5 bg-yellow-600 hover:bg-yellow-500 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg font-medium transition-colors flex items-center justify-center text-sm"
            >
              <.icon name="hero-play" class="w-4 h-4 mr-2" /> Run Benchmark
            </button>
          </div>

          <div class="bg-white/[0.02] rounded-lg border border-white/5 p-5 hover:border-orange-500/20 transition-all group">
            <div class="flex items-center mb-3">
              <span class="inline-flex items-center justify-center w-10 h-10 rounded-lg bg-orange-500/10 mr-3 group-hover:bg-orange-500/20 transition-colors">
                <.icon name="hero-bolt" class="w-5 h-5 text-orange-400" />
              </span>
              <h3 class="text-lg font-medium text-white">Load Testing</h3>
            </div>
            <p class="text-sm text-gray-400 mb-4">
              Simulate concurrent users and measure system throughput under pressure
            </p>
            <button
              phx-click="run_load_test"
              disabled={@analysis_state.loading}
              class="w-full px-4 py-2.5 bg-orange-600 hover:bg-orange-500 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg font-medium transition-colors flex items-center justify-center text-sm"
            >
              <.icon name="hero-play" class="w-4 h-4 mr-2" /> Run Load Test
            </button>
          </div>

          <div class="bg-white/[0.02] rounded-lg border border-white/5 p-5 hover:border-red-500/20 transition-all group">
            <div class="flex items-center mb-3">
              <span class="inline-flex items-center justify-center w-10 h-10 rounded-lg bg-red-500/10 mr-3 group-hover:bg-red-500/20 transition-colors">
                <.icon name="hero-cpu-chip" class="w-5 h-5 text-red-400" />
              </span>
              <h3 class="text-lg font-medium text-white">Memory Analysis</h3>
            </div>
            <p class="text-sm text-gray-400 mb-4">
              Analyze memory usage patterns and identify optimization opportunities
            </p>
            <button
              phx-click="run_memory_analysis"
              disabled={@analysis_state.loading}
              class="w-full px-4 py-2.5 bg-red-600 hover:bg-red-500 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg font-medium transition-colors flex items-center justify-center text-sm"
            >
              <.icon name="hero-play" class="w-4 h-4 mr-2" /> Run Analysis
            </button>
          </div>
        </div>
        
    <!-- Quick Performance Metrics -->
        <%= if @performance_data != %{} do %>
          <div class="grid grid-cols-2 lg:grid-cols-4 gap-4 mt-6 pt-6 border-t border-white/10">
            <.performance_metric_card
              title="Avg Response Time"
              value={"#{Map.get(@performance_data, :avg_response_time, 0)}ms"}
              change={Map.get(@performance_data, :response_time_change, 0)}
              color="green"
              icon="hero-clock"
            />
            <.performance_metric_card
              title="Throughput"
              value={"#{Map.get(@performance_data, :throughput, 0)} req/s"}
              change={Map.get(@performance_data, :throughput_change, 0)}
              color="blue"
              icon="hero-arrow-trending-up"
            />
            <.performance_metric_card
              title="Memory Usage"
              value={"#{Map.get(@performance_data, :memory_usage, 0)} MB"}
              change={Map.get(@performance_data, :memory_change, 0)}
              color="purple"
              icon="hero-cpu-chip"
            />
            <.performance_metric_card
              title="Error Rate"
              value={"#{Map.get(@performance_data, :error_rate, 0)}%"}
              change={Map.get(@performance_data, :error_rate_change, 0)}
              color="red"
              icon="hero-exclamation-triangle"
            />
          </div>
        <% end %>
      </div>
      
    <!-- Performance Results -->
      <%= if @analysis_state.result do %>
        <.performance_results_display results={@analysis_state.result} />
      <% end %>

      <%= if @analysis_state.error do %>
        <.error_display error={@analysis_state.error} />
      <% end %>
    </div>
    """
  end

  def integrity_check_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Integrity Check Interface -->
      <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
        <div class="flex items-center justify-between mb-6">
          <div>
            <h2 class="text-xl font-semibold text-white flex items-center">
              <span class="inline-flex items-center justify-center w-8 h-8 rounded-lg bg-red-500/10 mr-3">
                <.icon name="hero-shield-exclamation" class="w-4 h-4 text-red-400" />
              </span>
              System Integrity Verification
            </h2>
            <p class="text-sm text-gray-400 mt-1 ml-11">
              Comprehensive integrity checks for glossary system health
            </p>
          </div>

          <button
            phx-click="check_integrity"
            disabled={@analysis_state.loading}
            class="px-6 py-2.5 bg-gradient-to-r from-red-600 to-red-500 hover:from-red-500 hover:to-red-400 disabled:opacity-50 disabled:cursor-not-allowed text-white rounded-lg font-medium transition-all flex items-center shadow-lg shadow-red-500/20"
          >
            <%= if @analysis_state.loading do %>
              <div class="animate-spin rounded-full h-4 w-4 border-2 border-white/30 border-t-white mr-2"></div>
              Checking...
            <% else %>
              <.icon name="hero-shield-exclamation" class="w-5 h-5 mr-2" /> Run Integrity Check
            <% end %>
          </button>
        </div>
        
    <!-- Integrity Check Categories -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <div class="space-y-3">
            <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wider flex items-center">
              <.icon name="hero-document-text" class="w-4 h-4 mr-2 text-gray-500" /> Content Integrity
            </h3>
            <div class="space-y-2">
              <.integrity_check_item
                name="Missing Frontmatter Fields"
                status={get_check_status(@test_results, :missing_frontmatter)}
                description="Verify all required YAML frontmatter fields are present"
              />
              <.integrity_check_item
                name="Broken Cross-References"
                status={get_check_status(@test_results, :broken_cross_refs)}
                description="Check for invalid @/glossary/ links"
              />
              <.integrity_check_item
                name="Duplicate Term IDs"
                status={get_check_status(@test_results, :duplicate_ids)}
                description="Ensure no duplicate term identifiers exist"
              />
              <.integrity_check_item
                name="Content Completeness"
                status={get_check_status(@test_results, :content_completeness)}
                description="Verify minimum content length and structure"
              />
            </div>
          </div>

          <div class="space-y-3">
            <h3 class="text-sm font-semibold text-gray-300 uppercase tracking-wider flex items-center">
              <.icon name="hero-server-stack" class="w-4 h-4 mr-2 text-gray-500" /> System Integrity
            </h3>
            <div class="space-y-2">
              <.integrity_check_item
                name="File System Consistency"
                status={get_check_status(@test_results, :file_system)}
                description="Check file system structure and permissions"
              />
              <.integrity_check_item
                name="Index Synchronization"
                status={get_check_status(@test_results, :index_sync)}
                description="Verify search indexes are synchronized"
              />
              <.integrity_check_item
                name="Metadata Validation"
                status={get_check_status(@test_results, :metadata_validation)}
                description="Validate all metadata schemas and types"
              />
              <.integrity_check_item
                name="Performance Thresholds"
                status={get_check_status(@test_results, :performance_thresholds)}
                description="Ensure system meets performance requirements"
              />
            </div>
          </div>
        </div>
      </div>
      
    <!-- Integrity Check Results -->
      <%= if @analysis_state.result do %>
        <.integrity_check_results_display results={@analysis_state.result} />
      <% end %>

      <%= if @analysis_state.error do %>
        <.error_display error={@analysis_state.error} />
      <% end %>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Private helper components
  # ---------------------------------------------------------------------------

  defp search_results_display(assigns) do
    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/10 p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-semibold text-white flex items-center">
          <.icon name="hero-document-magnifying-glass" class="w-5 h-5 text-indigo-400 mr-2" /> Search Results
          <span class="ml-2 inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-indigo-500/10 text-indigo-300">
            {length(@results.terms)} terms
          </span>
        </h3>

        <div class="flex items-center space-x-2">
          <button
            phx-click="select_all_results"
            class="px-3 py-1.5 bg-indigo-600 hover:bg-indigo-500 text-white text-sm font-medium rounded-md transition-colors flex items-center"
          >
            <.icon name="hero-check" class="w-3.5 h-3.5 mr-1.5" /> Select All
          </button>
          <button
            phx-click="clear_selections"
            class="px-3 py-1.5 bg-white/5 hover:bg-white/10 text-gray-300 text-sm font-medium rounded-md transition-colors border border-white/10"
          >
            Clear
          </button>
        </div>
      </div>

      <div class="space-y-2 max-h-96 overflow-y-auto pr-1 scrollbar-thin">
        <%= for term <- @results.terms do %>
          <.term_result_card term={term} selected={term.id in @selected_terms} />
        <% end %>
      </div>
    </div>
    """
  end

  defp term_result_card(assigns) do
    ~H"""
    <div class={[
      "rounded-lg p-4 transition-all border cursor-pointer",
      if(@selected,
        do: "bg-indigo-500/10 border-indigo-500/30",
        else: "bg-white/5 border-white/5 hover:bg-white/[0.07] hover:border-white/10"
      )
    ]}>
      <div class="flex items-start justify-between">
        <div class="flex-1 min-w-0">
          <div class="flex items-center space-x-3">
            <input
              type="checkbox"
              phx-click="select_term"
              phx-value-term_id={@term.id}
              phx-value-selected={!@selected}
              checked={@selected}
              class="h-4 w-4 text-indigo-600 bg-white/10 border-white/20 rounded focus:ring-indigo-500 focus:ring-offset-0"
            />

            <div class="min-w-0">
              <h4 class="text-base font-medium text-white truncate">{@term.title}</h4>
              <p class="text-sm text-gray-400 mt-1 line-clamp-2">{@term.description}</p>

              <div class="flex items-center flex-wrap gap-2 mt-2.5">
                <span class="inline-flex items-center px-2 py-0.5 rounded-md text-xs font-medium bg-blue-500/10 text-blue-300 border border-blue-500/20">
                  {@term.category}
                </span>
                <span class="inline-flex items-center text-xs text-gray-500">
                  <.icon name="hero-signal" class="w-3 h-3 mr-1" />
                  {@term.complexity}
                </span>
                <span class="inline-flex items-center text-xs text-gray-500">
                  <.icon name="hero-link" class="w-3 h-3 mr-1" />
                  {length(@term.related_terms)} refs
                </span>
              </div>
            </div>
          </div>
        </div>

        <div class="flex items-center space-x-1.5 ml-4 shrink-0">
          <%= if @term.beam_related do %>
            <span class="inline-flex items-center px-2 py-0.5 rounded-md text-xs font-medium bg-purple-500/10 text-purple-300 border border-purple-500/20">
              BEAM
            </span>
          <% end %>

          <%= if @term.security_relevant do %>
            <span class="inline-flex items-center px-2 py-0.5 rounded-md text-xs font-medium bg-red-500/10 text-red-300 border border-red-500/20">
              <.icon name="hero-shield-check" class="w-3 h-3 mr-1" /> Security
            </span>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  defp error_display(assigns) do
    ~H"""
    <div class="bg-red-500/5 border border-red-500/20 rounded-xl p-6">
      <div class="flex items-start">
        <div class="inline-flex items-center justify-center w-10 h-10 rounded-lg bg-red-500/10 shrink-0">
          <.icon name="hero-exclamation-triangle" class="w-5 h-5 text-red-400" />
        </div>
        <div class="ml-4">
          <h3 class="text-base font-semibold text-red-400">Error Occurred</h3>
          <p class="mt-1 text-sm text-red-300/80">{@error}</p>
        </div>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Card components
  # ---------------------------------------------------------------------------

  defp network_stat_card(assigns) do
    color_map = %{
      "cyan" => %{
        text: "text-cyan-400",
        bg: "bg-cyan-500/10",
        border: "border-cyan-500/20",
        gradient: "from-cyan-500/10 to-cyan-500/5"
      },
      "blue" => %{
        text: "text-blue-400",
        bg: "bg-blue-500/10",
        border: "border-blue-500/20",
        gradient: "from-blue-500/10 to-blue-500/5"
      },
      "green" => %{
        text: "text-green-400",
        bg: "bg-green-500/10",
        border: "border-green-500/20",
        gradient: "from-green-500/10 to-green-500/5"
      },
      "amber" => %{
        text: "text-amber-400",
        bg: "bg-amber-500/10",
        border: "border-amber-500/20",
        gradient: "from-amber-500/10 to-amber-500/5"
      }
    }

    default_colors = %{
      text: "text-cyan-400",
      bg: "bg-cyan-500/10",
      border: "border-cyan-500/20",
      gradient: "from-cyan-500/10 to-cyan-500/5"
    }

    colors = Map.get(color_map, assigns.color, Map.get(color_map, "cyan", default_colors))
    assigns = assign(assigns, :colors, colors)

    ~H"""
    <div class={[
      "bg-gradient-to-br rounded-xl border p-4 transition-all hover:scale-[1.02]",
      @colors.gradient,
      @colors.border
    ]}>
      <div class="flex items-center justify-between">
        <div>
          <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">{@title}</p>
          <p class="mt-2 text-3xl font-bold text-white tabular-nums">{@value}</p>
        </div>
        <div class={["p-3 rounded-xl", @colors.bg]}>
          <.icon name={@icon} class={"w-6 h-6 #{@colors.text}"} />
        </div>
      </div>
    </div>
    """
  end

  defp quality_metric_card(assigns) do
    color_map = %{
      "green" => %{text: "text-green-400", bg: "bg-green-500", bar_bg: "bg-green-500/20", icon_bg: "bg-green-500/10"},
      "blue" => %{text: "text-blue-400", bg: "bg-blue-500", bar_bg: "bg-blue-500/20", icon_bg: "bg-blue-500/10"},
      "purple" => %{
        text: "text-purple-400",
        bg: "bg-purple-500",
        bar_bg: "bg-purple-500/20",
        icon_bg: "bg-purple-500/10"
      },
      "amber" => %{text: "text-amber-400", bg: "bg-amber-500", bar_bg: "bg-amber-500/20", icon_bg: "bg-amber-500/10"}
    }

    default_colors = %{
      text: "text-green-400",
      bg: "bg-green-500",
      bar_bg: "bg-green-500/20",
      icon_bg: "bg-green-500/10"
    }

    colors = Map.get(color_map, assigns.color, Map.get(color_map, "green", default_colors))
    percentage = if assigns.max_value > 0, do: round(assigns.value / assigns.max_value * 100), else: 0

    assigns =
      assigns
      |> assign(:colors, colors)
      |> assign(:percentage, percentage)

    ~H"""
    <div class="bg-white/5 rounded-lg p-4 border border-white/5 hover:border-white/10 transition-all">
      <div class="flex items-center justify-between mb-2">
        <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">{@title}</p>
        <div class={["p-1.5 rounded-md", @colors.icon_bg]}>
          <.icon name={@icon} class={"w-3.5 h-3.5 #{@colors.text}"} />
        </div>
      </div>
      <div class="flex items-baseline space-x-1">
        <p class={["text-2xl font-bold tabular-nums", @colors.text]}>{@value}</p>
        <p class="text-sm text-gray-500 font-medium">/ {@max_value}</p>
      </div>
      <div class="mt-3">
        <div class={["w-full rounded-full h-1.5", @colors.bar_bg]}>
          <div class={["h-1.5 rounded-full transition-all duration-500", @colors.bg]} style={"width: #{@percentage}%"}>
          </div>
        </div>
        <p class="text-xs text-gray-500 mt-1.5">{@percentage}% of target</p>
      </div>
    </div>
    """
  end

  defp performance_metric_card(assigns) do
    color_map = %{
      "green" => %{text: "text-green-400", icon_bg: "bg-green-500/10"},
      "blue" => %{text: "text-blue-400", icon_bg: "bg-blue-500/10"},
      "purple" => %{text: "text-purple-400", icon_bg: "bg-purple-500/10"},
      "red" => %{text: "text-red-400", icon_bg: "bg-red-500/10"}
    }

    default_colors = %{text: "text-green-400", icon_bg: "bg-green-500/10"}
    colors = Map.get(color_map, assigns.color, Map.get(color_map, "green", default_colors))

    assigns = assign(assigns, :colors, colors)

    ~H"""
    <div class="bg-white/5 rounded-lg p-4 border border-white/5 hover:border-white/10 transition-all">
      <div class="flex items-center justify-between mb-2">
        <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">{@title}</p>
        <div class={["p-1.5 rounded-md", @colors.icon_bg]}>
          <.icon name={@icon} class={"w-3.5 h-3.5 #{@colors.text}"} />
        </div>
      </div>
      <p class={["text-2xl font-bold tabular-nums", @colors.text]}>{@value}</p>
      <div class="flex items-center mt-2">
        <%= if @change > 0 do %>
          <.icon name="hero-arrow-trending-up" class="w-4 h-4 text-green-400 mr-1" />
          <span class="text-xs font-semibold text-green-400">+{@change}%</span>
          <span class="text-xs text-gray-500 ml-1.5">vs previous</span>
        <% else %>
          <.icon name="hero-arrow-trending-down" class="w-4 h-4 text-red-400 mr-1" />
          <span class="text-xs font-semibold text-red-400">{@change}%</span>
          <span class="text-xs text-gray-500 ml-1.5">vs previous</span>
        <% end %>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Results display components
  # ---------------------------------------------------------------------------

  defp cross_reference_results_display(assigns) do
    cross_refs = Map.get(assigns.results, :cross_references, %{})
    valid_links = Map.get(cross_refs, :valid_links, 0)
    invalid_links = Map.get(cross_refs, :invalid_links, [])
    invalid_count = length(invalid_links)
    backlinks = Map.get(assigns.results, :backlinks, [])
    orphaned = Map.get(assigns.results, :orphaned_terms, [])
    test_time = Map.get(assigns.results, :test_time_ms, 0)
    total = valid_links + invalid_count

    health_pct = if total > 0, do: round(valid_links / total * 100), else: 100

    health_status =
      cond do
        health_pct >= 95 -> :excellent
        health_pct >= 80 -> :good
        health_pct >= 60 -> :warning
        true -> :critical
      end

    assigns =
      assigns
      |> assign(:valid_links, valid_links)
      |> assign(:invalid_links, invalid_links)
      |> assign(:invalid_count, invalid_count)
      |> assign(:backlinks, backlinks)
      |> assign(:orphaned, orphaned)
      |> assign(:test_time, test_time)
      |> assign(:total, total)
      |> assign(:health_pct, health_pct)
      |> assign(:health_status, health_status)

    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/10 overflow-hidden">
      <!-- Header -->
      <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
        <h3 class="text-lg font-semibold text-white flex items-center">
          <.icon name="hero-link" class="w-5 h-5 text-purple-400 mr-2" /> Cross-Reference Test Results
        </h3>
        <div class="flex items-center space-x-3">
          <span class="text-xs text-gray-500">
            <.icon name="hero-clock" class="w-3.5 h-3.5 inline mr-1" />
            {@test_time}ms
          </span>
          <.health_badge status={@health_status} />
        </div>
      </div>

      <div class="p-6 space-y-6">
        <!-- Summary Stats -->
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
          <div class="bg-green-500/5 rounded-lg p-4 border border-green-500/10">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Valid Links</p>
            <p class="mt-1 text-2xl font-bold text-green-400 tabular-nums">{@valid_links}</p>
          </div>
          <div class={[
            "rounded-lg p-4 border",
            if(@invalid_count > 0, do: "bg-red-500/5 border-red-500/10", else: "bg-white/5 border-white/5")
          ]}>
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Invalid Links</p>
            <p class={[
              "mt-1 text-2xl font-bold tabular-nums",
              if(@invalid_count > 0, do: "text-red-400", else: "text-gray-500")
            ]}>
              {@invalid_count}
            </p>
          </div>
          <div class="bg-blue-500/5 rounded-lg p-4 border border-blue-500/10">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Backlinks</p>
            <p class="mt-1 text-2xl font-bold text-blue-400 tabular-nums">{length(@backlinks)}</p>
          </div>
          <div class={[
            "rounded-lg p-4 border",
            if(length(@orphaned) > 0, do: "bg-amber-500/5 border-amber-500/10", else: "bg-white/5 border-white/5")
          ]}>
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Orphaned</p>
            <p class={[
              "mt-1 text-2xl font-bold tabular-nums",
              if(length(@orphaned) > 0, do: "text-amber-400", else: "text-gray-500")
            ]}>
              {length(@orphaned)}
            </p>
          </div>
        </div>
        
    <!-- Health Bar -->
        <div>
          <div class="flex items-center justify-between mb-2">
            <span class="text-sm font-medium text-gray-300">Reference Integrity</span>
            <span class={[
              "text-sm font-bold tabular-nums",
              health_pct_color(@health_status)
            ]}>
              {@health_pct}%
            </span>
          </div>
          <div class="w-full bg-gray-700/50 rounded-full h-2.5">
            <div
              class={["h-2.5 rounded-full transition-all duration-700", health_bar_color(@health_status)]}
              style={"width: #{@health_pct}%"}
            >
            </div>
          </div>
        </div>
        
    <!-- Invalid Links Detail -->
        <%= if @invalid_count > 0 do %>
          <div>
            <h4 class="text-sm font-semibold text-red-400 uppercase tracking-wider mb-3 flex items-center">
              <.icon name="hero-x-circle" class="w-4 h-4 mr-1.5" /> Invalid Links ({@invalid_count})
            </h4>
            <div class="space-y-1.5 max-h-48 overflow-y-auto pr-1">
              <%= for link <- Enum.take(@invalid_links, 20) do %>
                <div class="flex items-center justify-between px-3 py-2 bg-red-500/5 rounded-md border border-red-500/10 text-sm">
                  <span class="text-red-300 font-mono text-xs truncate">{format_link(link)}</span>
                  <span class="text-red-400/60 text-xs shrink-0 ml-2">{Map.get(link, :reason, "broken")}</span>
                </div>
              <% end %>
              <%= if @invalid_count > 20 do %>
                <p class="text-xs text-gray-500 text-center pt-2">
                  and {@invalid_count - 20} more...
                </p>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp quality_analysis_results_display(assigns) do
    analyzed = Map.get(assigns.results, :analyzed_terms, 0)
    analysis_time = Map.get(assigns.results, :analysis_time_ms, 0)
    overall_score = Map.get(assigns.results, :overall_score, 0)
    term_scores = Map.get(assigns.results, :term_scores, [])
    issues = Map.get(assigns.results, :issues, [])
    recommendations = Map.get(assigns.results, :recommendations, [])

    grade =
      cond do
        overall_score >= 90 ->
          %{letter: "A", color: "text-green-400", bg: "bg-green-500/10", border: "border-green-500/20"}

        overall_score >= 80 ->
          %{letter: "B", color: "text-blue-400", bg: "bg-blue-500/10", border: "border-blue-500/20"}

        overall_score >= 70 ->
          %{letter: "C", color: "text-yellow-400", bg: "bg-yellow-500/10", border: "border-yellow-500/20"}

        overall_score >= 60 ->
          %{letter: "D", color: "text-orange-400", bg: "bg-orange-500/10", border: "border-orange-500/20"}

        true ->
          %{letter: "F", color: "text-red-400", bg: "bg-red-500/10", border: "border-red-500/20"}
      end

    assigns =
      assigns
      |> assign(:analyzed, analyzed)
      |> assign(:analysis_time, analysis_time)
      |> assign(:overall_score, overall_score)
      |> assign(:term_scores, term_scores)
      |> assign(:issues, issues)
      |> assign(:recommendations, recommendations)
      |> assign(:grade, grade)

    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/10 overflow-hidden">
      <!-- Header -->
      <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
        <h3 class="text-lg font-semibold text-white flex items-center">
          <.icon name="hero-shield-check" class="w-5 h-5 text-green-400 mr-2" /> Quality Analysis Results
        </h3>
        <div class="flex items-center space-x-3">
          <span class="text-xs text-gray-500">
            <.icon name="hero-clock" class="w-3.5 h-3.5 inline mr-1" />
            {@analysis_time}ms
          </span>
          <span class="text-xs text-gray-500">
            {@analyzed} terms analyzed
          </span>
        </div>
      </div>

      <div class="p-6 space-y-6">
        <!-- Overall Grade and Score -->
        <div class="flex items-center space-x-6">
          <!-- Grade Badge -->
          <div class={["flex items-center justify-center w-20 h-20 rounded-2xl border-2", @grade.bg, @grade.border]}>
            <span class={["text-4xl font-black", @grade.color]}>{@grade.letter}</span>
          </div>
          
    <!-- Score Details -->
          <div class="flex-1">
            <div class="flex items-baseline space-x-2">
              <span class={["text-3xl font-bold tabular-nums", @grade.color]}>{@overall_score}</span>
              <span class="text-gray-500 text-sm font-medium">/ 100</span>
            </div>
            <p class="text-sm text-gray-400 mt-1">Overall Content Quality Score</p>
            <div class="mt-2 w-full bg-gray-700/50 rounded-full h-2">
              <div
                class={["h-2 rounded-full transition-all duration-700", score_bar_color(@overall_score)]}
                style={"width: #{@overall_score}%"}
              >
              </div>
            </div>
          </div>
        </div>
        
    <!-- Term Scores Distribution -->
        <%= if @term_scores != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-gray-300 uppercase tracking-wider mb-3">
              Score Distribution
            </h4>
            <div class="space-y-2 max-h-64 overflow-y-auto pr-1">
              <%= for score <- Enum.take(@term_scores, 25) do %>
                <div class="flex items-center space-x-3 px-3 py-2 bg-white/[0.02] rounded-md">
                  <span class="text-sm text-white font-medium w-40 truncate">{Map.get(score, :term_id, "unknown")}</span>
                  <div class="flex-1">
                    <div class="w-full bg-gray-700/50 rounded-full h-1.5">
                      <div
                        class={["h-1.5 rounded-full", score_bar_color(Map.get(score, :score, 0))]}
                        style={"width: #{Map.get(score, :score, 0)}%"}
                      >
                      </div>
                    </div>
                  </div>
                  <span class={[
                    "text-sm font-bold tabular-nums w-10 text-right",
                    score_text_color(Map.get(score, :score, 0))
                  ]}>
                    {Map.get(score, :score, 0)}
                  </span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Issues -->
        <%= if @issues != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-amber-400 uppercase tracking-wider mb-3 flex items-center">
              <.icon name="hero-exclamation-triangle" class="w-4 h-4 mr-1.5" /> Issues Found ({length(@issues)})
            </h4>
            <div class="space-y-2 max-h-48 overflow-y-auto pr-1">
              <%= for issue <- Enum.take(@issues, 15) do %>
                <div class={[
                  "flex items-start px-3 py-2.5 rounded-md border text-sm",
                  issue_severity_classes(Map.get(issue, :severity, :info))
                ]}>
                  <.icon name={issue_severity_icon(Map.get(issue, :severity, :info))} class="w-4 h-4 mr-2 mt-0.5 shrink-0" />
                  <div>
                    <span class="font-medium text-white">{Map.get(issue, :title, "Issue")}</span>
                    <p class="text-gray-400 text-xs mt-0.5">{Map.get(issue, :description, "")}</p>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Recommendations -->
        <%= if @recommendations != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-blue-400 uppercase tracking-wider mb-3 flex items-center">
              <.icon name="hero-light-bulb" class="w-4 h-4 mr-1.5" /> Recommendations
            </h4>
            <div class="space-y-2">
              <%= for rec <- Enum.take(@recommendations, 10) do %>
                <div class="flex items-start px-3 py-2.5 bg-blue-500/5 rounded-md border border-blue-500/10 text-sm">
                  <.icon name="hero-arrow-right-circle" class="w-4 h-4 text-blue-400 mr-2 mt-0.5 shrink-0" />
                  <span class="text-gray-300">{format_recommendation(rec)}</span>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp network_analysis_results_display(assigns) do
    nodes = Map.get(assigns.results, :nodes, [])
    links = Map.get(assigns.results, :links, [])
    clusters = Map.get(assigns.results, :clusters, [])
    cluster_count = Map.get(assigns.results, :cluster_count, length(clusters))
    isolated = Map.get(assigns.results, :isolated_nodes, [])
    hub_nodes = Map.get(assigns.results, :hub_nodes, [])
    analysis_time = Map.get(assigns.results, :analysis_time_ms, 0)
    density = Map.get(assigns.results, :density, 0.0)
    avg_degree = Map.get(assigns.results, :avg_degree, 0.0)

    assigns =
      assigns
      |> assign(:nodes, nodes)
      |> assign(:links, links)
      |> assign(:clusters, clusters)
      |> assign(:cluster_count, cluster_count)
      |> assign(:isolated, isolated)
      |> assign(:hub_nodes, hub_nodes)
      |> assign(:analysis_time, analysis_time)
      |> assign(:density, density)
      |> assign(:avg_degree, avg_degree)

    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/10 overflow-hidden">
      <!-- Header -->
      <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
        <h3 class="text-lg font-semibold text-white flex items-center">
          <.icon name="hero-squares-2x2" class="w-5 h-5 text-cyan-400 mr-2" /> Network Analysis Results
        </h3>
        <span class="text-xs text-gray-500">
          <.icon name="hero-clock" class="w-3.5 h-3.5 inline mr-1" />
          {@analysis_time}ms
        </span>
      </div>

      <div class="p-6 space-y-6">
        <!-- Network Metrics Grid -->
        <div class="grid grid-cols-2 lg:grid-cols-5 gap-4">
          <div class="bg-cyan-500/5 rounded-lg p-4 border border-cyan-500/10 text-center">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Nodes</p>
            <p class="mt-1 text-2xl font-bold text-cyan-400 tabular-nums">{length(@nodes)}</p>
          </div>
          <div class="bg-blue-500/5 rounded-lg p-4 border border-blue-500/10 text-center">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Links</p>
            <p class="mt-1 text-2xl font-bold text-blue-400 tabular-nums">{length(@links)}</p>
          </div>
          <div class="bg-green-500/5 rounded-lg p-4 border border-green-500/10 text-center">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Clusters</p>
            <p class="mt-1 text-2xl font-bold text-green-400 tabular-nums">{@cluster_count}</p>
          </div>
          <div class="bg-purple-500/5 rounded-lg p-4 border border-purple-500/10 text-center">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Density</p>
            <p class="mt-1 text-2xl font-bold text-purple-400 tabular-nums">{Float.round(@density * 1.0, 3)}</p>
          </div>
          <div class="bg-white/5 rounded-lg p-4 border border-white/5 text-center">
            <p class="text-xs font-medium text-gray-400 uppercase tracking-wider">Avg Degree</p>
            <p class="mt-1 text-2xl font-bold text-white tabular-nums">{Float.round(@avg_degree * 1.0, 1)}</p>
          </div>
        </div>

        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Hub Nodes -->
          <div>
            <h4 class="text-sm font-semibold text-gray-300 uppercase tracking-wider mb-3 flex items-center">
              <.icon name="hero-star" class="w-4 h-4 text-yellow-400 mr-1.5" /> Hub Nodes (Most Connected)
            </h4>
            <%= if @hub_nodes == [] do %>
              <p class="text-sm text-gray-500 italic px-3 py-4">No hub nodes identified yet.</p>
            <% else %>
              <div class="space-y-1.5 max-h-48 overflow-y-auto pr-1">
                <%= for {node, idx} <- Enum.with_index(Enum.take(@hub_nodes, 10)) do %>
                  <div class="flex items-center justify-between px-3 py-2 bg-white/[0.03] rounded-md hover:bg-white/[0.05] transition-colors">
                    <div class="flex items-center">
                      <span class="text-xs font-bold text-gray-500 w-6 tabular-nums">{idx + 1}.</span>
                      <span class="text-sm text-white font-medium">
                        {Map.get(node, :id, Map.get(node, :name, "unknown"))}
                      </span>
                    </div>
                    <span class="text-xs font-semibold text-cyan-400 tabular-nums">
                      {Map.get(node, :degree, Map.get(node, :connections, 0))} links
                    </span>
                  </div>
                <% end %>
              </div>
            <% end %>
          </div>
          
    <!-- Isolated Nodes -->
          <div>
            <h4 class="text-sm font-semibold text-gray-300 uppercase tracking-wider mb-3 flex items-center">
              <.icon
                name="hero-exclamation-triangle"
                class={"w-4 h-4 mr-1.5 #{if(length(@isolated) > 0, do: "text-amber-400", else: "text-gray-500")}"}
              /> Isolated Nodes ({length(@isolated)})
            </h4>
            <%= if @isolated == [] do %>
              <div class="flex items-center px-3 py-4 bg-green-500/5 rounded-md border border-green-500/10 text-sm">
                <.icon name="hero-check-circle" class="w-4 h-4 text-green-400 mr-2" />
                <span class="text-green-300">No isolated nodes found. All terms are connected.</span>
              </div>
            <% else %>
              <div class="space-y-1.5 max-h-48 overflow-y-auto pr-1">
                <%= for node <- Enum.take(@isolated, 15) do %>
                  <div class="flex items-center px-3 py-2 bg-amber-500/5 rounded-md border border-amber-500/10 text-sm">
                    <.icon name="hero-minus-circle" class="w-3.5 h-3.5 text-amber-400 mr-2 shrink-0" />
                    <span class="text-amber-300 truncate">{format_node_name(node)}</span>
                  </div>
                <% end %>
                <%= if length(@isolated) > 15 do %>
                  <p class="text-xs text-gray-500 text-center pt-2">
                    and {length(@isolated) - 15} more...
                  </p>
                <% end %>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp performance_results_display(assigns) do
    overall_score = Map.get(assigns.results, :overall_score, 0)
    system_health = Map.get(assigns.results, :system_health, :unknown)
    benchmarks = Map.get(assigns.results, :benchmarks, [])
    latency_p50 = Map.get(assigns.results, :latency_p50, 0)
    latency_p95 = Map.get(assigns.results, :latency_p95, 0)
    latency_p99 = Map.get(assigns.results, :latency_p99, 0)
    throughput = Map.get(assigns.results, :throughput, 0)
    memory_peak = Map.get(assigns.results, :memory_peak_mb, 0)
    gc_count = Map.get(assigns.results, :gc_count, 0)

    health_class =
      case system_health do
        :healthy -> "text-green-400"
        :degraded -> "text-yellow-400"
        :critical -> "text-red-400"
        _ -> "text-gray-400"
      end

    assigns =
      assigns
      |> assign(:overall_score, overall_score)
      |> assign(:system_health, system_health)
      |> assign(:health_class, health_class)
      |> assign(:benchmarks, benchmarks)
      |> assign(:latency_p50, latency_p50)
      |> assign(:latency_p95, latency_p95)
      |> assign(:latency_p99, latency_p99)
      |> assign(:throughput, throughput)
      |> assign(:memory_peak, memory_peak)
      |> assign(:gc_count, gc_count)

    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/10 overflow-hidden">
      <!-- Header -->
      <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
        <h3 class="text-lg font-semibold text-white flex items-center">
          <.icon name="hero-bolt" class="w-5 h-5 text-yellow-400 mr-2" /> Performance Benchmark Results
        </h3>
        <div class="flex items-center space-x-3">
          <span class={["text-sm font-semibold capitalize", @health_class]}>
            {format_atom(@system_health)}
          </span>
          <div class={["w-2.5 h-2.5 rounded-full animate-pulse", health_dot_color(@system_health)]}></div>
        </div>
      </div>

      <div class="p-6 space-y-6">
        <!-- Score and Latency Overview -->
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Overall Score -->
          <div class="flex items-center space-x-4">
            <div class="relative w-24 h-24">
              <svg class="w-24 h-24 -rotate-90" viewBox="0 0 100 100">
                <circle cx="50" cy="50" r="40" fill="none" stroke-width="8" class="stroke-gray-700/50" />
                <circle
                  cx="50"
                  cy="50"
                  r="40"
                  fill="none"
                  stroke-width="8"
                  stroke-linecap="round"
                  class={score_stroke_color(@overall_score)}
                  stroke-dasharray={"#{@overall_score * 2.51} 251.2"}
                />
              </svg>
              <div class="absolute inset-0 flex items-center justify-center">
                <span class={["text-xl font-black tabular-nums", score_text_color(@overall_score)]}>{@overall_score}</span>
              </div>
            </div>
            <div>
              <p class="text-sm font-medium text-gray-400">Performance Score</p>
              <p class="text-xs text-gray-500 mt-1">Based on latency, throughput, and memory efficiency</p>
            </div>
          </div>
          
    <!-- Latency Percentiles -->
          <div class="space-y-3">
            <h4 class="text-xs font-medium text-gray-400 uppercase tracking-wider">Latency Distribution</h4>
            <div class="space-y-2">
              <.latency_bar label="P50" value={@latency_p50} max={max(@latency_p99, 1)} color="green" />
              <.latency_bar label="P95" value={@latency_p95} max={max(@latency_p99, 1)} color="yellow" />
              <.latency_bar label="P99" value={@latency_p99} max={max(@latency_p99, 1)} color="red" />
            </div>
          </div>
        </div>
        
    <!-- Key Metrics -->
        <div class="grid grid-cols-2 lg:grid-cols-4 gap-4">
          <div class="bg-white/5 rounded-lg p-3 border border-white/5">
            <p class="text-xs text-gray-400">Throughput</p>
            <p class="text-lg font-bold text-white tabular-nums">
              {@throughput} <span class="text-xs text-gray-500 font-normal">req/s</span>
            </p>
          </div>
          <div class="bg-white/5 rounded-lg p-3 border border-white/5">
            <p class="text-xs text-gray-400">Memory Peak</p>
            <p class="text-lg font-bold text-white tabular-nums">
              {@memory_peak} <span class="text-xs text-gray-500 font-normal">MB</span>
            </p>
          </div>
          <div class="bg-white/5 rounded-lg p-3 border border-white/5">
            <p class="text-xs text-gray-400">GC Cycles</p>
            <p class="text-lg font-bold text-white tabular-nums">{@gc_count}</p>
          </div>
          <div class="bg-white/5 rounded-lg p-3 border border-white/5">
            <p class="text-xs text-gray-400">Avg Latency</p>
            <p class="text-lg font-bold text-white tabular-nums">
              {@latency_p50} <span class="text-xs text-gray-500 font-normal">ms</span>
            </p>
          </div>
        </div>
        
    <!-- Individual Benchmarks -->
        <%= if @benchmarks != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-gray-300 uppercase tracking-wider mb-3">
              Individual Benchmarks
            </h4>
            <div class="space-y-2 max-h-64 overflow-y-auto pr-1">
              <%= for bench <- @benchmarks do %>
                <div class="flex items-center justify-between px-4 py-3 bg-white/[0.02] rounded-md border border-white/5 hover:border-white/10 transition-colors">
                  <div class="flex items-center">
                    <.icon name={benchmark_icon(Map.get(bench, :type, :generic))} class="w-4 h-4 text-gray-500 mr-3" />
                    <div>
                      <span class="text-sm text-white font-medium">{Map.get(bench, :name, "Benchmark")}</span>
                      <p class="text-xs text-gray-500">{Map.get(bench, :description, "")}</p>
                    </div>
                  </div>
                  <div class="flex items-center space-x-4">
                    <span class="text-sm text-gray-300 tabular-nums">{Map.get(bench, :value, 0)}ms</span>
                    <.benchmark_status_badge status={Map.get(bench, :status, :unknown)} />
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  defp integrity_check_results_display(assigns) do
    overall_score = Map.get(assigns.results, :overall_score, 0)
    status = Map.get(assigns.results, :status, :unknown)
    checks = Map.get(assigns.results, :checks, [])
    critical_issues = Map.get(assigns.results, :critical_issues, [])
    warnings = Map.get(assigns.results, :warnings, [])
    timestamp = Map.get(assigns.results, :timestamp, nil)

    status_config =
      case status do
        :healthy ->
          %{
            text: "System Healthy",
            color: "text-green-400",
            bg: "bg-green-500/10",
            border: "border-green-500/20",
            icon: "hero-check-circle"
          }

        :degraded ->
          %{
            text: "Degraded",
            color: "text-yellow-400",
            bg: "bg-yellow-500/10",
            border: "border-yellow-500/20",
            icon: "hero-exclamation-triangle"
          }

        :critical ->
          %{
            text: "Critical",
            color: "text-red-400",
            bg: "bg-red-500/10",
            border: "border-red-500/20",
            icon: "hero-x-circle"
          }

        _ ->
          %{
            text: "Unknown",
            color: "text-gray-400",
            bg: "bg-gray-500/10",
            border: "border-gray-500/20",
            icon: "hero-question-mark-circle"
          }
      end

    assigns =
      assigns
      |> assign(:overall_score, overall_score)
      |> assign(:status, status)
      |> assign(:status_config, status_config)
      |> assign(:checks, checks)
      |> assign(:critical_issues, critical_issues)
      |> assign(:warnings, warnings)
      |> assign(:timestamp, timestamp)

    ~H"""
    <div class="bg-white/[0.03] rounded-xl border border-white/10 overflow-hidden">
      <!-- Header -->
      <div class="px-6 py-4 border-b border-white/10 flex items-center justify-between">
        <h3 class="text-lg font-semibold text-white flex items-center">
          <.icon name="hero-shield-exclamation" class="w-5 h-5 text-red-400 mr-2" /> Integrity Check Results
        </h3>
        <div class="flex items-center space-x-3">
          <%= if @timestamp do %>
            <span class="text-xs text-gray-500">
              <.icon name="hero-clock" class="w-3.5 h-3.5 inline mr-1" />
              {format_timestamp(@timestamp)}
            </span>
          <% end %>
          <div class={[
            "inline-flex items-center px-3 py-1 rounded-full text-xs font-semibold border",
            @status_config.bg,
            @status_config.border,
            @status_config.color
          ]}>
            <.icon name={@status_config.icon} class="w-3.5 h-3.5 mr-1.5" />
            {@status_config.text}
          </div>
        </div>
      </div>

      <div class="p-6 space-y-6">
        <!-- Score Overview -->
        <div class="flex items-center space-x-6">
          <div class="relative w-28 h-28">
            <svg class="w-28 h-28 -rotate-90" viewBox="0 0 100 100">
              <circle cx="50" cy="50" r="40" fill="none" stroke-width="6" class="stroke-gray-700/50" />
              <circle
                cx="50"
                cy="50"
                r="40"
                fill="none"
                stroke-width="6"
                stroke-linecap="round"
                class={score_stroke_color(@overall_score)}
                stroke-dasharray={"#{@overall_score * 2.51} 251.2"}
              />
            </svg>
            <div class="absolute inset-0 flex flex-col items-center justify-center">
              <span class={["text-2xl font-black tabular-nums", score_text_color(@overall_score)]}>{@overall_score}</span>
              <span class="text-xs text-gray-500">/ 100</span>
            </div>
          </div>

          <div class="flex-1 grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-4">
            <div class="text-center">
              <p class="text-2xl font-bold text-green-400 tabular-nums">{count_by_status(@checks, :passed)}</p>
              <p class="text-xs text-gray-500 mt-1">Passed</p>
            </div>
            <div class="text-center">
              <p class="text-2xl font-bold text-amber-400 tabular-nums">{length(@warnings)}</p>
              <p class="text-xs text-gray-500 mt-1">Warnings</p>
            </div>
            <div class="text-center">
              <p class="text-2xl font-bold text-red-400 tabular-nums">{length(@critical_issues)}</p>
              <p class="text-xs text-gray-500 mt-1">Critical</p>
            </div>
          </div>
        </div>
        
    <!-- Individual Check Results -->
        <%= if @checks != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-gray-300 uppercase tracking-wider mb-3">
              Check Results
            </h4>
            <div class="space-y-2">
              <%= for check <- @checks do %>
                <.detailed_check_item check={check} />
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Critical Issues -->
        <%= if @critical_issues != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-red-400 uppercase tracking-wider mb-3 flex items-center">
              <.icon name="hero-fire" class="w-4 h-4 mr-1.5" /> Critical Issues ({length(@critical_issues)})
            </h4>
            <div class="space-y-2">
              <%= for issue <- @critical_issues do %>
                <div class="flex items-start px-4 py-3 bg-red-500/5 rounded-md border border-red-500/10">
                  <.icon name="hero-x-circle" class="w-4 h-4 text-red-400 mr-3 mt-0.5 shrink-0" />
                  <div>
                    <span class="text-sm font-medium text-red-300">{Map.get(issue, :title, format_issue(issue))}</span>
                    <p class="text-xs text-red-400/60 mt-0.5">{Map.get(issue, :description, "")}</p>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        <% end %>
        
    <!-- Warnings -->
        <%= if @warnings != [] do %>
          <div>
            <h4 class="text-sm font-semibold text-amber-400 uppercase tracking-wider mb-3 flex items-center">
              <.icon name="hero-exclamation-triangle" class="w-4 h-4 mr-1.5" /> Warnings ({length(@warnings)})
            </h4>
            <div class="space-y-2 max-h-48 overflow-y-auto pr-1">
              <%= for warning <- Enum.take(@warnings, 15) do %>
                <div class="flex items-start px-4 py-2.5 bg-amber-500/5 rounded-md border border-amber-500/10">
                  <.icon name="hero-exclamation-triangle" class="w-4 h-4 text-amber-400 mr-3 mt-0.5 shrink-0" />
                  <span class="text-sm text-amber-300">{format_issue(warning)}</span>
                </div>
              <% end %>
              <%= if length(@warnings) > 15 do %>
                <p class="text-xs text-gray-500 text-center pt-2">
                  and {length(@warnings) - 15} more warnings...
                </p>
              <% end %>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  # ---------------------------------------------------------------------------
  # Shared sub-components
  # ---------------------------------------------------------------------------

  defp integrity_check_item(assigns) do
    {status_class, status_icon, bg_class} =
      case assigns.status do
        :passed -> {"text-green-400", "hero-check-circle", "bg-green-500/5 border-green-500/10"}
        :failed -> {"text-red-400", "hero-x-circle", "bg-red-500/5 border-red-500/10"}
        :warning -> {"text-yellow-400", "hero-exclamation-triangle", "bg-yellow-500/5 border-yellow-500/10"}
        _ -> {"text-gray-400", "hero-clock", "bg-white/[0.02] border-white/5"}
      end

    assigns =
      assigns
      |> assign(:status_class, status_class)
      |> assign(:status_icon, status_icon)
      |> assign(:bg_class, bg_class)

    ~H"""
    <div class={["flex items-center justify-between p-3 rounded-lg border transition-all hover:scale-[1.01]", @bg_class]}>
      <div class="flex items-center min-w-0">
        <.icon name={@status_icon} class={"w-5 h-5 shrink-0 #{@status_class}"} />
        <div class="ml-3 min-w-0">
          <span class="text-sm font-medium text-white">{@name}</span>
          <p class="text-xs text-gray-500 mt-0.5 truncate">{@description}</p>
        </div>
      </div>

      <span class={["text-xs font-semibold uppercase tracking-wider shrink-0 ml-3", @status_class]}>
        {status_text(@status)}
      </span>
    </div>
    """
  end

  defp health_badge(assigns) do
    {text, color_classes} =
      case assigns.status do
        :excellent -> {"Excellent", "bg-green-500/10 text-green-400 border-green-500/20"}
        :good -> {"Good", "bg-blue-500/10 text-blue-400 border-blue-500/20"}
        :warning -> {"Needs Attention", "bg-yellow-500/10 text-yellow-400 border-yellow-500/20"}
        :critical -> {"Critical", "bg-red-500/10 text-red-400 border-red-500/20"}
        _ -> {"Unknown", "bg-gray-500/10 text-gray-400 border-gray-500/20"}
      end

    assigns =
      assigns
      |> assign(:badge_text, text)
      |> assign(:color_classes, color_classes)

    ~H"""
    <span class={["inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold border", @color_classes]}>
      {@badge_text}
    </span>
    """
  end

  defp latency_bar(assigns) do
    bar_color =
      case assigns.color do
        "green" -> "bg-green-500"
        "yellow" -> "bg-yellow-500"
        "red" -> "bg-red-500"
        _ -> "bg-gray-500"
      end

    text_color =
      case assigns.color do
        "green" -> "text-green-400"
        "yellow" -> "text-yellow-400"
        "red" -> "text-red-400"
        _ -> "text-gray-400"
      end

    pct = if assigns.max > 0, do: min(round(assigns.value / assigns.max * 100), 100), else: 0

    assigns =
      assigns
      |> assign(:bar_color, bar_color)
      |> assign(:text_color, text_color)
      |> assign(:pct, pct)

    ~H"""
    <div class="flex items-center space-x-3">
      <span class="text-xs font-medium text-gray-400 w-8">{@label}</span>
      <div class="flex-1 bg-gray-700/50 rounded-full h-2">
        <div class={["h-2 rounded-full transition-all duration-500", @bar_color]} style={"width: #{@pct}%"}></div>
      </div>
      <span class={["text-xs font-bold tabular-nums w-14 text-right", @text_color]}>{@value}ms</span>
    </div>
    """
  end

  defp detailed_check_item(assigns) do
    check = assigns.check
    status = Map.get(check, :status, :unknown)

    {icon, color, bg} =
      case status do
        :passed -> {"hero-check-circle", "text-green-400", "bg-green-500/5"}
        :failed -> {"hero-x-circle", "text-red-400", "bg-red-500/5"}
        :warning -> {"hero-exclamation-triangle", "text-amber-400", "bg-amber-500/5"}
        _ -> {"hero-minus-circle", "text-gray-400", "bg-white/[0.02]"}
      end

    assigns =
      assigns
      |> assign(:check_icon, icon)
      |> assign(:check_color, color)
      |> assign(:check_bg, bg)

    ~H"""
    <div class={["flex items-center justify-between px-4 py-3 rounded-md transition-colors", @check_bg]}>
      <div class="flex items-center min-w-0">
        <.icon name={@check_icon} class={"w-5 h-5 shrink-0 #{@check_color}"} />
        <div class="ml-3 min-w-0">
          <span class="text-sm font-medium text-white">{Map.get(@check, :name, "Check")}</span>
          <%= if Map.get(@check, :detail) do %>
            <p class="text-xs text-gray-500 mt-0.5 truncate">{Map.get(@check, :detail)}</p>
          <% end %>
        </div>
      </div>
      <div class="flex items-center space-x-3 shrink-0 ml-4">
        <%= if Map.get(@check, :duration_ms) do %>
          <span class="text-xs text-gray-500 tabular-nums">{Map.get(@check, :duration_ms)}ms</span>
        <% end %>
        <span class={["text-xs font-semibold uppercase tracking-wider", @check_color]}>
          {status_text(Map.get(@check, :status, :unknown))}
        </span>
      </div>
    </div>
    """
  end

  defp benchmark_status_badge(assigns) do
    {text, classes} =
      case assigns.status do
        :pass -> {"Pass", "bg-green-500/10 text-green-400 border-green-500/20"}
        :passed -> {"Pass", "bg-green-500/10 text-green-400 border-green-500/20"}
        :fail -> {"Fail", "bg-red-500/10 text-red-400 border-red-500/20"}
        :failed -> {"Fail", "bg-red-500/10 text-red-400 border-red-500/20"}
        :slow -> {"Slow", "bg-yellow-500/10 text-yellow-400 border-yellow-500/20"}
        :warning -> {"Warn", "bg-yellow-500/10 text-yellow-400 border-yellow-500/20"}
        _ -> {"--", "bg-gray-500/10 text-gray-400 border-gray-500/20"}
      end

    assigns =
      assigns
      |> assign(:badge_text, text)
      |> assign(:badge_classes, classes)

    ~H"""
    <span class={["inline-flex items-center px-2 py-0.5 rounded text-xs font-semibold border", @badge_classes]}>
      {@badge_text}
    </span>
    """
  end

  # ---------------------------------------------------------------------------
  # Pure helper functions
  # ---------------------------------------------------------------------------

  defp status_text(:passed), do: "Passed"
  defp status_text(:failed), do: "Failed"
  defp status_text(:warning), do: "Warning"
  defp status_text(:pending), do: "Pending"
  defp status_text(_), do: "Unknown"

  defp get_check_status(test_results, check_name) do
    case Map.get(test_results, check_name) do
      %{status: status} -> status
      _ -> :pending
    end
  end

  defp health_pct_color(:excellent), do: "text-green-400"
  defp health_pct_color(:good), do: "text-blue-400"
  defp health_pct_color(:warning), do: "text-yellow-400"
  defp health_pct_color(:critical), do: "text-red-400"
  defp health_pct_color(_), do: "text-gray-400"

  defp health_bar_color(:excellent), do: "bg-green-500"
  defp health_bar_color(:good), do: "bg-blue-500"
  defp health_bar_color(:warning), do: "bg-yellow-500"
  defp health_bar_color(:critical), do: "bg-red-500"
  defp health_bar_color(_), do: "bg-gray-500"

  defp health_dot_color(:healthy), do: "bg-green-400"
  defp health_dot_color(:degraded), do: "bg-yellow-400"
  defp health_dot_color(:critical), do: "bg-red-400"
  defp health_dot_color(_), do: "bg-gray-400"

  defp score_bar_color(score) when score >= 90, do: "bg-green-500"
  defp score_bar_color(score) when score >= 70, do: "bg-blue-500"
  defp score_bar_color(score) when score >= 50, do: "bg-yellow-500"
  defp score_bar_color(_), do: "bg-red-500"

  defp score_text_color(score) when score >= 90, do: "text-green-400"
  defp score_text_color(score) when score >= 70, do: "text-blue-400"
  defp score_text_color(score) when score >= 50, do: "text-yellow-400"
  defp score_text_color(_), do: "text-red-400"

  defp score_stroke_color(score) when score >= 90, do: "stroke-green-500"
  defp score_stroke_color(score) when score >= 70, do: "stroke-blue-500"
  defp score_stroke_color(score) when score >= 50, do: "stroke-yellow-500"
  defp score_stroke_color(_), do: "stroke-red-500"

  defp issue_severity_classes(:critical), do: "bg-red-500/5 border-red-500/10"
  defp issue_severity_classes(:high), do: "bg-orange-500/5 border-orange-500/10"
  defp issue_severity_classes(:medium), do: "bg-yellow-500/5 border-yellow-500/10"
  defp issue_severity_classes(:low), do: "bg-blue-500/5 border-blue-500/10"
  defp issue_severity_classes(_), do: "bg-white/[0.02] border-white/5"

  defp issue_severity_icon(:critical), do: "hero-x-circle"
  defp issue_severity_icon(:high), do: "hero-exclamation-triangle"
  defp issue_severity_icon(:medium), do: "hero-exclamation-circle"
  defp issue_severity_icon(:low), do: "hero-information-circle"
  defp issue_severity_icon(_), do: "hero-information-circle"

  defp benchmark_icon(:search), do: "hero-magnifying-glass"
  defp benchmark_icon(:load), do: "hero-bolt"
  defp benchmark_icon(:memory), do: "hero-cpu-chip"
  defp benchmark_icon(:io), do: "hero-server-stack"
  defp benchmark_icon(_), do: "hero-beaker"

  defp format_link(link) when is_binary(link), do: link
  defp format_link(link) when is_map(link), do: Map.get(link, :target, Map.get(link, :url, "unknown"))
  defp format_link(_), do: "unknown"

  defp format_recommendation(rec) when is_binary(rec), do: rec
  defp format_recommendation(rec) when is_map(rec), do: Map.get(rec, :text, Map.get(rec, :description, ""))
  defp format_recommendation(_), do: ""

  defp format_node_name(node) when is_binary(node), do: node
  defp format_node_name(node) when is_map(node), do: Map.get(node, :id, Map.get(node, :name, "unknown"))
  defp format_node_name(_), do: "unknown"

  defp format_issue(issue) when is_binary(issue), do: issue
  defp format_issue(issue) when is_map(issue), do: Map.get(issue, :message, Map.get(issue, :title, ""))
  defp format_issue(_), do: ""

  defp format_atom(atom) when is_atom(atom), do: atom |> Atom.to_string() |> String.replace("_", " ")
  defp format_atom(other), do: to_string(other)

  defp format_timestamp(ts) when is_binary(ts), do: ts
  defp format_timestamp(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  defp format_timestamp(%NaiveDateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S")
  defp format_timestamp(_), do: "N/A"

  defp count_by_status(checks, status) when is_list(checks) do
    Enum.count(checks, fn check -> Map.get(check, :status) == status end)
  end

  defp count_by_status(_, _), do: 0
end
