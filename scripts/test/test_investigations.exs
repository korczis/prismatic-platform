# Simple test script to verify persistent investigations are working
# Run with: cd apps/prismatic_web && mix run ../../test_investigations.exs

alias PrismaticWeb.Contexts.Investigations
alias PrismaticWeb.Schemas.Investigation

IO.puts("Testing persistent investigations...")

# Test 1: Create an investigation
IO.puts("\n1. Creating a new investigation...")
attrs = %{
  "target" => "test@example.com",
  "type" => "email",
  "description" => "Test investigation for persistence",
  "status" => "active",
  "priority" => "normal"
}

case Investigations.create_investigation(attrs) do
  {:ok, investigation} ->
    IO.puts("✅ Investigation created successfully!")
    IO.puts("   ID: #{investigation.id}")
    IO.puts("   Investigation ID: #{investigation.investigation_id}")
    IO.puts("   Target: #{investigation.target}")
    IO.puts("   Type: #{investigation.type}")
    IO.puts("   Status: #{investigation.status}")

    # Test 2: Retrieve the investigation
    IO.puts("\n2. Retrieving the investigation...")
    case Investigations.get_investigation(investigation.id) do
      nil ->
        IO.puts("❌ Failed to retrieve investigation")
      retrieved ->
        IO.puts("✅ Investigation retrieved successfully!")
        IO.puts("   Target: #{retrieved.target}")
        IO.puts("   Status: #{retrieved.status}")
    end

    # Test 3: Update investigation progress
    IO.puts("\n3. Updating investigation progress...")
    case Investigations.update_investigation_progress(investigation, 50, %{"modified_by" => "test_script"}) do
      {:ok, updated} ->
        IO.puts("✅ Progress updated successfully!")
        IO.puts("   Progress: #{updated.progress}%")
        IO.puts("   Status: #{updated.status}")
        IO.puts("   Modified by: #{updated.modified_by}")

      {:error, changeset} ->
        IO.puts("❌ Failed to update progress: #{inspect(changeset.errors)}")
    end

    # Test 4: Complete the investigation
    IO.puts("\n4. Completing the investigation...")
    final_data = %{
      "results" => %{"findings" => ["Email verified", "Domain analysis complete"]},
      "confidence_score" => 0.95,
      "summary" => %{"recommendation" => "low_risk", "findings_count" => 2}
    }

    case Investigations.complete_investigation(investigation, final_data, "test_script") do
      {:ok, completed} ->
        IO.puts("✅ Investigation completed successfully!")
        IO.puts("   Status: #{completed.status}")
        IO.puts("   Progress: #{completed.progress}%")
        IO.puts("   Confidence: #{completed.confidence_score}")
        IO.puts("   Completed at: #{completed.completed_at}")

      {:error, changeset} ->
        IO.puts("❌ Failed to complete investigation: #{inspect(changeset.errors)}")
    end

    # Test 5: List investigations
    IO.puts("\n5. Listing all investigations...")
    investigations = Investigations.list_investigations(limit: 10)
    IO.puts("✅ Found #{length(investigations)} investigations")

    # Test 6: Get investigation metrics
    IO.puts("\n6. Getting investigation metrics...")
    case Investigations.get_investigation_metrics() do
      {:ok, metrics} ->
        IO.puts("✅ Metrics retrieved successfully!")
        IO.puts("   Total: #{metrics.total}")
        IO.puts("   Active: #{metrics.active}")
        IO.puts("   Completed: #{metrics.completed}")
        IO.puts("   Success rate: #{metrics.success_rate}%")

      {:error, reason} ->
        IO.puts("❌ Failed to get metrics: #{inspect(reason)}")
    end

    # Test 7: Email investigation compatibility
    IO.puts("\n7. Testing email investigation compatibility...")
    analysis_id = "email_test_#{System.unique_integer()}"
    email_results = %{
      reputation_score: 85,
      risk_assessment: %{level: "medium"},
      breach_results: %{breaches_found: 2}
    }
    email_metadata = %{target_email: "compatibility@example.com"}

    case Investigations.save_investigation(analysis_id, email_results, email_metadata) do
      {:ok, ^analysis_id} ->
        IO.puts("✅ Email investigation compatibility working!")

        # Verify retrieval by analysis_id
        case Investigations.get_investigation_by_analysis_id(analysis_id) do
          nil ->
            IO.puts("❌ Failed to retrieve by analysis_id")
          email_investigation ->
            IO.puts("✅ Retrieved by analysis_id successfully!")
            IO.puts("   Analysis ID: #{email_investigation.analysis_id}")
            IO.puts("   Type: #{email_investigation.type}")
            IO.puts("   Target: #{email_investigation.target}")
        end

      {:error, reason} ->
        IO.puts("❌ Email investigation compatibility failed: #{inspect(reason)}")
    end

  {:error, changeset} ->
    IO.puts("❌ Failed to create investigation: #{inspect(changeset.errors)}")
end

IO.puts("\n🎉 Persistent investigations test completed!")
