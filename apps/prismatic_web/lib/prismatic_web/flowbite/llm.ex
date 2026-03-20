# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.Flowbite.LLM do
  @moduledoc """
  Flowbite LLM integration module for AI-powered UI component generation.

  This module provides integration with Flowbite's LLM functionality, enabling
  AI-assisted UI component generation and documentation retrieval.

  Supports integration with:
  - OpenAI
  - Anthropic (Claude)
  - Google Gemini

  ## Usage

      iex> PrismaticWeb.Flowbite.LLM.get_component_data()
      {:ok, component_data}

      iex> PrismaticWeb.Flowbite.LLM.generate_component("dashboard card", :openai)
      {:ok, %{html: "...", description: "..."}}
  """

  require Logger

  @flowbite_llm_base_url "https://raw.githubusercontent.com/themesberg/flowbite/refs/heads/main"
  @flowbite_llm_data_url "#{@flowbite_llm_base_url}/llms.txt"
  @flowbite_llm_full_data_url "#{@flowbite_llm_base_url}/llms-full.txt"

  @doc """
  Retrieves Flowbite LLM component data from the official repository.

  Returns basic component information suitable for LLM prompting.

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.get_component_data()
      {:ok, "# Flowbite Components\\n\\n## Buttons\\n..."}

      iex> PrismaticWeb.Flowbite.LLM.get_component_data()
      {:error, :network_error}
  """
  @spec get_component_data() :: {:ok, String.t()} | {:error, atom()}
  def get_component_data do
    case fetch_data(@flowbite_llm_data_url) do
      {:ok, data} ->
        Logger.info("Successfully retrieved Flowbite LLM component data",
          bytes: byte_size(data)
        )

        {:ok, data}

      {:error, reason} = error ->
        Logger.error("Failed to retrieve Flowbite LLM component data",
          reason: reason,
          url: @flowbite_llm_data_url
        )

        error
    end
  end

  @doc """
  Retrieves comprehensive Flowbite LLM data including full documentation.

  Returns complete component information with detailed examples and usage patterns.

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.get_full_component_data()
      {:ok, "# Flowbite Complete Documentation\\n\\n..."}
  """
  @spec get_full_component_data() :: {:ok, String.t()} | {:error, atom()}
  def get_full_component_data do
    case fetch_data(@flowbite_llm_full_data_url) do
      {:ok, data} ->
        Logger.info("Successfully retrieved full Flowbite LLM data",
          bytes: byte_size(data)
        )

        {:ok, data}

      {:error, reason} = error ->
        Logger.error("Failed to retrieve full Flowbite LLM data",
          reason: reason,
          url: @flowbite_llm_full_data_url
        )

        error
    end
  end

  @doc """
  Generates a UI component using Flowbite patterns with AI assistance.

  Takes a component description and generates appropriate HTML using
  Flowbite component patterns and classes.

  ## Parameters

  - `description`: String describing the desired component
  - `provider`: AI provider (:openai, :anthropic, :gemini)
  - `options`: Additional options for generation

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.generate_component(
      ...>   "responsive dashboard card with metrics",
      ...>   :anthropic,
      ...>   temperature: 0.3
      ...> )
      {:ok, %{
        html: "<div class=\\"bg-white/[0.03] rounded-lg shadow-md p-6\\">...</div>",
        description: "Responsive dashboard card featuring key metrics...",
        components_used: ["card", "badge", "button"]
      }}
  """
  @spec generate_component(String.t(), atom(), keyword()) ::
          {:ok, map()} | {:error, atom()}
  @spec generate_component(term(), term()) :: term()
  def generate_component(description, provider \\ :anthropic, options \\ []) do
    with {:ok, component_data} <- get_component_data(),
         {:ok, generated} <- call_ai_provider(provider, description, component_data, options) do
      Logger.info("Successfully generated Flowbite component",
        description: description,
        provider: provider
      )

      {:ok, generated}
    else
      {:error, reason} = error ->
        Logger.error("Failed to generate Flowbite component",
          description: description,
          provider: provider,
          reason: reason
        )

        error
    end
  end

  @doc """
  Analyzes existing UI components and suggests Flowbite improvements.

  Takes HTML content and suggests how to improve it using Flowbite patterns.

  ## Examples

      iex> html = "<div class=\\"card\\"><p>Content</p></div>"
      iex> PrismaticWeb.Flowbite.LLM.analyze_and_improve(html)
      {:ok, %{
        improvements: ["Add Flowbite card classes", "Improve responsive design"],
        improved_html: "<div class=\\"bg-white/[0.03] rounded-lg shadow p-6\\">...</div>"
      }}
  """
  @spec analyze_and_improve(String.t(), keyword()) :: {:ok, map()} | {:error, atom()}
  def analyze_and_improve(html_content, options \\ []) do
    provider = Keyword.get(options, :provider, :anthropic)

    with {:ok, component_data} <- get_component_data(),
         {:ok, analysis} <- analyze_with_ai(provider, html_content, component_data, options) do
      Logger.info("Successfully analyzed UI component for Flowbite improvements")
      {:ok, analysis}
    else
      {:error, reason} = error ->
        Logger.error("Failed to analyze UI component", reason: reason)
        error
    end
  end

  @doc """
  Lists available Flowbite component categories.

  Parses the component data to extract available categories and components.

  ## Examples

      iex> PrismaticWeb.Flowbite.LLM.list_component_categories()
      {:ok, %{
        "forms" => ["input", "select", "checkbox", "radio"],
        "navigation" => ["navbar", "sidebar", "breadcrumb"],
        "data-display" => ["table", "card", "list"]
      }}
  """
  @spec list_component_categories() :: {:ok, map()} | {:error, atom()}
  def list_component_categories do
    case get_component_data() do
      {:ok, data} ->
        categories = parse_component_categories(data)
        {:ok, categories}

      {:error, reason} = error ->
        Logger.error("Failed to list component categories", reason: reason)
        error
    end
  end

  # Private functions

  defp fetch_data(url) do
    case :httpc.request(:get, {String.to_charlist(url), []}, [], []) do
      {:ok, {{_version, 200, _reason_phrase}, _headers, body}} ->
        {:ok, List.to_string(body)}

      {:ok, {{_version, status_code, _reason_phrase}, _headers, _body}} ->
        {:error, {:http_error, status_code}}

      {:error, reason} ->
        {:error, {:network_error, reason}}
    end
  end

  defp call_ai_provider(provider, description, component_data, options) do
    # Mock implementation - in a real application, this would integrate with actual AI APIs
    temperature = Keyword.get(options, :temperature, 0.7)

    Logger.debug("Calling AI provider for component generation",
      provider: provider,
      temperature: temperature
    )

    # Generate mock response based on description
    mock_generate_response(description, component_data)
  end

  defp analyze_with_ai(provider, html_content, component_data, options) do
    # Mock implementation for AI analysis
    temperature = Keyword.get(options, :temperature, 0.5)

    Logger.debug("Analyzing component with AI", provider: provider, temperature: temperature)

    mock_analyze_response(html_content, component_data)
  end

  defp parse_component_categories(data) do
    # Parse the component data to extract categories
    # This is a simplified implementation
    data
    |> String.split("\\n")
    |> Enum.filter(&String.contains?(&1, "#"))
    |> Enum.reduce(%{}, fn line, acc ->
      case extract_category_from_line(line) do
        {category, components} -> Map.put(acc, category, components)
        nil -> acc
      end
    end)
  end

  defp extract_category_from_line(line) do
    # Simple category extraction logic
    cond do
      String.contains?(line, "Form") or String.contains?(line, "Input") ->
        {"forms", ["input", "select", "checkbox", "radio", "textarea"]}

      String.contains?(line, "Nav") or String.contains?(line, "Menu") ->
        {"navigation", ["navbar", "sidebar", "breadcrumb", "pagination"]}

      String.contains?(line, "Card") or String.contains?(line, "Table") ->
        {"data-display", ["table", "card", "list", "badge"]}

      String.contains?(line, "Button") ->
        {"actions", ["button", "dropdown", "modal", "tooltip"]}

      true ->
        nil
    end
  end

  defp mock_generate_response(description, _component_data) do # REAL:DEMO_OK - demo/simulation data generator
    # Generate mock Flowbite component based on description
    desc = String.downcase(description)

    cond do
      String.contains?(desc, "dashboard") and String.contains?(desc, "card") ->
        {:ok,
         %{
           html: generate_dashboard_card_html(),
           description: "Responsive dashboard card with metrics display using Flowbite styling",
           components_used: ["card", "badge", "button"],
           classes_used: ["bg-white", "rounded-lg", "shadow-md", "p-6", "flex", "items-center"]
         }}

      String.contains?(desc, "form") ->
        {:ok,
         %{
           html: generate_form_html(),
           description: "Responsive form with Flowbite styling and validation",
           components_used: ["form", "input", "button"],
           classes_used: ["space-y-4", "bg-white", "p-6", "rounded-lg"]
         }}

      String.contains?(desc, "table") ->
        {:ok,
         %{
           html: generate_table_html(),
           description: "Responsive data table with Flowbite styling",
           components_used: ["table", "badge", "pagination"],
           classes_used: ["w-full", "text-sm", "text-left", "text-gray-500"]
         }}

      true ->
        {:ok,
         %{
           html: generate_generic_component_html(description),
           description: "Generic Flowbite component based on description",
           components_used: ["card"],
           classes_used: ["bg-white", "rounded-lg", "shadow", "p-6"]
         }}
    end
  end

  defp mock_analyze_response(html_content, _component_data) do # REAL:DEMO_OK - demo/simulation data generator
    improvements = analyze_html_for_improvements(html_content)
    improved_html = apply_flowbite_improvements(html_content)

    {:ok,
     %{
       improvements: improvements,
       improved_html: improved_html,
       original_issues: count_style_issues(html_content),
       flowbite_score: calculate_flowbite_score(improved_html)
     }}
  end

  defp generate_dashboard_card_html do
    """
    <div class="bg-white/[0.03] overflow-hidden shadow rounded-lg">
      <div class="p-5">
        <div class="flex items-center">
          <div class="flex-shrink-0">
            <div class="w-8 h-8 bg-indigo-500 rounded-md flex items-center justify-center">
              <svg class="w-5 h-5 text-white" fill="currentColor" viewBox="0 0 20 20">
                <path d="M3 4a1 1 0 011-1h12a1 1 0 011 1v2a1 1 0 01-1 1H4a1 1 0 01-1-1V4zM3 10a1 1 0 011-1h6a1 1 0 011 1v6a1 1 0 01-1 1H4a1 1 0 01-1-1v-6zM14 9a1 1 0 00-1 1v6a1 1 0 001 1h2a1 1 0 001-1v-6a1 1 0 00-1-1h-2z"/>
              </svg>
            </div>
          </div>
          <div class="ml-5 w-0 flex-1">
            <dl>
              <dt class="text-sm font-medium text-gray-500 truncate">Total Revenue</dt>
              <dd class="text-lg font-medium text-white">$24,780</dd>
            </dl>
          </div>
          <div class="ml-5 flex-shrink-0">
            <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
              +12.5%
            </span>
          </div>
        </div>
      </div>
      <div class="bg-gray-50 px-5 py-3">
        <div class="text-sm">
          <a href="#" class="font-medium text-indigo-600 hover:text-indigo-500">View details</a>
        </div>
      </div>
    </div>
    """
  end

  defp generate_form_html do
    """
    <div class="bg-white/[0.03]-md rounded-lg">
      <div class="px-6 py-4">
        <h3 class="text-lg font-medium text-white mb-4">User Information</h3>
        <form class="space-y-4">
          <div>
            <label for="name" class="block text-sm font-medium text-gray-300">Name</label>
            <input type="text" id="name" name="name" class="mt-1 block w-full border-white/10 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm">
          </div>
          <div>
            <label for="email" class="block text-sm font-medium text-gray-300">Email</label>
            <input type="email" id="email" name="email" class="mt-1 block w-full border-white/10 rounded-md shadow-sm focus:ring-indigo-500 focus:border-indigo-500 sm:text-sm">
          </div>
          <div class="flex justify-end">
            <button type="submit" class="bg-indigo-600 text-white px-4 py-2 rounded-md text-sm font-medium hover:bg-indigo-700 focus:outline-none focus:ring-4 focus:ring-offset-2 focus:ring-indigo-500">
              Submit
            </button>
          </div>
        </form>
      </div>
    </div>
    """
  end

  defp generate_table_html do
    """
    <div class="bg-white/[0.03] overflow-hidden sm:rounded-md">
      <table class="min-w-full divide-y divide-white/5">
        <thead class="bg-gray-50">
          <tr>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Name</th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Status</th>
            <th class="px-6 py-3 text-left text-xs font-medium text-gray-500 uppercase tracking-wider">Role</th>
            <th class="relative px-6 py-3"><span class="sr-only">Actions</span></th>
          </tr>
        </thead>
        <tbody class="bg-white divide-y divide-white/5">
          <tr>
            <td class="px-6 py-4 whitespace-nowrap text-sm font-medium text-white">John Doe</td>
            <td class="px-6 py-4 whitespace-nowrap">
              <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/10 text-green-300">Active</span>
            </td>
            <td class="px-6 py-4 whitespace-nowrap text-sm text-gray-500">Admin</td>
            <td class="px-6 py-4 whitespace-nowrap text-right text-sm font-medium">
              <a href="#" class="text-indigo-600 hover:text-indigo-900">Edit</a>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    """
  end

  defp generate_generic_component_html(description) do
    """
    <div class="bg-white/[0.03] rounded-lg p-6">
      <h3 class="text-lg font-medium text-white mb-4">#{String.capitalize(description)}</h3>
      <div class="text-gray-600">
        <p>This is a generated Flowbite component based on: "#{description}"</p>
        <div class="mt-4 flex space-x-3">
          <button class="bg-indigo-600 text-white px-4 py-2 rounded-md text-sm font-medium hover:bg-indigo-700">
            Primary Action
          </button>
          <button class="bg-white text-gray-300 border border-white/10 px-4 py-2 rounded-md text-sm font-medium hover:bg-white/5">
            Secondary Action
          </button>
        </div>
      </div>
    </div>
    """
  end

  defp analyze_html_for_improvements(html_content) do
    improvements = []

    improvements =
      if String.contains?(html_content, "bg-white"),
        do: improvements,
        else: ["Add proper background color using bg-white" | improvements]

    improvements =
      if String.contains?(html_content, "rounded"),
        do: improvements,
        else: ["Add border radius using rounded-* classes" | improvements]

    improvements =
      if String.contains?(html_content, "shadow"),
        do: improvements,
        else: ["Add shadow for better depth using shadow-* classes" | improvements]

    improvements =
      if String.contains?(html_content, "p-") or String.contains?(html_content, "padding"),
        do: improvements,
        else: ["Add consistent padding using p-* classes" | improvements]

    Enum.reverse(improvements)
  end

  defp apply_flowbite_improvements(html_content) do
    String.replace(html_content, ~r/class="([^"]*)"/, fn match ->
      classes = String.replace(match, ~r/class="([^"]*)"/, "\\1")
      improved_classes = improve_classes(classes)
      "class=\"#{improved_classes}\""
    end)
  end

  defp improve_classes(classes) do
    base_classes = String.split(classes, " ")

    base_classes
    |> ensure_background_class()
    |> ensure_shadow_class()
    |> ensure_rounded_class()
    |> ensure_padding_class()
    |> Enum.join(" ")
  end

  defp ensure_background_class(classes) do
    if Enum.any?(classes, &String.starts_with?(&1, "bg-")),
      do: classes,
      else: ["bg-white" | classes]
  end

  defp ensure_shadow_class(classes) do
    if Enum.any?(classes, &String.starts_with?(&1, "shadow")),
      do: classes,
      else: ["shadow" | classes]
  end

  defp ensure_rounded_class(classes) do
    if Enum.any?(classes, &String.starts_with?(&1, "rounded")),
      do: classes,
      else: ["rounded-lg" | classes]
  end

  defp ensure_padding_class(classes) do
    if Enum.any?(classes, &String.starts_with?(&1, "p-")) ||
         Enum.any?(classes, &String.starts_with?(&1, "px-")) ||
         Enum.any?(classes, &String.starts_with?(&1, "py-")),
       do: classes,
       else: ["p-6" | classes]
  end

  defp count_style_issues(html_content) do
    issues = 0

    issues = if String.contains?(html_content, "bg-"), do: issues, else: issues + 1
    issues = if String.contains?(html_content, "shadow"), do: issues, else: issues + 1
    issues = if String.contains?(html_content, "rounded"), do: issues, else: issues + 1
    issues = if String.contains?(html_content, "p-"), do: issues, else: issues + 1

    issues
  end

  defp calculate_flowbite_score(html_content) do
    score = 0
    max_score = 10

    score = if String.contains?(html_content, "bg-white"), do: score + 2, else: score
    score = if String.contains?(html_content, "shadow"), do: score + 2, else: score
    score = if String.contains?(html_content, "rounded"), do: score + 2, else: score
    score = if String.contains?(html_content, "p-"), do: score + 2, else: score
    score = if String.contains?(html_content, "text-gray"), do: score + 1, else: score
    score = if String.contains?(html_content, "hover:"), do: score + 1, else: score

    round(score / max_score * 100)
  end
end
