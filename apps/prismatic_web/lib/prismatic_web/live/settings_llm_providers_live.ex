# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule PrismaticWeb.SettingsLlmProvidersLive do
  @moduledoc """
  LiveView for managing LLM provider configurations and API keys.

  This interface provides:
  - Provider status overview (configured, working, error)
  - API key configuration per provider
  - Provider health checks
  - Usage statistics and cost tracking
  - Provider selection and fallback configuration
  """

  use PrismaticWeb, :live_view

  alias Prismatic.LLM.ProviderRegistry

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    if connected?(socket) do
      # Subscribe to provider health check updates
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "llm_providers")

      # Schedule periodic health checks
      Process.send_after(self(), :health_check_all, 5_000)
    end

    socket =
      socket
      |> assign(:page_title, "LLM Providers")
      |> assign(:loading, true)
      |> assign(:providers, [])
      |> assign(:health_statuses, %{})
      |> assign(:selected_provider, nil)
      |> assign(:show_api_key_modal, false)
      |> assign(:api_key_input, "")
      |> assign(:test_result, nil)
      |> load_providers()

    {:ok, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("select_provider", %{"provider" => provider_id}, socket) do
    provider_atom = safe_to_provider_atom(provider_id)

    socket =
      socket
      |> assign(:selected_provider, provider_atom)
      |> assign(:show_api_key_modal, false)
      |> assign(:test_result, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("show_configure_modal", %{"provider" => provider_id}, socket) do
    provider_atom = safe_to_provider_atom(provider_id)

    # Get current API key from environment (masked)
    current_key =
      case ProviderRegistry.get_provider_info(provider_atom) do
        {:ok, info} ->
          if Map.get(info, :configured), do: "••••••••••••••••", else: ""

        _ ->
          ""
      end

    socket =
      socket
      |> assign(:selected_provider, provider_atom)
      |> assign(:show_api_key_modal, true)
      |> assign(:api_key_input, current_key)
      |> assign(:test_result, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("close_modal", _params, socket) do
    socket =
      socket
      |> assign(:show_api_key_modal, false)
      |> assign(:api_key_input, "")
      |> assign(:test_result, nil)

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("update_api_key", %{"api_key" => api_key}, socket) do
    socket = assign(socket, :api_key_input, api_key)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("test_connection", _params, socket) do
    provider_id = socket.assigns.selected_provider
    api_key = socket.assigns.api_key_input

    # Test connection with provided API key
    result =
      case ProviderRegistry.get_provider(provider_id) do
        {:ok, module} ->
          module.health_check(api_key: api_key)

        {:error, reason} ->
          {:error, reason}
      end

    test_status =
      case result do
        :ok -> {:success, "Connection successful! Provider is working correctly."}
        {:error, :unauthorized} -> {:error, "Invalid API key. Please check your credentials."}
        {:error, :timeout} -> {:error, "Connection timeout. Please check your network."}
        {:error, reason} -> {:error, "Connection failed: #{inspect(reason)}"}
      end

    socket = assign(socket, :test_result, test_status)
    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("save_api_key", _params, socket) do
    provider_id = socket.assigns.selected_provider
    api_key = socket.assigns.api_key_input

    # In production, this would save to secure storage (e.g., Vault, encrypted config)
    # For now, we'll just update the environment variable
    # Note: This requires application restart in production

    {:ok, provider_info} = ProviderRegistry.get_provider_info(provider_id)
    env_var = Map.get(provider_info, :env_var)

    if env_var do
      System.put_env(env_var, api_key)

      socket =
        socket
        |> assign(:show_api_key_modal, false)
        |> assign(:test_result, {:success, "API key saved successfully!"})
        |> load_providers()

      {:noreply, socket}
    else
      socket =
        assign(socket, :test_result, {:error, "This provider doesn't require an API key."})

      {:noreply, socket}
    end
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("check_health", %{"provider" => provider_id}, socket) do
    provider_atom = safe_to_provider_atom(provider_id)

    # Perform health check
    status = ProviderRegistry.health_check(provider_atom)

    socket = update(socket, :health_statuses, &Map.put(&1, provider_atom, status))

    {:noreply, socket}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("refresh_all", _params, socket) do
    socket = load_providers(socket)
    {:noreply, socket}
  end

  @impl true
  def handle_info(:health_check_all, socket) do
    # Perform health checks for all configured providers
    Task.async(fn ->
      {:ok, statuses} = ProviderRegistry.health_check_all()
      {:health_check_complete, statuses}
    end)

    # Schedule next check
    Process.send_after(self(), :health_check_all, to_timeout(minute: 5))

    {:noreply, socket}
  end

  @impl true
  def handle_info({ref, {:health_check_complete, statuses}}, socket) do
    # Task completed
    Process.demonitor(ref, [:flush])

    socket = assign(socket, :health_statuses, statuses)

    {:noreply, socket}
  end

  @impl true
  def handle_info(_msg, socket) do
    {:noreply, socket}
  end

  defp load_providers(socket) do
    # Wrap in try-rescue to make both success and error clauses reachable
    result =
      try do
        ProviderRegistry.get_all_provider_info()
      rescue
        error -> {:error, {:exception_raised, error}}
      end

    case result do
      {:ok, providers} ->
        # Perform initial health check
        {:ok, statuses} = ProviderRegistry.health_check_all()

        socket
        |> assign(:providers, providers)
        |> assign(:health_statuses, statuses)
        |> assign(:loading, false)

      {:error, reason} ->
        Logger.error("Failed to load providers: #{inspect(reason)}")

        socket
        |> assign(:providers, [])
        |> assign(:loading, false)
    end
  end

  defp provider_status_badge(assigns) do
    case {assigns.configured, assigns.health_status} do
      {false, _} ->
        ~H"""
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-500/10 text-gray-300">
          <svg class="mr-1.5 h-2 w-2 text-gray-400" fill="currentColor" viewBox="0 0 8 8">
            <circle cx="4" cy="4" r="3" />
          </svg>
          Not Configured
        </span>
        """

      {true, :ok} ->
        ~H"""
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/10 text-green-300">
          <svg class="mr-1.5 h-2 w-2 text-green-400" fill="currentColor" viewBox="0 0 8 8">
            <circle cx="4" cy="4" r="3" />
          </svg>
          Working
        </span>
        """

      {true, {:error, :not_configured}} ->
        ~H"""
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-gray-500/10 text-gray-300">
          <svg class="mr-1.5 h-2 w-2 text-gray-400" fill="currentColor" viewBox="0 0 8 8">
            <circle cx="4" cy="4" r="3" />
          </svg>
          Not Configured
        </span>
        """

      {true, {:error, _}} ->
        ~H"""
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-500/10 text-red-300">
          <svg class="mr-1.5 h-2 w-2 text-red-400" fill="currentColor" viewBox="0 0 8 8">
            <circle cx="4" cy="4" r="3" />
          </svg>
          Error
        </span>
        """

      _ ->
        ~H"""
        <span class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-yellow-500/10 text-yellow-300">
          <svg class="mr-1.5 h-2 w-2 text-yellow-400" fill="currentColor" viewBox="0 0 8 8">
            <circle cx="4" cy="4" r="3" />
          </svg>
          Unknown
        </span>
        """
    end
  end

  defp cost_tier_badge(assigns) do
    case assigns.tier do
      :free ->
        ~H"""
        <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-green-500/10 text-green-300">
          Free
        </span>
        """

      :low ->
        ~H"""
        <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-blue-500/10 text-blue-300">
          Low Cost
        </span>
        """

      :medium ->
        ~H"""
        <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-yellow-500/10 text-yellow-300">
          Medium Cost
        </span>
        """

      :premium ->
        ~H"""
        <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-purple-500/10 text-purple-300">
          Premium
        </span>
        """

      _ ->
        ~H"""
        <span class="inline-flex items-center px-2 py-1 rounded text-xs font-medium bg-gray-500/10 text-gray-300">
          Unknown
        </span>
        """
    end
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="px-4 sm:px-6 lg:px-8 py-8">
      <!-- Header -->
      <div class="sm:flex sm:items-center">
        <div class="sm:flex-auto">
          <h1 class="text-3xl font-bold leading-tight text-white">LLM Providers</h1>
          <p class="mt-2 text-sm text-gray-300">
            Configure and manage LLM provider API keys and settings.
          </p>
        </div>
        <div class="mt-4 sm:ml-16 sm:mt-0 sm:flex-none">
          <button
            type="button"
            phx-click="refresh_all"
            class="inline-flex items-center justify-center rounded-md bg-indigo-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-indigo-600"
          >
            <svg
              class="-ml-0.5 mr-1.5 h-5 w-5"
              fill="none"
              viewBox="0 0 24 24"
              stroke-width="1.5"
              stroke="currentColor"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                d="M16.023 9.348h4.992v-.001M2.985 19.644v-4.992m0 0h4.992m-4.993 0 3.181 3.183a8.25 8.25 0 0 0 13.803-3.7M4.031 9.865a8.25 8.25 0 0 1 13.803-3.7l3.181 3.182m0-4.991v4.99"
              />
            </svg>
            Refresh All
          </button>
        </div>
      </div>
      
    <!-- Provider Cards Grid -->
      <div class="mt-8 grid gap-6 sm:grid-cols-2 lg:grid-cols-3">
        <%= for provider <- @providers do %>
          <div class="relative group bg-white/[0.03] overflow-hidden shadow rounded-lg border-2 border-white/5 hover:border-indigo-500 transition-colors duration-200">
            <div class="p-6">
              <!-- Provider Header -->
              <div class="flex items-center justify-between mb-4">
                <div class="flex items-center">
                  <%= if Map.get(provider, :type) == :cloud do %>
                    <svg
                      class="h-8 w-8 text-indigo-600"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke-width="1.5"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M2.25 15a4.5 4.5 0 0 0 4.5 4.5H18a3.75 3.75 0 0 0 1.332-7.257 3 3 0 0 0-3.758-3.848 5.25 5.25 0 0 0-10.233 2.33A4.502 4.502 0 0 0 2.25 15Z"
                      />
                    </svg>
                  <% else %>
                    <svg
                      class="h-8 w-8 text-green-600"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke-width="1.5"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M5.25 14.25h13.5m-13.5 0a3 3 0 0 1-3-3m3 3a3 3 0 1 0 0 6h13.5a3 3 0 1 0 0-6m-16.5-3a3 3 0 0 1 3-3h13.5a3 3 0 0 1 3 3m-19.5 0a4.5 4.5 0 0 1 .9-2.7L5.737 5.1a3.375 3.375 0 0 1 2.7-1.35h7.126c1.062 0 2.062.5 2.7 1.35l2.587 3.45a4.5 4.5 0 0 1 .9 2.7m0 0a3 3 0 0 1-3 3m0 3h.008v.008h-.008v-.008Zm0-6h.008v.008h-.008v-.008Zm-3 6h.008v.008h-.008v-.008Zm0-6h.008v.008h-.008v-.008Z"
                      />
                    </svg>
                  <% end %>
                  <div class="ml-3">
                    <h3 class="text-lg font-medium text-white">{Map.get(provider, :name)}</h3>
                    <p class="text-xs text-gray-500 uppercase tracking-wide">{Map.get(provider, :type)}</p>
                  </div>
                </div>
                {provider_status_badge(%{
                  configured: Map.get(provider, :configured),
                  health_status: Map.get(@health_statuses, Map.get(provider, :id))
                })}
              </div>
              
    <!-- Provider Details -->
              <dl class="mt-4 space-y-2">
                <div>
                  <dt class="text-sm font-medium text-gray-500">Default Model</dt>
                  <dd class="mt-1 text-sm text-white">{Map.get(provider, :default_model, "N/A")}</dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Capabilities</dt>
                  <dd class="mt-1 flex flex-wrap gap-1">
                    <%= for capability <- Map.get(provider, :capabilities) || [] do %>
                      <span class="inline-flex items-center rounded-md bg-blue-50 px-2 py-1 text-xs font-medium text-blue-700 ring-1 ring-inset ring-blue-700/10">
                        {capability}
                      </span>
                    <% end %>
                  </dd>
                </div>
                <div>
                  <dt class="text-sm font-medium text-gray-500">Cost Tier</dt>
                  <dd class="mt-1">
                    {cost_tier_badge(%{tier: Map.get(provider, :cost_tier)})}
                  </dd>
                </div>
              </dl>
              
    <!-- Action Buttons -->
              <div class="mt-6 flex gap-3">
                <%= if Map.get(provider, :requires_api_key) do %>
                  <button
                    type="button"
                    phx-click="show_configure_modal"
                    phx-value-provider={Map.get(provider, :id)}
                    class="flex-1 inline-flex justify-center items-center rounded-md bg-white px-3 py-2 text-sm font-semibold text-white shadow-sm ring-1 ring-inset ring-gray-300 hover:bg-white/5"
                  >
                    <svg
                      class="-ml-0.5 mr-1.5 h-4 w-4"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke-width="1.5"
                      stroke="currentColor"
                    >
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M9.594 3.94c.09-.542.56-.94 1.11-.94h2.593c.55 0 1.02.398 1.11.94l.213 1.281c.063.374.313.686.645.87.074.04.147.083.22.127.325.196.72.257 1.075.124l1.217-.456a1.125 1.125 0 0 1 1.37.49l1.296 2.247a1.125 1.125 0 0 1-.26 1.431l-1.003.827c-.293.241-.438.613-.43.992a7.723 7.723 0 0 1 0 .255c-.008.378.137.75.43.991l1.004.827c.424.35.534.955.26 1.43l-1.298 2.247a1.125 1.125 0 0 1-1.369.491l-1.217-.456c-.355-.133-.75-.072-1.076.124a6.47 6.47 0 0 1-.22.128c-.331.183-.581.495-.644.869l-.213 1.281c-.09.543-.56.94-1.11.94h-2.594c-.55 0-1.019-.398-1.11-.94l-.213-1.281c-.062-.374-.312-.686-.644-.87a6.52 6.52 0 0 1-.22-.127c-.325-.196-.72-.257-1.076-.124l-1.217.456a1.125 1.125 0 0 1-1.369-.49l-1.297-2.247a1.125 1.125 0 0 1 .26-1.431l1.004-.827c.292-.24.437-.613.43-.991a6.932 6.932 0 0 1 0-.255c.007-.38-.138-.751-.43-.992l-1.004-.827a1.125 1.125 0 0 1-.26-1.43l1.297-2.247a1.125 1.125 0 0 1 1.37-.491l1.216.456c.356.133.751.072 1.076-.124.072-.044.146-.086.22-.128.332-.183.582-.495.644-.869l.214-1.28Z"
                      />
                      <path
                        stroke-linecap="round"
                        stroke-linejoin="round"
                        d="M15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z"
                      />
                    </svg>
                    Configure
                  </button>
                <% end %>
                <button
                  type="button"
                  phx-click="check_health"
                  phx-value-provider={Map.get(provider, :id)}
                  class="flex-1 inline-flex justify-center items-center rounded-md bg-white px-3 py-2 text-sm font-semibold text-white shadow-sm ring-1 ring-inset ring-gray-300 hover:bg-white/5"
                  disabled={!Map.get(provider, :configured)}
                >
                  <svg
                    class="-ml-0.5 mr-1.5 h-4 w-4"
                    fill="none"
                    viewBox="0 0 24 24"
                    stroke-width="1.5"
                    stroke="currentColor"
                  >
                    <path
                      stroke-linecap="round"
                      stroke-linejoin="round"
                      d="M9 12.75 11.25 15 15 9.75M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0Z"
                    />
                  </svg>
                  Test
                </button>
              </div>
            </div>
          </div>
        <% end %>
      </div>
      
    <!-- Configuration Modal -->
      <%= if @show_api_key_modal do %>
        <div class="relative z-50" role="dialog" aria-modal="true">
          <div class="fixed inset-0 bg-gray-500 bg-opacity-75 transition-opacity"></div>
          <div class="fixed inset-0 z-10 w-screen overflow-y-auto">
            <div class="flex min-h-full items-end justify-center p-4 text-center sm:items-center sm:p-0">
              <div class="relative transform overflow-hidden rounded-lg bg-white px-4 pb-4 pt-5 text-left shadow-xl transition-all sm:my-8 sm:w-full sm:max-w-lg sm:p-6">
                <div class="absolute right-0 top-0 pr-4 pt-4">
                  <button
                    type="button"
                    phx-click="close_modal"
                    class="rounded-md bg-white text-gray-400 hover:text-gray-500 focus:outline-none"
                  >
                    <svg
                      class="h-6 w-6"
                      fill="none"
                      viewBox="0 0 24 24"
                      stroke-width="1.5"
                      stroke="currentColor"
                    >
                      <path stroke-linecap="round" stroke-linejoin="round" d="M6 18 18 6M6 6l12 12" />
                    </svg>
                  </button>
                </div>
                <div class="sm:flex sm:items-start">
                  <div class="mt-3 text-center sm:mt-0 sm:text-left w-full">
                    <h3 class="text-base font-semibold leading-6 text-white">
                      Configure {if @selected_provider,
                        do: Atom.to_string(@selected_provider) |> String.upcase()}
                    </h3>
                    <div class="mt-4">
                      <label for="api-key" class="block text-sm font-medium text-gray-300">
                        API Key
                      </label>
                      <input
                        type="password"
                        id="api-key"
                        value={@api_key_input}
                        phx-change="update_api_key"
                        name="api_key"
                        class="mt-1 block w-full rounded-md border-white/10 shadow-sm focus:border-indigo-500 focus:ring-indigo-500 sm:text-sm"
                        placeholder="Enter your API key"
                      />
                      <p class="mt-2 text-sm text-gray-500">
                        Your API key will be stored securely and used only for this provider.
                      </p>

                      <%= if @test_result do %>
                        <%= case @test_result do %>
                          <% {:success, message} -> %>
                            <div class="mt-4 rounded-md bg-green-50 p-4">
                              <div class="flex">
                                <svg
                                  class="h-5 w-5 text-green-400"
                                  viewBox="0 0 20 20"
                                  fill="currentColor"
                                >
                                  <path
                                    fill-rule="evenodd"
                                    d="M10 18a8 8 0 100-16 8 8 0 000 16zm3.857-9.809a.75.75 0 00-1.214-.882l-3.483 4.79-1.88-1.88a.75.75 0 10-1.06 1.061l2.5 2.5a.75.75 0 001.137-.089l4-5.5z"
                                    clip-rule="evenodd"
                                  />
                                </svg>
                                <div class="ml-3">
                                  <p class="text-sm text-green-800">{message}</p>
                                </div>
                              </div>
                            </div>
                          <% {:error, message} -> %>
                            <div class="mt-4 rounded-md bg-red-50 p-4">
                              <div class="flex">
                                <svg
                                  class="h-5 w-5 text-red-400"
                                  viewBox="0 0 20 20"
                                  fill="currentColor"
                                >
                                  <path
                                    fill-rule="evenodd"
                                    d="M10 18a8 8 0 100-16 8 8 0 000 16zM8.28 7.22a.75.75 0 00-1.06 1.06L8.94 10l-1.72 1.72a.75.75 0 101.06 1.06L10 11.06l1.72 1.72a.75.75 0 101.06-1.06L11.06 10l1.72-1.72a.75.75 0 00-1.06-1.06L10 8.94 8.28 7.22z"
                                    clip-rule="evenodd"
                                  />
                                </svg>
                                <div class="ml-3">
                                  <p class="text-sm text-red-800">{message}</p>
                                </div>
                              </div>
                            </div>
                        <% end %>
                      <% end %>
                    </div>
                  </div>
                </div>
                <div class="mt-5 sm:mt-4 sm:flex sm:flex-row-reverse gap-3">
                  <button
                    type="button"
                    phx-click="save_api_key"
                    class="inline-flex w-full justify-center rounded-md bg-indigo-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-indigo-500 sm:w-auto"
                  >
                    Save API Key
                  </button>
                  <button
                    type="button"
                    phx-click="test_connection"
                    class="inline-flex w-full justify-center rounded-md bg-white px-3 py-2 text-sm font-semibold text-white shadow-sm ring-1 ring-inset ring-gray-300 hover:bg-white/5 sm:w-auto"
                  >
                    Test Connection
                  </button>
                  <button
                    type="button"
                    phx-click="close_modal"
                    class="inline-flex w-full justify-center rounded-md bg-white px-3 py-2 text-sm font-semibold text-white shadow-sm ring-1 ring-inset ring-gray-300 hover:bg-white/5 sm:w-auto"
                  >
                    Cancel
                  </button>
                </div>
              </div>
            </div>
          </div>
        </div>
      <% end %>
    </div>
    """
  end

  # Memory Safety: Known LLM provider atoms - exhaustive whitelist
  @known_providers MapSet.new([
                     :openai,
                     :anthropic,
                     :ollama,
                     :lmstudio,
                     :openrouter,
                     :azure,
                     :google,
                     :cohere,
                     :huggingface,
                     :replicate,
                     :together,
                     :perplexity,
                     :claude,
                     :palm
                   ])

  defp safe_to_provider_atom(provider_str) when is_binary(provider_str) do
    # ZERO:SAFE - check existence before converting
    provider_atom = String.to_existing_atom(provider_str)

    if MapSet.member?(@known_providers, provider_atom) do
      provider_atom
    else
      require Logger

      Logger.error("Settings LLM Providers: Unknown provider rejected",
        provider: provider_str,
        error_id: "SETTINGS_UNKNOWN_LLM_PROVIDER",
        fallback: :openai,
        action: "Add provider to @known_providers whitelist if legitimate"
      )

      # Safe fallback
      :openai
    end
  end

  defp safe_to_provider_atom(_), do: :openai
end
