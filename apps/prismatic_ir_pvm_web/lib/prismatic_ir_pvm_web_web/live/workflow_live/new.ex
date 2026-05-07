defmodule PrismaticIrPvmWebWeb.WorkflowLive.New do
  @moduledoc """
  LiveView for creating new workflows using LLM-powered IR generation.

  Features:
  - Natural language workflow descriptions
  - Multiple LLM client support (Claude, GPT-4, Ollama, LM Studio)
  - Real-time generation progress
  - Automatic validation and error handling
  """

  use PrismaticIrPvmWebWeb, :live_view

  alias LLM.IRGenerator
  alias PrismaticIrPvm.Stores.CaseStore

  require Logger

  @impl true
  @spec mount(term(), term(), term()) :: term()
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(:page_title, "New Workflow")
     |> assign(:generating, false)
     |> assign(:llm_client, "claude")
     |> assign(:description, "")
     |> assign(:error, nil)
     |> assign(:generation_task, nil)}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("validate", %{"workflow" => params}, socket) do
    {:noreply, assign(socket, :description, Map.get(params, "description", ""))}
  end

  @impl true
  @spec handle_event(term(), term(), term()) :: term()
  def handle_event("generate", %{"workflow" => params}, socket) do
    description = Map.get(params, "description", "")
    llm_client = Map.get(params, "llm_client", "claude")

    # Start generation
    socket = assign(socket, :generating, true)

    # Spawn async task for LLM generation
    task =
      Task.async(fn ->
        client_module = get_llm_client_module(llm_client)

        case IRGenerator.generate(description, llm_client: client_module) do
          {:ok, ir_case, metrics} -> {:ok, ir_case, metrics}
          {:error, reason, metrics} -> {:error, reason, metrics}
        end
      end)

    {:noreply, assign(socket, :generation_task, task)}
  end

  @impl true
  def handle_info({ref, result}, socket) when socket.assigns.generation_task.ref == ref do
    # Task completed
    Process.demonitor(ref, [:flush])

    case result do
      {:ok, ir_case, _metrics} ->
        # Convert IR case to database format
        tenant_id = get_tenant_id(socket)
        user_id = get_user_id(socket)

        case CaseStore.create_case(%{
               tenant_id: tenant_id,
               created_by: user_id,
               case_id: ir_case.case_id,
               description: socket.assigns.description,
               nodes: convert_nodes_to_maps(ir_case.nodes),
               edges: convert_edges_to_maps(ir_case.edges),
               outputs: ir_case.outputs,
               constraints: %{},
               metadata: %{
                 llm_client: socket.assigns.llm_client,
                 pilot_scenario: ir_case.pilot_scenario
               },
               status: "active",
               version: 1
             }) do
          {:ok, workflow} ->
            {:noreply,
             socket
             |> put_flash(:info, "Workflow created successfully!")
             |> push_navigate(to: ~p"/workflows/#{workflow.id}")}

          {:error, changeset} ->
            Logger.error("Failed to save workflow: #{inspect(changeset)}")

            {:noreply,
             socket
             |> assign(:generating, false)
             |> assign(:error, "Failed to save workflow")
             |> put_flash(:error, "Failed to save workflow")}
        end

      {:error, reason, _metrics} ->
        Logger.error("Workflow generation failed: #{reason}")

        {:noreply,
         socket
         |> assign(:generating, false)
         |> assign(:error, reason)
         |> put_flash(:error, "Generation failed: #{reason}")}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, _pid, _reason}, socket) do
    # Task crashed or terminated
    {:noreply,
     socket
     |> assign(:generating, false)
     |> assign(:error, "Generation task failed unexpectedly")
     |> put_flash(:error, "Generation failed unexpectedly")}
  end

  @impl true
  @spec render(term()) :: term()
  def render(assigns) do
    ~H"""
    <div class="mx-auto max-w-4xl">
      <div class="mb-4">
        <.link
          navigate={~p"/workflows"}
          class="text-sm font-medium text-blue-600 hover:text-blue-500 dark:text-blue-400"
        >
          ← Back to Workflows
        </.link>
      </div>

      <h1 class="mb-8 text-2xl font-semibold leading-6 text-gray-900 dark:text-white">
        Create New Workflow
      </h1>

      <form phx-change="validate" phx-submit="generate" class="space-y-6">
        <div>
          <label
            for="description"
            class="block text-sm font-medium leading-6 text-gray-900 dark:text-white"
          >
            Workflow Description
          </label>
          <div class="mt-2">
            <textarea
              id="description"
              name="workflow[description]"
              rows="6"
              placeholder="Describe what you want the workflow to do..."
              disabled={@generating}
              class="block w-full rounded-md border-0 py-1.5 text-gray-900 shadow-sm ring-1 ring-inset ring-gray-300 placeholder:text-gray-400 focus:ring-2 focus:ring-inset focus:ring-blue-600 disabled:opacity-50 dark:bg-gray-700 dark:text-white dark:ring-gray-600 sm:text-sm sm:leading-6"
            ><%= @description %></textarea>
          </div>
        </div>

        <div>
          <label
            for="llm_client"
            class="block text-sm font-medium leading-6 text-gray-900 dark:text-white"
          >
            LLM Client
          </label>
          <div class="mt-2">
            <select
              id="llm_client"
              name="workflow[llm_client]"
              disabled={@generating}
              class="block w-full rounded-md border-0 py-1.5 text-gray-900 shadow-sm ring-1 ring-inset ring-gray-300 focus:ring-2 focus:ring-inset focus:ring-blue-600 disabled:opacity-50 dark:bg-gray-700 dark:text-white dark:ring-gray-600 sm:text-sm sm:leading-6"
            >
              <option value="claude" selected={@llm_client == "claude"}>Claude (Anthropic)</option>
              <option value="gpt4" selected={@llm_client == "gpt4"}>GPT-4 (OpenAI)</option>
              <option value="ollama" selected={@llm_client == "ollama"}>Ollama (Local)</option>
              <option value="lm_studio" selected={@llm_client == "lm_studio"}>
                LM Studio (Local)
              </option>
            </select>
          </div>
        </div>

        <%= if @generating do %>
          <div class="rounded-md bg-blue-50 p-4 dark:bg-blue-900/20">
            <div class="flex">
              <div class="flex-shrink-0">
                <svg
                  class="h-5 w-5 animate-spin text-blue-600"
                  xmlns="http://www.w3.org/2000/svg"
                  fill="none"
                  viewBox="0 0 24 24"
                >
                  <circle
                    class="opacity-25"
                    cx="12"
                    cy="12"
                    r="10"
                    stroke="currentColor"
                    stroke-width="4"
                  >
                  </circle>
                  <path
                    class="opacity-75"
                    fill="currentColor"
                    d="M4 12a8 8 0 018-8V0C5.373 0 0 5.373 0 12h4zm2 5.291A7.962 7.962 0 014 12H0c0 3.042 1.135 5.824 3 7.938l3-2.647z"
                  >
                  </path>
                </svg>
              </div>
              <div class="ml-3">
                <p class="text-sm text-blue-700 dark:text-blue-400">
                  Generating workflow with AI... This may take a minute.
                </p>
              </div>
            </div>
          </div>
        <% end %>

        <%= if @error do %>
          <div class="rounded-md bg-red-50 p-4 dark:bg-red-900/20">
            <div class="flex">
              <div class="ml-3">
                <h3 class="text-sm font-medium text-red-800 dark:text-red-400">
                  Generation Failed
                </h3>
                <div class="mt-2 text-sm text-red-700 dark:text-red-300">
                  <p>{@error}</p>
                </div>
              </div>
            </div>
          </div>
        <% end %>

        <div class="flex items-center justify-between">
          <button
            type="submit"
            disabled={@generating or @description == ""}
            class="rounded-md bg-blue-600 px-3 py-2 text-sm font-semibold text-white shadow-sm hover:bg-blue-500 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-600 disabled:cursor-not-allowed disabled:opacity-50"
          >
            Generate Workflow
          </button>
          <.link
            navigate={~p"/workflows"}
            class="text-sm font-semibold leading-6 text-gray-900 hover:text-gray-700 dark:text-white dark:hover:text-gray-300"
          >
            Cancel
          </.link>
        </div>
      </form>
    </div>
    """
  end

  # Private helpers

  defp get_llm_client_module("claude"), do: LLM.ClaudeClient
  defp get_llm_client_module("gpt4"), do: LLM.GPT4Client
  defp get_llm_client_module("ollama"), do: LLM.OllamaClient
  defp get_llm_client_module("lm_studio"), do: LLM.LMStudioClient
  defp get_llm_client_module(_), do: LLM.ClaudeClient

  defp get_tenant_id(_socket), do: Ecto.UUID.generate()
  defp get_user_id(_socket), do: Ecto.UUID.generate()

  defp convert_nodes_to_maps(nodes) do
    Enum.map(nodes, fn node ->
      %{
        "id" => node.id,
        "kind" => Atom.to_string(node.kind),
        "name" => node.name,
        "description" => node.description,
        "op" => node.op,
        "params" => node.params,
        "inputs" => node.inputs,
        "outputs" => node.outputs,
        "tags" => node.tags
      }
    end)
  end

  defp convert_edges_to_maps(edges) do
    Enum.map(edges, fn edge ->
      %{
        "from" => edge.from,
        "to" => edge.to,
        "artifacts" => edge.artifacts,
        "kind" => Atom.to_string(edge.kind)
      }
    end)
  end
end
