# Ensure all required apps are compiled and loaded
Mix.Task.run("compile")

# Start all application dependencies
Application.ensure_all_started(:telemetry)
Application.ensure_all_started(:logger)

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

  {:error, reason} ->
    raise "Failed to start :prismatic_mcp application: #{inspect(reason)}"
end

ExUnit.start()
