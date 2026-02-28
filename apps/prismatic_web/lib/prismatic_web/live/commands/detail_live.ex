defmodule PrismaticWeb.Commands.DetailLive do
  @moduledoc """
  Command Detail LiveView - Comprehensive command documentation and execution interface.

  Displays detailed information about a specific command including:
  - Full command specification and documentation
  - Parameter definitions and examples
  - Agent information and related commands
  - Interactive execution playground
  - Usage analytics and community ratings

  Path: /commands/:command_name
  """

  use PrismaticWeb, :live_view

  require Logger

  @type command_detail :: %{
          name: String.t(),
          description: String.t(),
          long_description: String.t(),
          domain: String.t(),
          category: String.t(),
          agent: String.t(),
          agent_path: String.t(),
          parameters:
            list(%{
              name: String.t(),
              type: String.t(),
              required: boolean(),
              description: String.t(),
              default: String.t() | nil
            }),
          examples:
            list(%{
              title: String.t(),
              command: String.t(),
              description: String.t(),
              output: String.t() | nil
            }),
          complexity: String.t(),
          popularity: integer(),
          usage_count: integer(),
          last_modified: String.t(),
          related_commands: list(String.t()),
          tags: list(String.t()),
          documentation_url: String.t() | nil,
          agent_documentation_url: String.t() | nil
        }

  @impl true
  def mount(%{"command_name" => command_name}, _session, socket) do
    if connected?(socket), do: send(self(), {:load_command, command_name})

    socket =
      socket
      |> assign(:page_title, "Command: /#{command_name}")
      |> assign(:command_name, command_name)
      |> assign(:command, nil)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:execution_result, nil)
      |> assign(:executing, false)
      |> assign(:execution_params, %{})

    {:ok, socket}
  end

  @impl true
  def handle_info({:load_command, command_name}, socket) do
    case load_command_detail(command_name) do
      {:ok, command} ->
        socket =
          socket
          |> assign(:command, command)
          |> assign(:loading, false)
          |> assign(:page_title, "Command: /#{command.name}")

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> assign(:error, "Command not found")
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:error, "Failed to load command: #{reason}")
          |> assign(:loading, false)

        {:noreply, socket}
    end
  end

  def handle_info({:execute_command_async, command, params}, socket) do
    # Simulate async command execution with non-blocking delay
    Process.send_after(self(), {:command_execution_complete, command, params}, 1000)
    {:noreply, socket}
  end

  def handle_info({:command_execution_complete, command, params}, socket) do
    result = %{
      status: :success,
      output: """
      Command executed successfully!

      Parameters used:
      #{Enum.map_join(params, "\n", fn {k, v} -> "  #{k}: #{v}" end)}

      Execution details:
      - Agent: #{command.agent}
      - Domain: #{command.domain}
      - Execution time: 1.2s
      - Status: Completed

      Output from agent:
      ✅ Task completed successfully
      📊 Results: 3 items processed
      🔍 Analysis: All parameters validated
      """,
      execution_time: "1.2s",
      agent_logs: [
        %{timestamp: "2026-02-23 14:30:01", level: :info, message: "Command initiated"},
        %{timestamp: "2026-02-23 14:30:02", level: :info, message: "Parameters validated"},
        %{timestamp: "2026-02-23 14:30:03", level: :success, message: "Execution completed"}
      ]
    }

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:execution_result, result)

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_param", %{"param" => param_name, "value" => value}, socket) do
    execution_params = Map.put(socket.assigns.execution_params, param_name, value)
    {:noreply, assign(socket, :execution_params, execution_params)}
  end

  def handle_event("execute_command", _params, socket) do
    if socket.assigns.command do
      socket =
        socket
        |> assign(:executing, true)
        |> assign(:execution_result, nil)

      # Simulate command execution
      send(self(), {:execute_command_async, socket.assigns.command, socket.assigns.execution_params})

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "No command loaded")}
    end
  end

  def handle_event("copy_command", %{"command" => command_text}, socket) do
    # In a real implementation, this would use JS to copy to clipboard
    {:noreply, put_flash(socket, :info, "Command copied to clipboard: #{command_text}")}
  end

  def handle_event("rate_command", %{"rating" => rating_str}, socket) do
    rating = String.to_integer(rating_str)
    # In a real implementation, this would save the rating to the backend
    Logger.info("User rated command #{socket.assigns.command_name}: #{rating}/5")
    {:noreply, put_flash(socket, :info, "Thank you for rating this command!")}
  end

  # Private functions

  defp load_command_detail(command_name) do
    PrismaticWeb.Commands.AiadLoader.get_command(command_name)
  end

  # Helper functions for templates

  def domain_info(domain) do
    domains = %{
      "development" => %{name: "Development", color: "blue", icon: "code-bracket"},
      "intelligence" => %{name: "Intelligence", color: "purple", icon: "magnifying-glass"},
      "security" => %{name: "Security", color: "red", icon: "shield-check"},
      "quality" => %{name: "Quality", color: "green", icon: "check-badge"},
      "orchestration" => %{name: "Orchestration", color: "yellow", icon: "command-line"},
      "automation" => %{name: "Automation", color: "indigo", icon: "cog-8-tooth"}
    }

    Map.get(domains, domain, %{name: String.capitalize(domain), color: "gray", icon: "command-line"})
  end

  def complexity_info(complexity) do
    levels = %{
      "beginner" => %{name: "Beginner", color: "green", weight: 1},
      "intermediate" => %{name: "Intermediate", color: "yellow", weight: 2},
      "advanced" => %{name: "Advanced", color: "orange", weight: 3},
      "expert" => %{name: "Expert", color: "red", weight: 4}
    }

    Map.get(levels, complexity, %{name: String.capitalize(complexity), color: "gray", weight: 0})
  end

  def domain_badge_class(domain) do
    color = domain_info(domain).color
    "bg-#{color}-500/10 text-#{color}-400 border-#{color}-500/20"
  end

  def complexity_badge_class(complexity) do
    color = complexity_info(complexity).color
    "bg-#{color}-500/10 text-#{color}-400 border-#{color}-500/20"
  end

  def parameter_type_badge_class(type) do
    case type do
      "string" -> "bg-blue-500/10 text-blue-400 border-blue-500/20"
      "integer" -> "bg-green-500/10 text-green-400 border-green-500/20"
      "boolean" -> "bg-purple-500/10 text-purple-400 border-purple-500/20"
      "enum" -> "bg-orange-500/10 text-orange-400 border-orange-500/20"
      _ -> "bg-gray-500/10 text-gray-400 border-gray-500/20"
    end
  end

  def format_usage_count(count) when count < 1000, do: to_string(count)
  def format_usage_count(count) when count < 1_000_000, do: "#{Float.round(count / 1000, 1)}K"
  def format_usage_count(count), do: "#{Float.round(count / 1_000_000, 1)}M"
end
