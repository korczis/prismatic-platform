# Ensure all required apps are compiled and loaded
Mix.Task.run("compile")

# Start all application dependencies in order
Application.ensure_all_started(:telemetry)
Application.ensure_all_started(:logger)
Application.ensure_all_started(:phoenix_pubsub)

# Start prismatic app first (required dependency)
Application.ensure_all_started(:prismatic)

# Start the MCP application explicitly
case Application.ensure_all_started(:prismatic_mcp) do
  {:ok, _apps} ->
    # Wait for supervisor and GenServer to be fully initialized
    Process.sleep(100)

    # Verify GenServer is available
    case Process.whereis(Prismatic.MCP.Context) do
      nil ->
        raise """
        Prismatic.MCP.Context GenServer failed to start.

        Application started: #{inspect(Application.started_applications() |> Enum.map(&elem(&1, 0)))}
        """

      pid ->
        IO.puts("✓ MCP Context GenServer started: #{inspect(pid)}")
    end

    # Verify Cooperation GenServer is available (with retry)
    wait_for_process = fn name, retries ->
      Enum.reduce_while(1..retries, nil, fn _attempt, _acc ->
        case Process.whereis(name) do
          nil ->
            Process.sleep(50)
            {:cont, nil}

          pid ->
            {:halt, pid}
        end
      end)
    end

    case wait_for_process.(PrismaticMcp.Cooperation, 10) do
      nil ->
        raise "PrismaticMcp.Cooperation GenServer failed to start after retries"

      pid ->
        IO.puts("✓ MCP Cooperation GenServer started: #{inspect(pid)}")
    end

  {:error, reason} ->
    raise "Failed to start :prismatic_mcp application: #{inspect(reason)}"
end

ExUnit.start()
