bin/prismatic_platform eval "
IO.puts(\"=== TESTING HOPAX OWNERSHIP FIX (POST-DEPLOYMENT) ===\")
ico = \"60779713\"
result = PrismaticCer.vet_supplier(ico, depth: :comprehensive)

case result do
  {:ok, %{beneficial_owners: owners}} ->
    IO.puts(\"\n=== BENEFICIAL OWNERS ===\")
    Enum.each(owners, fn owner ->
      ownership = Map.get(owner, :ownership_pct) || Map.get(owner, :ownership_percentage) || 0.0
      IO.puts(\"Owner: #{owner.name} - #{ownership}%\")
    end)
    
    total_ownership = Enum.reduce(owners, 0.0, fn owner, acc ->
      ownership = Map.get(owner, :ownership_pct) || Map.get(owner, :ownership_percentage) || 0.0
      acc + ownership
    end)
    
    IO.puts(\"\nTotal ownership: #{total_ownership}%\")
    
    if total_ownership == 100.0 do
      IO.puts(\"✅ HOPAX FIX SUCCESSFUL: 100% ownership\")
    else
      IO.puts(\"❌ HOPAX FIX FAILED: Expected 100%, got #{total_ownership}%\")
    end
    
  {:error, error} ->
    IO.puts(\"❌ ERROR: #{inspect(error)}\")
end
"
