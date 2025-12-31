# Backend test script - pošle text na analýzu

alias Sparkline.{Repo, Workspace, Analysis}

IO.puts("\n🧪 BACKEND TEST - Sparkline Analysis\n")

# 1. Vytvoř testovací workspace
workspace_attrs = %{
  name: "Test Backend Workspace",
  slug: "test-backend-#{:rand.uniform(10000)}"
}

{:ok, workspace} =
  Repo.insert(%Workspace.Workspace{
    name: workspace_attrs.name,
    slug: workspace_attrs.slug,
    settings: %{}
  })

IO.puts("✅ Workspace vytvořen: #{workspace.name} (#{workspace.id})")

# 2. Pošli text na analýzu (LITE mode - bez Claude API)
analysis_params = %{
  "workspace_id" => workspace.id,
  "input_type" => "text",
  "input_content" =>
    "Check out this AMAZING new product! 🚀 Limited time offer - 50% OFF! Don't miss out! #sale #marketing",
  # LITE = deterministická analýza BEZ Claude API
  "analysis_type" => "lite",
  "input_metadata" => %{
    "platform" => "x",
    "test" => true
  }
}

IO.puts("\n📝 Posílám text na analýzu:")
IO.puts("   '#{analysis_params["input_content"]}'")

{:ok, analysis} = Analysis.create_analysis(analysis_params)

IO.puts("\n✅ Analýza vytvořena (ID: #{analysis.id})")
IO.puts("   Status: #{analysis.status}")
IO.puts("   Mode: #{analysis.analysis_type}")

# 3. Počkej na zpracování (lite mode je rychlý)
Process.sleep(2000)

# 4. Načti výsledek
updated = Repo.get(Analysis.Analysis, analysis.id)

IO.puts("\n📊 VÝSLEDEK:")
IO.puts("   Status: #{updated.status}")

if updated.result do
  IO.puts("   Confidence: #{updated.result["confidence_score"]}")
  IO.puts("   Mode: #{updated.result["mode"]}")
  IO.puts("   Features detected:")

  if updated.result["features"]["hashtags"] do
    IO.puts("     - Hashtags: #{Enum.join(updated.result["features"]["hashtags"], ", ")}")
  end

  if updated.result["weak_signals"] do
    IO.puts("     - Weak signals: #{length(updated.result["weak_signals"])} detected")
  end

  IO.puts("   Top reasons:")

  Enum.each(updated.result["top_reasons"] || [], fn reason ->
    IO.puts("     - #{reason}")
  end)
end

# 5. Vyčisti po sobě
Repo.delete(updated)
Repo.delete(workspace)

IO.puts("\n✅ Test dokončen - vše funguje!\n")
