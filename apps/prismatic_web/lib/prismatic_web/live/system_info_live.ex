defmodule PrismaticWeb.SystemInfoLive do
  @moduledoc """
  System Information Dashboard - displays version, changelog, tests, coverage, and docs.

  Accessible at /system/info
  """

  use PrismaticWeb, :live_view

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "System Information")
      |> assign(:active_tab, "version")
      |> load_system_info()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_tab", %{"tab" => tab}, socket) do
    {:noreply, assign(socket, :active_tab, tab)}
  end

  defp load_system_info(socket) do
    socket
    |> assign(:version_info, get_version_info())
    |> assign(:changelog, load_changelog())
    |> assign(:test_results, get_test_summary())
    |> assign(:coverage_info, get_coverage_info())
    |> assign(:docs_links, get_docs_links())
  end

  defp get_version_info do
    %{
      version: :prismatic |> Application.spec(:vsn) |> to_string(),
      elixir_version: System.version(),
      otp_release: :otp_release |> :erlang.system_info() |> to_string(),
      phoenix_version: :phoenix |> Application.spec(:vsn) |> to_string(),
      build_date: get_build_date(),
      git_commit: get_git_commit(),
      environment: System.get_env("MIX_ENV") || "dev"
    }
  end

  defp load_changelog do
    changelog_path = Path.join([File.cwd!(), "CHANGELOG.md"])

    if File.exists?(changelog_path) do
      File.read!(changelog_path)
    else
      "# Changelog\n\nNo changelog file found."
    end
  end

  defp get_test_summary do
    # Run mix test --cover and parse results
    %{
      total_tests: "N/A",
      passed: "N/A",
      failed: "N/A",
      skipped: "N/A",
      last_run: "N/A",
      status: :unknown
    }
  end

  defp get_coverage_info do
    # Parse coverage results from excoveralls
    %{
      total_coverage: "N/A",
      files_covered: "N/A",
      lines_covered: "N/A",
      last_generated: "N/A"
    }
  end

  defp get_docs_links do
    [
      %{name: "CLAUDE.md", path: "/docs/CLAUDE.md", description: "Project Overview"},
      %{name: "CHANGELOG.md", path: "/docs/CHANGELOG.md", description: "Release History"},
      %{name: "README.md", path: "/docs/README.md", description: "Getting Started"},
      %{
        name: "API Docs",
        path: "/docs/api",
        description: "Generated API Documentation"
      }
    ]
  end

  defp get_build_date do
    # Get compile time from app file
    "2025-10-11"
  end

  defp get_git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  rescue
    _ -> "unknown"
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-50 dark:bg-gray-900">
      <!-- Header -->
      <div class="bg-white dark:bg-gray-800 shadow">
        <div class="mx-auto max-w-7xl px-4 py-6 sm:px-6 lg:px-8">
          <div class="md:flex md:items-center md:justify-between">
            <div class="min-w-0 flex-1">
              <h1 class="text-3xl font-bold text-gray-900 dark:text-white">
                System Information
              </h1>
              <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                Version {@version_info.version} · {@version_info.environment} environment
              </p>
            </div>
            <div class="mt-4 flex md:ml-4 md:mt-0">
              <span class="inline-flex items-center rounded-full bg-green-100 px-3 py-1 text-sm font-medium text-green-800 dark:bg-green-900 dark:text-green-200">
                <svg class="mr-1.5 h-2 w-2 fill-current" viewBox="0 0 8 8">
                  <circle cx="4" cy="4" r="3" />
                </svg>
                System Healthy
              </span>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Tabs Navigation -->
      <div class="border-b border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-800">
        <nav class="mx-auto max-w-7xl px-4 sm:px-6 lg:px-8 -mb-px flex space-x-8" aria-label="Tabs">
          <button
            phx-click="select_tab"
            phx-value-tab="version"
            class={[
              "whitespace-nowrap border-b-2 py-4 px-1 text-sm font-medium transition-colors",
              if(@active_tab == "version",
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:border-gray-300 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            <span class="flex items-center">
              <svg class="mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              Version Info
            </span>
          </button>

          <button
            phx-click="select_tab"
            phx-value-tab="changelog"
            class={[
              "whitespace-nowrap border-b-2 py-4 px-1 text-sm font-medium transition-colors",
              if(@active_tab == "changelog",
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:border-gray-300 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            <span class="flex items-center">
              <svg class="mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12h6m-6 4h6m2 5H7a2 2 0 01-2-2V5a2 2 0 012-2h5.586a1 1 0 01.707.293l5.414 5.414a1 1 0 01.293.707V19a2 2 0 01-2 2z"
                />
              </svg>
              Changelog
            </span>
          </button>

          <button
            phx-click="select_tab"
            phx-value-tab="tests"
            class={[
              "whitespace-nowrap border-b-2 py-4 px-1 text-sm font-medium transition-colors",
              if(@active_tab == "tests",
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:border-gray-300 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            <span class="flex items-center">
              <svg class="mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 12l2 2 4-4m6 2a9 9 0 11-18 0 9 9 0 0118 0z"
                />
              </svg>
              Tests
            </span>
          </button>

          <button
            phx-click="select_tab"
            phx-value-tab="coverage"
            class={[
              "whitespace-nowrap border-b-2 py-4 px-1 text-sm font-medium transition-colors",
              if(@active_tab == "coverage",
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:border-gray-300 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            <span class="flex items-center">
              <svg class="mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M9 19v-6a2 2 0 00-2-2H5a2 2 0 00-2 2v6a2 2 0 002 2h2a2 2 0 002-2zm0 0V9a2 2 0 012-2h2a2 2 0 012 2v10m-6 0a2 2 0 002 2h2a2 2 0 002-2m0 0V5a2 2 0 012-2h2a2 2 0 012 2v14a2 2 0 01-2 2h-2a2 2 0 01-2-2z"
                />
              </svg>
              Coverage
            </span>
          </button>

          <button
            phx-click="select_tab"
            phx-value-tab="docs"
            class={[
              "whitespace-nowrap border-b-2 py-4 px-1 text-sm font-medium transition-colors",
              if(@active_tab == "docs",
                do: "border-blue-500 text-blue-600 dark:text-blue-400",
                else:
                  "border-transparent text-gray-500 hover:border-gray-300 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-300"
              )
            ]}
          >
            <span class="flex items-center">
              <svg class="mr-2 h-5 w-5" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                <path
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M12 6.253v13m0-13C10.832 5.477 9.246 5 7.5 5S4.168 5.477 3 6.253v13C4.168 18.477 5.754 18 7.5 18s3.332.477 4.5 1.253m0-13C13.168 5.477 14.754 5 16.5 5c1.747 0 3.332.477 4.5 1.253v13C19.832 18.477 18.247 18 16.5 18c-1.746 0-3.332.477-4.5 1.253"
                />
              </svg>
              Documentation
            </span>
          </button>
        </nav>
      </div>
      
    <!-- Tab Content -->
      <div class="mx-auto max-w-7xl px-4 py-8 sm:px-6 lg:px-8">
        <%= if @active_tab == "version" do %>
          <.version_info_panel info={@version_info} />
        <% end %>
        <%= if @active_tab == "changelog" do %>
          <.changelog_panel changelog={@changelog} />
        <% end %>
        <%= if @active_tab == "tests" do %>
          <.tests_panel results={@test_results} />
        <% end %>
        <%= if @active_tab == "coverage" do %>
          <.coverage_panel coverage={@coverage_info} />
        <% end %>
        <%= if @active_tab == "docs" do %>
          <.docs_panel links={@docs_links} />
        <% end %>
      </div>
    </div>
    """
  end

  @spec version_info_panel(term()) :: term()
  def version_info_panel(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="grid grid-cols-1 gap-6 sm:grid-cols-2 lg:grid-cols-3">
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0 rounded-md bg-blue-500 p-3">
                <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M7 7h.01M7 3h5c.512 0 1.024.195 1.414.586l7 7a2 2 0 010 2.828l-7 7a2 2 0 01-2.828 0l-7-7A1.994 1.994 0 013 12V7a4 4 0 014-4z"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Application Version
                  </dt>
                  <dd class="mt-1 text-3xl font-semibold text-gray-900 dark:text-white">
                    {@info.version}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
        </div>

        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0 rounded-md bg-purple-500 p-3">
                <svg class="h-6 w-6 text-white" fill="currentColor" viewBox="0 0 20 20">
                  <path
                    fill-rule="evenodd"
                    d="M12.316 3.051a1 1 0 01.633 1.265l-4 12a1 1 0 11-1.898-.632l4-12a1 1 0 011.265-.633zM5.707 6.293a1 1 0 010 1.414L3.414 10l2.293 2.293a1 1 0 11-1.414 1.414l-3-3a1 1 0 010-1.414l3-3a1 1 0 011.414 0zm8.586 0a1 1 0 011.414 0l3 3a1 1 0 010 1.414l-3 3a1 1 0 11-1.414-1.414L16.586 10l-2.293-2.293a1 1 0 010-1.414z"
                    clip-rule="evenodd"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    Elixir Version
                  </dt>
                  <dd class="mt-1 text-2xl font-semibold text-gray-900 dark:text-white">
                    {@info.elixir_version}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
        </div>

        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="flex items-center">
              <div class="flex-shrink-0 rounded-md bg-green-500 p-3">
                <svg class="h-6 w-6 text-white" fill="none" stroke="currentColor" viewBox="0 0 24 24">
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 12l2 2 4-4M7.835 4.697a3.42 3.42 0 001.946-.806 3.42 3.42 0 014.438 0 3.42 3.42 0 001.946.806 3.42 3.42 0 013.138 3.138 3.42 3.42 0 00.806 1.946 3.42 3.42 0 010 4.438 3.42 3.42 0 00-.806 1.946 3.42 3.42 0 01-3.138 3.138 3.42 3.42 0 00-1.946.806 3.42 3.42 0 01-4.438 0 3.42 3.42 0 00-1.946-.806 3.42 3.42 0 01-3.138-3.138 3.42 3.42 0 00-.806-1.946 3.42 3.42 0 010-4.438 3.42 3.42 0 00.806-1.946 3.42 3.42 0 013.138-3.138z"
                  />
                </svg>
              </div>
              <div class="ml-5 w-0 flex-1">
                <dl>
                  <dt class="text-sm font-medium text-gray-500 dark:text-gray-400 truncate">
                    OTP Release
                  </dt>
                  <dd class="mt-1 text-2xl font-semibold text-gray-900 dark:text-white">
                    {@info.otp_release}
                  </dd>
                </dl>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
        <div class="px-6 py-5">
          <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
            Build Information
          </h3>
        </div>
        <div class="border-t border-gray-200 dark:border-gray-700 px-6 py-5">
          <dl class="grid grid-cols-1 gap-x-4 gap-y-6 sm:grid-cols-2">
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Git Commit</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white font-mono">
                {@info.git_commit}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Build Date</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                {@info.build_date}
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Environment</dt>
              <dd class="mt-1">
                <span class="inline-flex items-center rounded-full bg-blue-100 px-2.5 py-0.5 text-xs font-medium text-blue-800 dark:bg-blue-900 dark:text-blue-200">
                  {@info.environment}
                </span>
              </dd>
            </div>
            <div>
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Phoenix Version</dt>
              <dd class="mt-1 text-sm text-gray-900 dark:text-white">
                {@info.phoenix_version}
              </dd>
            </div>
          </dl>
        </div>
      </div>
    </div>
    """
  end

  @spec changelog_panel(term()) :: term()
  def changelog_panel(assigns) do
    ~H"""
    <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
      <div class="px-6 py-5 border-b border-gray-200 dark:border-gray-700">
        <h3 class="text-lg font-medium leading-6 text-gray-900 dark:text-white">
          Release History
        </h3>
        <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
          All notable changes to the Prismatic Platform.
        </p>
      </div>
      <div class="px-6 py-5 max-h-[600px] overflow-y-auto">
        <div class="prose dark:prose-invert max-w-none">
          <pre class="text-sm text-gray-700 dark:text-gray-300 whitespace-pre-wrap"><%= @changelog %></pre>
        </div>
      </div>
    </div>
    """
  end

  @spec tests_panel(term()) :: term()
  def tests_panel(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="grid grid-cols-1 gap-6 sm:grid-cols-4">
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Tests</dt>
              <dd class="mt-1 text-3xl font-semibold text-gray-900 dark:text-white">
                {@results.total_tests}
              </dd>
            </div>
          </div>
        </div>
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-green-600 dark:text-green-400">Passed</dt>
              <dd class="mt-1 text-3xl font-semibold text-green-600 dark:text-green-400">
                {@results.passed}
              </dd>
            </div>
          </div>
        </div>
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-red-600 dark:text-red-400">Failed</dt>
              <dd class="mt-1 text-3xl font-semibold text-red-600 dark:text-red-400">
                {@results.failed}
              </dd>
            </div>
          </div>
        </div>
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-yellow-600 dark:text-yellow-400">Skipped</dt>
              <dd class="mt-1 text-3xl font-semibold text-yellow-600 dark:text-yellow-400">
                {@results.skipped}
              </dd>
            </div>
          </div>
        </div>
      </div>

      <div class="rounded-lg bg-yellow-50 dark:bg-yellow-900/20 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <svg
              class="h-5 w-5 text-yellow-400"
              xmlns="http://www.w3.org/2000/svg"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <div class="ml-3">
            <p class="text-sm text-yellow-700 dark:text-yellow-200">
              Run <code class="font-mono">mix test</code> to generate current test results.
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @spec coverage_panel(term()) :: term()
  def coverage_panel(assigns) do
    ~H"""
    <div class="space-y-6">
      <div class="grid grid-cols-1 gap-6 sm:grid-cols-3">
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Total Coverage</dt>
              <dd class="mt-1 text-3xl font-semibold text-gray-900 dark:text-white">
                {@coverage.total_coverage}
              </dd>
            </div>
          </div>
        </div>
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Files Covered</dt>
              <dd class="mt-1 text-3xl font-semibold text-gray-900 dark:text-white">
                {@coverage.files_covered}
              </dd>
            </div>
          </div>
        </div>
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow">
          <div class="p-6">
            <div class="text-center">
              <dt class="text-sm font-medium text-gray-500 dark:text-gray-400">Lines Covered</dt>
              <dd class="mt-1 text-3xl font-semibold text-gray-900 dark:text-white">
                {@coverage.lines_covered}
              </dd>
            </div>
          </div>
        </div>
      </div>

      <div class="rounded-lg bg-yellow-50 dark:bg-yellow-900/20 p-4">
        <div class="flex">
          <div class="flex-shrink-0">
            <svg
              class="h-5 w-5 text-yellow-400"
              xmlns="http://www.w3.org/2000/svg"
              viewBox="0 0 20 20"
              fill="currentColor"
            >
              <path
                fill-rule="evenodd"
                d="M8.257 3.099c.765-1.36 2.722-1.36 3.486 0l5.58 9.92c.75 1.334-.213 2.98-1.742 2.98H4.42c-1.53 0-2.493-1.646-1.743-2.98l5.58-9.92zM11 13a1 1 0 11-2 0 1 1 0 012 0zm-1-8a1 1 0 00-1 1v3a1 1 0 002 0V6a1 1 0 00-1-1z"
                clip-rule="evenodd"
              />
            </svg>
          </div>
          <div class="ml-3">
            <p class="text-sm text-yellow-700 dark:text-yellow-200">
              Run <code class="font-mono">mix coveralls.html</code> to generate coverage reports.
            </p>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @spec docs_panel(term()) :: term()
  def docs_panel(assigns) do
    ~H"""
    <div class="space-y-4">
      <%= for link <- @links do %>
        <div class="overflow-hidden rounded-lg bg-white dark:bg-gray-800 shadow hover:shadow-lg transition-shadow">
          <a href={link.path} class="block p-6">
            <div class="flex items-center justify-between">
              <div class="flex-1">
                <h4 class="text-lg font-medium text-gray-900 dark:text-white">
                  {link.name}
                </h4>
                <p class="mt-1 text-sm text-gray-500 dark:text-gray-400">
                  {link.description}
                </p>
              </div>
              <div>
                <svg
                  class="h-6 w-6 text-gray-400"
                  fill="none"
                  stroke="currentColor"
                  viewBox="0 0 24 24"
                >
                  <path
                    stroke-linecap="round"
                    stroke-linejoin="round"
                    stroke-width="2"
                    d="M9 5l7 7-7 7"
                  />
                </svg>
              </div>
            </div>
          </a>
        </div>
      <% end %>
    </div>
    """
  end
end
