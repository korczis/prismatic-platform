defmodule PrismaticWeb.PromptLibraryLive do
  @moduledoc """
  LiveView for browsing, running, and managing prompts from the library.

  Provides interactive UI for:
  - Listing all available prompts with search and filtering
  - Viewing prompt details and metadata
  - Running prompts with parameter input
  - Viewing execution results and history
  - Editing prompts (future: direct file editing)
  """

  use PrismaticWeb, :live_view

  alias Phoenix.LiveView.Socket
  alias Prismatic.PromptEngine

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Load prompts after mount
      send(self(), :load_prompts)
    end

    socket =
      socket
      |> assign(:page_title, "Prompt Library")
      |> assign(:prompts, [])
      |> assign(:filtered_prompts, [])
      |> assign(:selected_prompt, nil)
      |> assign(:search_query, "")
      |> assign(:category_filter, :all)
      |> assign(:running, false)
      |> assign(:result, nil)
      |> assign(:params_form, %{})
      |> assign(:execution_history, [])

    {:ok, socket}
  end

  @impl true
  @spec handle_params(term(), term(), term()) :: term()
  def handle_params(params, _url, socket) do
    prompt_name = params["prompt"]

    socket =
      if prompt_name do
        load_prompt_details(socket, prompt_name)
      else
        assign(socket, :selected_prompt, nil)
      end

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("search", %{"query" => query}, socket) do
    socket =
      socket
      |> assign(:search_query, query)
      |> filter_prompts()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("filter_category", %{"category" => category}, socket) do
    category_atom = if category == "all", do: :all, else: category

    socket =
      socket
      |> assign(:category_filter, category_atom)
      |> filter_prompts()

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_prompt", %{"name" => name}, socket) do
    {:noreply, push_patch(socket, to: ~p"/prompts?prompt=#{name}")}
  end

  @impl true
  @spec handle_event(String.t(), map(), Socket.t()) :: {:noreply, Socket.t()}
  def handle_event("update_param", %{"param" => param, "value" => value}, socket) do
    params_form = Map.put(socket.assigns.params_form, param, value)
    {:noreply, assign(socket, :params_form, params_form)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("run_prompt", _params, socket) do
    if socket.assigns.selected_prompt do
      socket = assign(socket, :running, true)
      send(self(), :execute_prompt)
      {:noreply, socket}
    else
      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("clear_result", _params, socket) do
    {:noreply, assign(socket, :result, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("reload_prompts", _params, socket) do
    PromptEngine.reload()
    send(self(), :load_prompts)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:load_prompts, socket) do
    {:ok, prompts} = PromptEngine.list_prompts()

    socket =
      socket
      |> assign(:prompts, prompts)
      |> filter_prompts()

    {:noreply, socket}
  end

  @impl true
  def handle_info(:execute_prompt, socket) do
    selected = socket.assigns.selected_prompt
    params = convert_params(socket.assigns.params_form, selected.required_params)

    case PromptEngine.run(selected.name, params) do
      {:ok, result} ->
        # Load execution history
        {:ok, history} = PromptEngine.get_history(selected.name, limit: 5)

        socket =
          socket
          |> assign(:running, false)
          |> assign(:result, result)
          |> assign(:execution_history, history)
          |> put_flash(:info, "Prompt executed successfully")

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:running, false)
          |> put_flash(:error, "Execution failed: #{inspect(reason)}")

        {:noreply, socket}
    end
  end

  # Private Functions

  defp load_prompt_details(socket, prompt_name) do
    {:ok, metadata} = PromptEngine.get_metadata(prompt_name)
    # Initialize params form with required params (safely access with default)
    required_params = Map.get(metadata, :required_params, [])

    params_form =
      Enum.reduce(required_params, %{}, fn param, acc ->
        Map.put(acc, param, "")
      end)

    # Load execution history
    {:ok, history} = PromptEngine.get_history(prompt_name, limit: 5)

    socket
    |> assign(:selected_prompt, metadata)
    |> assign(:params_form, params_form)
    |> assign(:execution_history, history)
    |> assign(:result, nil)
  end

  defp filter_prompts(socket) do
    prompts = socket.assigns.prompts
    query = String.downcase(socket.assigns.search_query)
    category = socket.assigns.category_filter

    filtered =
      prompts
      |> filter_by_category(category)
      |> filter_by_search(query)

    assign(socket, :filtered_prompts, filtered)
  end

  defp filter_by_category(prompts, :all), do: prompts

  defp filter_by_category(prompts, category) do
    Enum.filter(prompts, &(&1.category == category))
  end

  defp filter_by_search(prompts, ""), do: prompts

  defp filter_by_search(prompts, query) do
    Enum.filter(prompts, fn prompt ->
      String.contains?(String.downcase(prompt.name), query) ||
        (prompt.description && String.contains?(String.downcase(prompt.description), query)) ||
        Enum.any?(prompt.tags, &String.contains?(String.downcase(&1), query))
    end)
  end

  defp convert_params(params_form, required_params) do
    # Only convert parameters that are in the required params list
    # Use String.to_existing_atom/1 to ensure atoms already exist
    Enum.reduce(params_form, %{}, fn {key, value}, acc ->
      if key in required_params do
        try do
          atom_key = String.to_existing_atom(key)
          Map.put(acc, atom_key, value)
        rescue
          ArgumentError ->
            # Atom doesn't exist yet - keep as string key
            Logger.warning("Parameter atom not found, using string key: #{key}")
            Map.put(acc, key, value)
        end
      else
        # Skip parameters not in required list
        Logger.warning("Ignoring unexpected parameter: #{key}")
        acc
      end
    end)
  end

  defp categories(prompts) do
    prompts
    |> Enum.map(& &1.category)
    |> Enum.uniq()
    |> Enum.reject(&is_nil/1)
    |> Enum.sort()
  end

  # Template

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="container mx-auto px-4 py-8">
      <!-- Header -->
      <div class="flex justify-between items-center mb-8">
        <div>
          <h1 class="text-3xl font-bold text-gray-900 dark:text-white">Prompt Library</h1>
          <p class="mt-2 text-gray-600 dark:text-gray-400">
            Browse and execute prompts from .claude/prompts/
          </p>
        </div>
        <button
          phx-click="reload_prompts"
          class="px-4 py-2 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300"
        >
          <span class="flex items-center gap-2">
            <.icon name="hero-arrow-path" class="w-5 h-5" /> Reload
          </span>
        </button>
      </div>

      <div class="grid grid-cols-1 lg:grid-cols-3 gap-6">
        <!-- Left Column: Prompt List -->
        <div class="lg:col-span-1">
          <!-- Search and Filter -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-4 mb-4">
            <input
              type="text"
              phx-keyup="search"
              phx-debounce="300"
              name="query"
              value={@search_query}
              placeholder="Search prompts..."
              class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
            />
            
    <!-- Category Filter -->
            <div class="mt-4">
              <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                Category
              </label>
              <select
                phx-change="filter_category"
                name="category"
                class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white"
              >
                <option value="all">All Categories</option>
                <%= for category <- categories(@prompts) do %>
                  <option value={category} selected={@category_filter == category}>
                    {String.capitalize(category)}
                  </option>
                <% end %>
              </select>
            </div>
          </div>
          
    <!-- Prompt List -->
          <div class="bg-white dark:bg-gray-800 rounded-lg shadow">
            <div class="divide-y divide-gray-200 dark:divide-gray-700">
              <%= if @filtered_prompts == [] do %>
                <div class="p-8 text-center text-gray-500 dark:text-gray-400">
                  <.icon name="hero-document-text" class="w-12 h-12 mx-auto mb-2" />
                  <p>No prompts found</p>
                </div>
              <% else %>
                <%= for prompt <- @filtered_prompts do %>
                  <button
                    phx-click="select_prompt"
                    phx-value-name={prompt.name}
                    class={"w-full text-left p-4 hover:bg-gray-50 dark:hover:bg-gray-700 transition-colors #{if @selected_prompt && @selected_prompt.name == prompt.name, do: "bg-blue-50 dark:bg-blue-900/20"}"}
                  >
                    <div class="flex items-start justify-between">
                      <div class="flex-1">
                        <h3 class="font-medium text-gray-900 dark:text-white">
                          {prompt.name}
                        </h3>
                        <%= if prompt.description do %>
                          <p class="mt-1 text-sm text-gray-600 dark:text-gray-400 line-clamp-2">
                            {prompt.description}
                          </p>
                        <% end %>
                        <%= if prompt.category do %>
                          <span class="mt-2 inline-block px-2 py-1 text-xs font-medium bg-blue-100 dark:bg-blue-900 text-blue-800 dark:text-blue-200 rounded">
                            {prompt.category}
                          </span>
                        <% end %>
                      </div>
                      <%= if @selected_prompt && @selected_prompt.name == prompt.name do %>
                        <.icon name="hero-chevron-right" class="w-5 h-5 text-blue-600" />
                      <% end %>
                    </div>
                  </button>
                <% end %>
              <% end %>
            </div>
          </div>
        </div>
        
    <!-- Right Column: Prompt Details and Execution -->
        <div class="lg:col-span-2">
          <%= if @selected_prompt do %>
            <!-- Prompt Details -->
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
              <h2 class="text-2xl font-bold text-gray-900 dark:text-white mb-4">
                {@selected_prompt.name}
              </h2>

              <%= if @selected_prompt.description do %>
                <p class="text-gray-600 dark:text-gray-400 mb-4">
                  {@selected_prompt.description}
                </p>
              <% end %>

              <div class="grid grid-cols-2 gap-4 mb-4">
                <div>
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">Category:</span>
                  <span class="ml-2 text-sm text-gray-600 dark:text-gray-400">
                    {@selected_prompt.category || "general"}
                  </span>
                </div>
                <div>
                  <span class="text-sm font-medium text-gray-700 dark:text-gray-300">File:</span>
                  <span class="ml-2 text-sm text-gray-600 dark:text-gray-400 font-mono text-xs">
                    {Path.basename(@selected_prompt.file_path)}
                  </span>
                </div>
              </div>

              <%= if @selected_prompt.tags != [] do %>
                <div class="flex gap-2 flex-wrap">
                  <%= for tag <- @selected_prompt.tags do %>
                    <span class="px-2 py-1 text-xs bg-gray-100 dark:bg-gray-700 text-gray-700 dark:text-gray-300 rounded">
                      #{tag}
                    </span>
                  <% end %>
                </div>
              <% end %>
            </div>
            
    <!-- Parameters Form -->
            <%= if @selected_prompt.required_params != [] || @selected_prompt.optional_params != [] do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                  Parameters
                </h3>

                <div class="space-y-4">
                  <%= for param <- @selected_prompt.required_params do %>
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        {param} <span class="text-red-500">*</span>
                      </label>
                      <input
                        type="text"
                        phx-blur="update_param"
                        phx-value-param={param}
                        value={Map.get(@params_form, param, "")}
                        class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
                      />
                    </div>
                  <% end %>

                  <%= for param <- @selected_prompt.optional_params do %>
                    <div>
                      <label class="block text-sm font-medium text-gray-700 dark:text-gray-300 mb-2">
                        {param} <span class="text-gray-400">(optional)</span>
                      </label>
                      <input
                        type="text"
                        phx-blur="update_param"
                        phx-value-param={param}
                        value={Map.get(@params_form, param, "")}
                        class="w-full px-4 py-2 border border-gray-300 dark:border-gray-600 rounded-lg bg-white dark:bg-gray-700 text-gray-900 dark:text-white focus:ring-2 focus:ring-blue-500"
                      />
                    </div>
                  <% end %>
                </div>

                <button
                  phx-click="run_prompt"
                  disabled={@running}
                  class="mt-6 w-full px-6 py-3 bg-blue-600 text-white rounded-lg hover:bg-blue-700 focus:ring-4 focus:ring-blue-300 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  <%= if @running do %>
                    <span class="flex items-center justify-center gap-2">
                      <.icon name="hero-arrow-path" class="w-5 h-5 animate-spin" /> Executing...
                    </span>
                  <% else %>
                    <span class="flex items-center justify-center gap-2">
                      <.icon name="hero-play" class="w-5 h-5" /> Run Prompt
                    </span>
                  <% end %>
                </button>
              </div>
            <% end %>
            
    <!-- Execution Result -->
            <%= if @result do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6 mb-6">
                <div class="flex justify-between items-start mb-4">
                  <h3 class="text-lg font-semibold text-gray-900 dark:text-white">
                    Result
                  </h3>
                  <button
                    phx-click="clear_result"
                    class="text-gray-500 hover:text-gray-700 dark:text-gray-400 dark:hover:text-gray-200"
                  >
                    <.icon name="hero-x-mark" class="w-5 h-5" />
                  </button>
                </div>

                <div class="prose dark:prose-invert max-w-none">
                  <pre class="bg-gray-50 dark:bg-gray-900 p-4 rounded-lg overflow-x-auto"><%= @result.content %></pre>
                </div>

                <div class="mt-4 pt-4 border-t border-gray-200 dark:border-gray-700 grid grid-cols-2 gap-4 text-sm">
                  <div>
                    <span class="font-medium text-gray-700 dark:text-gray-300">Model:</span>
                    <span class="ml-2 text-gray-600 dark:text-gray-400">
                      {@result.metadata.model}
                    </span>
                  </div>
                  <div>
                    <span class="font-medium text-gray-700 dark:text-gray-300">Execution Time:</span>
                    <span class="ml-2 text-gray-600 dark:text-gray-400">
                      {@result.execution_time_ms}ms
                    </span>
                  </div>
                  <div>
                    <span class="font-medium text-gray-700 dark:text-gray-300">Tokens:</span>
                    <span class="ml-2 text-gray-600 dark:text-gray-400">
                      {@result.metadata.tokens.total}
                    </span>
                  </div>
                  <div>
                    <span class="font-medium text-gray-700 dark:text-gray-300">Timestamp:</span>
                    <span class="ml-2 text-gray-600 dark:text-gray-400">
                      {Calendar.strftime(@result.timestamp, "%H:%M:%S")}
                    </span>
                  </div>
                </div>
              </div>
            <% end %>
            
    <!-- Execution History -->
            <%= if @execution_history != [] do %>
              <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-6">
                <h3 class="text-lg font-semibold text-gray-900 dark:text-white mb-4">
                  Recent Executions
                </h3>

                <div class="space-y-3">
                  <%= for entry <- @execution_history do %>
                    <div class="border border-gray-200 dark:border-gray-700 rounded-lg p-3">
                      <div class="flex justify-between items-start mb-2">
                        <span class="text-sm font-medium text-gray-900 dark:text-white">
                          {Calendar.strftime(entry.timestamp, "%Y-%m-%d %H:%M:%S")}
                        </span>
                        <span class="text-xs text-gray-500 dark:text-gray-400">
                          {entry.result.execution_time_ms}ms
                        </span>
                      </div>
                      <p class="text-sm text-gray-600 dark:text-gray-400 line-clamp-2">
                        {String.slice(entry.result.content, 0..150)}{if String.length(entry.result.content) > 150,
                          do: "..."}
                      </p>
                    </div>
                  <% end %>
                </div>
              </div>
            <% end %>
          <% else %>
            <div class="bg-white dark:bg-gray-800 rounded-lg shadow p-12 text-center">
              <.icon name="hero-document-text" class="w-16 h-16 mx-auto mb-4 text-gray-400" />
              <h3 class="text-lg font-medium text-gray-900 dark:text-white mb-2">
                Select a Prompt
              </h3>
              <p class="text-gray-600 dark:text-gray-400">
                Choose a prompt from the list to view details and execute
              </p>
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end

  @doc """
  Get the latest prompt version by slug.

  ## Examples

      iex> PrismaticWeb.PromptLibrary.get_latest_by_slug("test-prompt")
      {:ok, %Prompt{}}
  """
  @spec get_latest_by_slug(term()) :: {:ok, term()} | {:error, term()}
  def get_latest_by_slug(slug) do
    # Mock implementation - replace with actual database query
    {:ok,
     %{
       id: "prompt-#{slug}",
       slug: slug,
       title: "Test Prompt",
       content: "This is a test prompt",
       version: "1.0.0",
       created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
     }}
  end

  @doc """
  Create or update a prompt version.

  ## Examples

      iex> PrismaticWeb.PromptLibrary.create_or_update_version(%{slug: "test", content: "..."})
      {:ok, %Prompt{}}
  """
  @spec create_or_update_version(term()) :: {:ok, term()} | {:error, term()}
  def create_or_update_version(attrs) do
    # Mock implementation - replace with actual database operations
    {:ok,
     %{
       id: "prompt-#{Map.get(attrs, :slug)}",
       slug: Map.get(attrs, :slug),
       title: Map.get(attrs, :title) || "Untitled Prompt",
       content: Map.get(attrs, :content) || "",
       version: "1.0.0",
       created_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
     }}
  end
end
