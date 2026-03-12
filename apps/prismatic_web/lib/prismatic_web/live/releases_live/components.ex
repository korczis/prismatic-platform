defmodule PrismaticWeb.ReleasesLive.Components do
  @moduledoc """
  Release Management Dashboard Components.

  Provides reusable UI components for the release management interface.
  """
  use PrismaticWeb, :html

  @doc """
  Overview tab component showing release summary and status.
  """
  def overview_tab(assigns) do
    ~H"""
    <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
      <!-- Current Version Info -->
      <div class="lg:col-span-2">
        <div class="bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-medium text-white mb-4">Current Release Status</h3>

          <div class="grid grid-cols-1 lg:grid-cols-2 gap-4">
            <!-- Version Info -->
            <div class="bg-gray-700 rounded-lg p-4">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <svg class="w-6 h-6 text-green-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      stroke-width="2"
                      d="M9 12l2 2 4-4M7.835 4.697a3.42 3.42 0 001.946-.806 3.42 3.42 0 014.438 0 3.42 3.42 0 001.946.806 3.42 3.42 0 013.138 3.138 3.42 3.42 0 00.806 1.946 3.42 3.42 0 010 4.438 3.42 3.42 0 00-.806 1.946 3.42 3.42 0 01-3.138 3.138 3.42 3.42 0 00-1.946.806 3.42 3.42 0 01-4.438 0 3.42 3.42 0 00-1.946-.806 3.42 3.42 0 01-3.138-3.138 3.42 3.42 0 00-.806-1.946 3.42 3.42 0 010-4.438 3.42 3.42 0 00.806-1.946 3.42 3.42 0 013.138-3.138z"
                    />
                  </svg>
                </div>
                <div class="ml-3">
                  <dt class="text-sm font-medium text-gray-400">Current Version</dt>
                  <dd class="text-xl font-semibold text-white">v{@current_version || "Loading..."}</dd>
                </div>
              </div>
            </div>
            
    <!-- Next Version Suggestion -->
            <div class="bg-gray-700 rounded-lg p-4">
              <div class="flex items-center">
                <div class="flex-shrink-0">
                  <svg class="w-6 h-6 text-blue-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                    <path stroke-linecap="round" stroke-linejoin="round" stroke-width="2" d="M13 10V3L4 14h7v7l9-11h-7z" />
                  </svg>
                </div>
                <div class="ml-3">
                  <dt class="text-sm font-medium text-gray-400">Next Version</dt>
                  <dd class="text-xl font-semibold text-white">
                    <%= if @version_analysis && @version_analysis.suggested_version do %>
                      v{@version_analysis.suggested_version}
                      <span class="text-sm text-gray-400 ml-2">({@version_analysis.bump_type})</span>
                    <% else %>
                      <span class="text-gray-500">No changes</span>
                    <% end %>
                  </dd>
                </div>
              </div>
            </div>
          </div>
          
    <!-- Quick Actions -->
          <div class="mt-6 flex flex-wrap gap-3">
            <.button class="bg-blue-600 hover:bg-blue-700 text-white">
              📊 View Analytics
            </.button>
            <.button class="bg-green-600 hover:bg-green-700 text-white">
              📋 View Changelog
            </.button>
            <.button class="bg-purple-600 hover:bg-purple-700 text-white">
              🚀 Quick Release
            </.button>
          </div>
        </div>
      </div>
      
    <!-- Recent Activity -->
      <div>
        <div class="bg-gray-800 rounded-lg shadow p-6">
          <h3 class="text-lg font-medium text-white mb-4">Recent Releases</h3>

          <%= if @loading do %>
            <div class="animate-pulse space-y-4">
              <div class="h-4 bg-gray-700 rounded w-3/4"></div>
              <div class="h-4 bg-gray-700 rounded w-1/2"></div>
              <div class="h-4 bg-gray-700 rounded w-5/6"></div>
            </div>
          <% else %>
            <div class="space-y-3">
              <%= for release <- Enum.take(@releases || [], 5) do %>
                <div class="flex items-center justify-between py-2 px-3 bg-gray-700 rounded-lg">
                  <div class="flex items-center space-x-3">
                    <span class="w-2 h-2 bg-green-400 rounded-full"></span>
                    <div>
                      <p class="text-sm font-medium text-white">v{release.version}</p>
                      <p class="text-xs text-gray-400">{format_date(release.date)}</p>
                    </div>
                  </div>
                  <.button class="text-sm bg-gray-600 hover:bg-gray-500 text-white text-xs px-2 py-1">
                    View
                  </.button>
                </div>
              <% end %>

              <%= if Enum.empty?(@releases || []) do %>
                <p class="text-gray-400 text-sm text-center py-4">No releases found</p>
              <% end %>
            </div>
          <% end %>
        </div>
      </div>
    </div>

    <!-- Changelog Quick Access -->
    <div class="mt-8 bg-gray-800 rounded-lg shadow p-6">
      <div class="flex items-center justify-between mb-4">
        <h3 class="text-lg font-medium text-white">📋 Latest Changelog Entries</h3>
        <.button phx-click="download-changelog" class="bg-indigo-600 hover:bg-indigo-700 text-white">
          📥 Download Full Changelog
        </.button>
      </div>

      <div class="prose prose-invert max-w-none">
        <%= if @releases && length(@releases) > 0 do %>
          <%= for release <- Enum.take(@releases, 3) do %>
            <div class="border-l-4 border-indigo-500 pl-4 mb-6">
              <h4 class="text-white font-semibold">v{release.version} - {format_date(release.date)}</h4>
              <div class="text-gray-300 text-sm mt-2">
                <p>🎯 {release.commits || 0} commits • {String.upcase(to_string(release.bump_type || :patch))} release</p>
                <%= if release.changelog_preview do %>
                  <div class="mt-2 text-gray-400">
                    {String.slice(release.changelog_preview, 0, 150)}{if String.length(release.changelog_preview || "") >
                                                                           150,
                                                                         do: "..."}
                  </div>
                <% end %>
              </div>
              <.button
                class="text-sm bg-gray-600 hover:bg-gray-500 text-white mt-2"
                phx-click="view-release"
                phx-value-version={release.version}
              >
                View Full Release →
              </.button>
            </div>
          <% end %>
        <% else %>
          <div class="text-center py-8 text-gray-400">
            <svg class="w-12 h-12 mx-auto mb-4 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
              />
            </svg>
            <p>No changelog entries available yet</p>
            <p class="text-sm mt-1">Create your first release to see changelog entries here</p>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Releases tab component showing detailed release history.
  """
  def releases_tab(assigns) do
    ~H"""
    <div class="bg-gray-800 rounded-lg shadow">
      <div class="px-6 py-4 border-b border-gray-700">
        <h3 class="text-lg font-medium text-white">Release History</h3>
        <p class="text-sm text-gray-400 mt-1">Complete release history with changelog access</p>
      </div>

      <div class="p-6">
        <%= if @loading do %>
          <div class="animate-pulse space-y-4">
            <%= for _ <- 1..5 do %>
              <div class="h-16 bg-gray-700 rounded-lg"></div>
            <% end %>
          </div>
        <% else %>
          <div class="space-y-4">
            <%= for release <- (@releases || []) do %>
              <div class="bg-gray-700 rounded-lg p-6 hover:bg-gray-650 transition-colors">
                <div class="flex items-center justify-between">
                  <div class="flex items-center space-x-4">
                    <div class="flex-shrink-0">
                      <div class="w-10 h-10 bg-green-500 rounded-full flex items-center justify-center">
                        <svg class="w-5 h-5 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="2"
                            d="M9 12l2 2 4-4M7.835 4.697a3.42 3.42 0 001.946-.806 3.42 3.42 0 014.438 0 3.42 3.42 0 001.946.806 3.42 3.42 0 013.138 3.138 3.42 3.42 0 00.806 1.946 3.42 3.42 0 010 4.438 3.42 3.42 0 00-.806 1.946 3.42 3.42 0 01-3.138 3.138 3.42 3.42 0 00-1.946.806 3.42 3.42 0 01-4.438 0 3.42 3.42 0 00-1.946-.806 3.42 3.42 0 01-3.138-3.138 3.42 3.42 0 00-.806-1.946 3.42 3.42 0 010-4.438 3.42 3.42 0 00.806-1.946 3.42 3.42 0 013.138-3.138z"
                          />
                        </svg>
                      </div>
                    </div>
                    <div>
                      <h4 class="text-lg font-semibold text-white">v{release.version}</h4>
                      <p class="text-sm text-gray-400">Released {format_date(release.date)}</p>
                      <div class="flex items-center space-x-4 mt-2">
                        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-blue-500/10 text-blue-300">
                          {String.upcase(to_string(release.bump_type || :patch))}
                        </span>
                        <span class="text-xs text-gray-400">{release.commits || 0} commits</span>
                        <%= if release.tag do %>
                          <span class="text-xs text-gray-400">Tag: {release.tag}</span>
                        <% end %>
                      </div>
                    </div>
                  </div>
                  <div class="flex items-center space-x-3">
                    <.button
                      class="text-sm bg-indigo-600 hover:bg-indigo-700 text-white"
                      phx-click="view-release"
                      phx-value-version={release.version}
                    >
                      📋 View Changelog
                    </.button>
                    <%= if release.artifacts do %>
                      <.button class="text-sm bg-green-600 hover:bg-green-700 text-white">
                        📦 Download
                      </.button>
                    <% end %>
                  </div>
                </div>

                <%= if release.changelog_preview do %>
                  <div class="mt-4 pl-14">
                    <div class="prose prose-sm prose-invert max-w-none">
                      <div class="text-gray-300 bg-gray-800 rounded p-3">
                        {String.slice(release.changelog_preview, 0, 200)}{if String.length(release.changelog_preview) > 200,
                          do: "..."}
                      </div>
                    </div>
                  </div>
                <% end %>
              </div>
            <% end %>

            <%= if Enum.empty?(@releases || []) do %>
              <div class="text-center py-12">
                <svg class="w-12 h-12 mx-auto mb-4 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M20 7l-8-4-8 4m16 0l-8 4m8-4v10l-8 4m0-10L4 7m8 4v10M9 9h6"
                  />
                </svg>
                <h3 class="text-lg font-medium text-gray-400 mb-2">No releases yet</h3>
                <p class="text-gray-500">Create your first release to see it here</p>
                <.button
                  class="mt-4 bg-indigo-600 hover:bg-indigo-700 text-white"
                  phx-click="switch-tab"
                  phx-value-tab="create"
                >
                  🚀 Create First Release
                </.button>
              </div>
            <% end %>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @doc """
  Analysis tab component showing commit analysis and version suggestions.
  """
  def analysis_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Analysis Controls -->
      <div class="bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-center justify-between mb-4">
          <h3 class="text-lg font-medium text-white">Commit Analysis</h3>
          <.button phx-click={@analyze_commits_event} class="bg-blue-600 hover:bg-blue-700 text-white">
            🔍 Analyze Commits
          </.button>
        </div>
        <p class="text-sm text-gray-400">
          Analyze git commits since the last release to determine the next version bump type.
        </p>
      </div>
      
    <!-- Analysis Results -->
      <%= if @version_analysis do %>
        <div class="grid grid-cols-1 lg:grid-cols-2 gap-6">
          <!-- Version Recommendation -->
          <div class="bg-gray-800 rounded-lg shadow p-6">
            <h4 class="text-lg font-medium text-white mb-4">Version Recommendation</h4>

            <div class="space-y-4">
              <div class="flex items-center justify-between py-3 px-4 bg-gray-700 rounded-lg">
                <span class="text-sm font-medium text-gray-300">Current Version</span>
                <span class="text-lg font-semibold text-white">v{@version_analysis.current_version}</span>
              </div>

              <div class="flex items-center justify-between py-3 px-4 bg-blue-600 rounded-lg">
                <span class="text-sm font-medium text-white">Suggested Version</span>
                <span class="text-lg font-semibold text-white">
                  <%= if @version_analysis.suggested_version do %>
                    v{@version_analysis.suggested_version}
                  <% else %>
                    No changes
                  <% end %>
                </span>
              </div>

              <%= if @version_analysis.bump_type do %>
                <div class="flex items-center justify-between py-3 px-4 bg-gray-700 rounded-lg">
                  <span class="text-sm font-medium text-gray-300">Bump Type</span>
                  <span class={[
                    "px-2.5 py-0.5 rounded-full text-xs font-medium",
                    case @version_analysis.bump_type do
                      :major -> "bg-red-500/10 text-red-300"
                      :minor -> "bg-yellow-500/10 text-yellow-300"
                      :patch -> "bg-green-500/10 text-green-300"
                      _ -> "bg-gray-500/10 text-gray-300"
                    end
                  ]}>
                    {String.upcase(to_string(@version_analysis.bump_type))}
                  </span>
                </div>
              <% end %>
            </div>
          </div>
          
    <!-- Commit Statistics -->
          <div class="bg-gray-800 rounded-lg shadow p-6">
            <h4 class="text-lg font-medium text-white mb-4">Commit Statistics</h4>

            <%= if @version_analysis.commits do %>
              <div class="space-y-3">
                <%= for {type, count} <- @version_analysis.commits do %>
                  <div class="flex items-center justify-between">
                    <span class="text-sm text-gray-300 capitalize">
                      {commit_type_icon(type)} {type}
                    </span>
                    <span class="text-sm font-medium text-white">{count}</span>
                  </div>
                <% end %>
              </div>
            <% else %>
              <p class="text-sm text-gray-400">No commit analysis available</p>
            <% end %>
          </div>
        </div>
        
    <!-- Breaking Changes Warning -->
        <%= if @version_analysis.breaking_changes && length(@version_analysis.breaking_changes) > 0 do %>
          <div class="bg-red-900 border border-red-700 rounded-lg p-6">
            <div class="flex items-start">
              <div class="flex-shrink-0">
                <svg class="w-6 h-6 text-red-400" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M12 9v2m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                  />
                </svg>
              </div>
              <div class="ml-3">
                <h3 class="text-sm font-medium text-red-200">Breaking Changes Detected</h3>
                <div class="mt-2 text-sm text-red-300">
                  <ul class="list-disc list-inside space-y-1">
                    <%= for breaking_change <- @version_analysis.breaking_changes do %>
                      <li>{breaking_change}</li>
                    <% end %>
                  </ul>
                </div>
              </div>
            </div>
          </div>
        <% end %>
        
    <!-- Changelog Preview -->
        <%= if @version_analysis.changelog_preview do %>
          <div class="bg-gray-800 rounded-lg shadow p-6">
            <h4 class="text-lg font-medium text-white mb-4">📋 Changelog Preview</h4>
            <div class="prose prose-invert max-w-none">
              <div class="bg-gray-900 rounded-lg p-4 font-mono text-sm text-gray-300 overflow-x-auto">
                {@version_analysis.changelog_preview}
              </div>
            </div>
          </div>
        <% end %>
      <% else %>
        <div class="bg-gray-800 rounded-lg shadow p-12 text-center">
          <svg class="w-12 h-12 mx-auto mb-4 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
            <path
              stroke-linecap="round"
              stroke-linejoin="round"
              stroke-width="2"
              d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v4a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
            />
          </svg>
          <h3 class="text-lg font-medium text-gray-400 mb-2">No Analysis Available</h3>
          <p class="text-gray-500 mb-4">
            Click "Analyze Commits" to analyze your git history and get version recommendations
          </p>
          <.button phx-click={@analyze_commits_event} class="bg-blue-600 hover:bg-blue-700 text-white">
            🔍 Analyze Commits
          </.button>
        </div>
      <% end %>
    </div>
    """
  end

  @doc """
  Create release tab component with release creation controls.
  """
  def create_release_tab(assigns) do
    ~H"""
    <div class="max-w-2xl mx-auto">
      <div class="bg-gray-800 rounded-lg shadow p-6">
        <h3 class="text-lg font-medium text-white mb-6">🚀 Create New Release</h3>

        <form phx-submit={@create_release_event} class="space-y-6">
          <!-- Version Selection -->
          <div>
            <label class="block text-sm font-medium text-gray-300 mb-2">
              Release Version
            </label>
            <div class="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
              <%= if @version_analysis && @version_analysis.suggested_version do %>
                <div class="col-span-3">
                  <div class="flex items-center p-3 bg-blue-600 rounded-lg">
                    <input
                      type="radio"
                      name="version"
                      value={@version_analysis.suggested_version}
                      checked
                      class="mr-3"
                    />
                    <div>
                      <span class="text-white font-medium">v{@version_analysis.suggested_version}</span>
                      <span class="text-blue-200 text-sm ml-2">(Recommended - {@version_analysis.bump_type})</span>
                    </div>
                  </div>
                </div>
              <% end %>

              <div>
                <label class="flex items-center p-3 bg-gray-700 rounded-lg hover:bg-gray-600 cursor-pointer">
                  <input type="radio" name="bump_type" value="patch" class="mr-3" />
                  <div>
                    <div class="text-white font-medium">Patch</div>
                    <div class="text-gray-400 text-xs">Bug fixes</div>
                  </div>
                </label>
              </div>

              <div>
                <label class="flex items-center p-3 bg-gray-700 rounded-lg hover:bg-gray-600 cursor-pointer">
                  <input type="radio" name="bump_type" value="minor" class="mr-3" />
                  <div>
                    <div class="text-white font-medium">Minor</div>
                    <div class="text-gray-400 text-xs">New features</div>
                  </div>
                </label>
              </div>

              <div>
                <label class="flex items-center p-3 bg-gray-700 rounded-lg hover:bg-gray-600 cursor-pointer">
                  <input type="radio" name="bump_type" value="major" class="mr-3" />
                  <div>
                    <div class="text-white font-medium">Major</div>
                    <div class="text-gray-400 text-xs">Breaking changes</div>
                  </div>
                </label>
              </div>
            </div>
          </div>
          
    <!-- Custom Version Input -->
          <div>
            <label for="custom_version" class="block text-sm font-medium text-gray-300 mb-2">
              Custom Version (optional)
            </label>
            <input
              type="text"
              name="version"
              id="custom_version"
              placeholder="e.g., 1.2.3"
              class="w-full px-3 py-2 bg-gray-700 border border-gray-600 rounded-md text-white placeholder-gray-400 focus:outline-none focus:ring-4 focus:ring-blue-500 focus:border-blue-500"
            />
            <p class="text-xs text-gray-400 mt-1">Leave empty to use automatic versioning</p>
          </div>
          
    <!-- Release Options -->
          <div class="space-y-3">
            <label class="flex items-center">
              <input type="checkbox" name="dry_run" value="true" class="mr-3 rounded" />
              <span class="text-sm text-gray-300">Dry run (preview changes without creating release)</span>
            </label>

            <label class="flex items-center">
              <input type="checkbox" name="push" value="true" class="mr-3 rounded" />
              <span class="text-sm text-gray-300">Push to remote repository</span>
            </label>
          </div>
          
    <!-- Actions -->
          <div class="flex items-center justify-between pt-4">
            <div class="text-sm text-gray-400">
              <%= if @version_analysis do %>
                Based on {@version_analysis.commits_count || 0} commits since last release
              <% else %>
                Run commit analysis for better version suggestions
              <% end %>
            </div>

            <div class="flex items-center space-x-3">
              <.button
                type="button"
                phx-click="switch-tab"
                phx-value-tab="analyze"
                class="bg-gray-600 hover:bg-gray-500 text-white"
              >
                🔍 Analyze First
              </.button>

              <.button
                type="submit"
                disabled={@creating_release}
                class="bg-green-600 hover:bg-green-700 text-white disabled:opacity-50"
              >
                <%= if @creating_release do %>
                  <svg
                    class="animate-spin -ml-1 mr-2 h-4 w-4 text-white"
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
                  Creating Release...
                <% else %>
                  🚀 Create Release
                <% end %>
              </.button>
            </div>
          </div>
        </form>
      </div>
    </div>
    """
  end

  @doc """
  Changelog tab component with full changelog display and download options.
  """
  def changelog_tab(assigns) do
    ~H"""
    <div class="space-y-6">
      <!-- Changelog Header -->
      <div class="bg-gray-800 rounded-lg shadow p-6">
        <div class="flex items-center justify-between">
          <div>
            <h3 class="text-lg font-medium text-white">📋 Changelog</h3>
            <p class="text-sm text-gray-400 mt-1">Complete release history and change documentation</p>
          </div>
          <div class="flex items-center space-x-3">
            <.button phx-click={@download_event} class="bg-indigo-600 hover:bg-indigo-700 text-white">
              📥 Download CHANGELOG.md
            </.button>
            <.button class="bg-gray-600 hover:bg-gray-500 text-white">
              🔗 Copy Link
            </.button>
          </div>
        </div>
      </div>
      
    <!-- Changelog Content -->
      <div class="bg-gray-800 rounded-lg shadow">
        <div class="p-6">
          <%= if @releases && length(@releases) > 0 do %>
            <div class="prose prose-invert max-w-none">
              <!-- Header -->
              <div class="border-b border-gray-700 pb-4 mb-6">
                <h1 class="text-2xl font-bold text-white">Changelog</h1>
                <p class="text-gray-400">All notable changes to the Prismatic Platform will be documented in this file.</p>
                <p class="text-sm text-gray-500">
                  The format is based on <a
                    href="https://keepachangelog.com/en/1.0.0/"
                    class="text-blue-400 hover:text-blue-300"
                  >Keep a Changelog</a>, and this project adheres to <a
                    href="https://semver.org/spec/v2.0.0.html"
                    class="text-blue-400 hover:text-blue-300"
                  >Semantic Versioning</a>.
                </p>
              </div>
              
    <!-- Release Entries -->
              <%= for release <- @releases do %>
                <div class="mb-8 bg-gray-900 rounded-lg p-6">
                  <div class="flex items-center justify-between mb-4">
                    <h2 class="text-xl font-semibold text-white">
                      [{release.version}] - {format_date(release.date)}
                    </h2>
                    <div class="flex items-center space-x-2">
                      <span class={[
                        "px-2.5 py-0.5 rounded-full text-xs font-medium",
                        case release.bump_type do
                          :major -> "bg-red-500/10 text-red-300"
                          :minor -> "bg-yellow-500/10 text-yellow-300"
                          :patch -> "bg-green-500/10 text-green-300"
                          _ -> "bg-gray-500/10 text-gray-300"
                        end
                      ]}>
                        {String.upcase(to_string(release.bump_type || :patch))}
                      </span>
                      <%= if release.tag do %>
                        <a
                          href={"#{get_repo_url()}/releases/tag/#{release.tag}"}
                          class="text-blue-400 hover:text-blue-300 text-sm"
                        >
                          {release.tag}
                        </a>
                      <% end %>
                    </div>
                  </div>
                  
    <!-- Release Notes -->
                  <%= if release.changelog do %>
                    <div class="text-gray-300 space-y-3">
                      {raw(format_changelog_markdown(release.changelog))}
                    </div>
                  <% else %>
                    <div class="text-gray-400 italic">
                      <p>📝 {release.commits || 0} commits • Release notes generated automatically</p>
                    </div>
                  <% end %>
                  
    <!-- Links -->
                  <div class="mt-4 pt-4 border-t border-gray-700 flex items-center justify-between">
                    <div class="text-sm text-gray-400">
                      Released {format_date(release.date)}
                      <%= if release.commits do %>
                        • {release.commits} commits
                      <% end %>
                    </div>
                    <div class="flex items-center space-x-3">
                      <%= if release.compare_url do %>
                        <a href={release.compare_url} class="text-blue-400 hover:text-blue-300 text-sm">
                          📊 Compare Changes
                        </a>
                      <% end %>
                      <%= if release.tag do %>
                        <a
                          href={"#{get_repo_url()}/releases/tag/#{release.tag}"}
                          class="text-blue-400 hover:text-blue-300 text-sm"
                        >
                          🏷️ View Release
                        </a>
                      <% end %>
                    </div>
                  </div>
                </div>
              <% end %>
            </div>
            
    <!-- Load More -->
            <%= if length(@releases) >= 10 do %>
              <div class="text-center pt-6">
                <.button class="bg-gray-600 hover:bg-gray-500 text-white">
                  Load More Releases
                </.button>
              </div>
            <% end %>
          <% else %>
            <!-- Empty State -->
            <div class="text-center py-12">
              <svg class="w-12 h-12 mx-auto mb-4 text-gray-500" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              <h3 class="text-lg font-medium text-gray-400 mb-2">No Changelog Available</h3>
              <p class="text-gray-500 mb-4">Create your first release to generate changelog entries</p>
              <.button class="bg-green-600 hover:bg-green-700 text-white" phx-click="switch-tab" phx-value-tab="create">
                🚀 Create First Release
              </.button>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  # Helper Functions

  defp format_date(date) when is_binary(date), do: date
  defp format_date(%Date{} = date), do: Date.to_string(date)
  defp format_date(%DateTime{} = datetime), do: datetime |> DateTime.to_date() |> Date.to_string()
  defp format_date(_), do: "Unknown"

  defp commit_type_icon(type) do
    case type do
      :feat -> "✨"
      :fix -> "🐛"
      :perf -> "⚡"
      :refactor -> "♻️"
      :docs -> "📚"
      :test -> "🧪"
      :chore -> "🔧"
      :style -> "💄"
      :build -> "📦"
      :ci -> "👷"
      _ -> "📝"
    end
  end

  # SECURITY FIX: Sanitize markdown to prevent XSS attacks
  # HTML-escape all content before applying formatting to prevent script injection
  defp format_changelog_markdown(markdown) do
    markdown
    |> Phoenix.HTML.html_escape()
    |> Phoenix.HTML.safe_to_string()
    |> String.replace(~r/^### (.+)$/m, "<h3 class=\"text-lg font-semibold text-white mt-4 mb-2\">\\1</h3>")
    |> String.replace(~r/^- (.+)$/m, "<li class=\"ml-4\">\\1</li>")
    |> String.replace(~r{\*\*(.+?)\*\*}, "<strong class=\"text-white\">\\1</strong>")
    |> String.replace(~r{`(.+?)`}, "<code class=\"bg-gray-700 px-1 py-0.5 rounded text-sm\">\\1</code>")
  end

  defp get_repo_url do
    System.get_env("CI_PROJECT_URL", "")
  end
end
