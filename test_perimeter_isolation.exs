IO.puts("====================")
IO.puts("PERIMETER ISOLATION TEST")
IO.puts("====================\n")

# Test 1: Check which applications are loaded
IO.puts("TEST 1: Loaded applications")
IO.puts("--------------------------")
loaded_apps = :application.loaded_applications() 
              |> Enum.map(fn {app, _desc, _version} -> app end)
              |> Enum.sort()

prismatic_apps = loaded_apps |> Enum.filter(&(String.contains?(Atom.to_string(&1), "prismatic")))
IO.puts("Prismatic apps loaded: #{inspect(prismatic_apps)}")

# Test 2: Check ProductGate if available
IO.puts("\nTEST 2: ProductGate status")
IO.puts("--------------------------")
if Code.ensure_loaded?(PrismaticKernel.ProductGate) do
  IO.puts("ProductGate loaded: YES")
  IO.puts("Current product: #{inspect(PrismaticKernel.ProductGate.current_product())}")
  IO.puts("Should start prismatic_claude: #{PrismaticKernel.ProductGate.should_start?(:prismatic_claude)}")
  IO.puts("Should start prismatic_perimeter: #{PrismaticKernel.ProductGate.should_start?(:prismatic_perimeter)}")
  IO.puts("Should start prismatic: #{PrismaticKernel.ProductGate.should_start?(:prismatic)}")
else
  IO.puts("ProductGate loaded: NO")
end

# Test 3: Check if McpAutoLoader would start
IO.puts("\nTEST 3: MCP auto-loading")
IO.puts("--------------------------") 
if Code.ensure_loaded?(PrismaticClaude.McpAutoLoader) do
  IO.puts("McpAutoLoader module: AVAILABLE")
else
  IO.puts("McpAutoLoader module: NOT AVAILABLE")
end

# Test 4: Check MCP configuration
IO.puts("\nTEST 4: MCP configuration")
IO.puts("--------------------------")
mcp_config = Application.get_env(:prismatic, :mcp, [])
IO.puts("MCP enabled: #{Keyword.get(mcp_config, :enabled, true)}")

IO.puts("\n====================")
IO.puts("TEST COMPLETE")
IO.puts("====================")
