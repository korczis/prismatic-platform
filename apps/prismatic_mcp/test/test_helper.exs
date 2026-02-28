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
    # Wait for supervisor and GenServer using proper async patterns
    wait_for_genserver = fn name, max_attempts ->
      Enum.reduce_while(1..max_attempts, nil, fn attempt, _acc ->
        case Process.whereis(name) do
          nil when attempt < max_attempts ->
            # Use send_after instead of Process.sleep for non-blocking wait
            receive do
            after
              10 -> {:cont, nil}
            end

          nil ->
            {:halt, {:error, :timeout}}

          pid ->
            {:halt, {:ok, pid}}
        end
      end)
    end

    # Verify GenServer is available
    case wait_for_genserver.(Prismatic.MCP.Context, 20) do
      {:error, :timeout} ->
        raise """
        Prismatic.MCP.Context GenServer failed to start within timeout.

        Application started: #{inspect(Application.started_applications() |> Enum.map(&elem(&1, 0)))}
        """

      {:ok, pid} ->
        IO.puts("✓ MCP Context GenServer started: #{inspect(pid)}")
    end

    # Verify Cooperation GenServer is available
    case wait_for_genserver.(PrismaticMcp.Cooperation, 20) do
      {:error, :timeout} ->
        raise "PrismaticMcp.Cooperation GenServer failed to start within timeout"

      {:ok, pid} ->
        IO.puts("✓ MCP Cooperation GenServer started: #{inspect(pid)}")
    end

  {:error, reason} ->
    raise "Failed to start :prismatic_mcp application: #{inspect(reason)}"
end

ExUnit.start()
