# Quick Demo Test for Email OSINT Vertical Slice
# Run with: elixir quick-demo-test.exs

alias Prismatic.Investigations

IO.puts("\n🎯 QUICK DEMO TEST - Email OSINT Vertical Slice")
IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")

# Test 1: Create Case
IO.puts("\n📋 Step 1: Creating investigation case...")
case_params = %{
  identifier: "demo.test@example.com",
  identifier_type: :email,
  priority: :high,
  title: "Quick Demo Test",
  description: "Vertical slice validation"
}

case Investigations.create_case(case_params) do
  {:ok, case_record} ->
    IO.puts("✅ Case created successfully: #{case_record.id}")
    IO.puts("   Email: #{case_record.identifier}")
    IO.puts("   Type: #{case_record.identifier_type}")
    IO.puts("   Status: #{case_record.status}")

    # Test 2: Start Epistemic Run
    IO.puts("\n🚀 Step 2: Starting epistemic run...")
    case Investigations.start_epistemic_run(case_record) do
      {:ok, run} ->
        IO.puts("✅ Epistemic run started: #{run.id}")
        IO.puts("   Status: #{run.status}")
        IO.puts("   Progress: #{run.progress.completion_pct}%")
        IO.puts("   Case ID: #{run.case_id}")

        # Test 3: Create Mock IR Result
        IO.puts("\n🕵️ Step 3: Creating mock IR result...")
        ir_params = %{
          run_id: run.id,
          agent_id: "demo-agent",
          result_type: :osint_data,
          osint_data: %{
            email: case_record.identifier,
            sources: ["demo-source"],
            reputation_score: 0.75
          },
          confidence_score: 0.85
        }

        case Investigations.create_ir_result(ir_params) do
          {:ok, ir_result} ->
            IO.puts("✅ IR Result created: #{ir_result.id}")
            IO.puts("   Agent: #{ir_result.agent_id}")
            IO.puts("   Type: #{ir_result.result_type}")
            IO.puts("   Confidence: #{ir_result.confidence_score}")

            # Test 4: Create Report
            IO.puts("\n📊 Step 4: Creating epistemic report...")
            report_params = %{
              case_id: case_record.id,
              run_id: run.id,
              summary: "Demo investigation completed successfully for #{case_record.identifier}. Mock data shows medium-risk profile.",
              sources: [
                %{name: "Demo Source", url: "https://demo.example.com"}
              ],
              risk_assessment: %{
                overall_risk: "medium",
                score: 0.65,
                factors: ["Mock data analysis"],
                mitigation: ["Enable monitoring"]
              },
              evidence: [
                %{
                  type: "demo",
                  description: "Mock evidence for testing",
                  confidence: 0.85,
                  source: "demo-agent"
                }
              ]
            }

            case Investigations.create_report(report_params) do
              {:ok, report} ->
                IO.puts("✅ Report created: #{report.id}")
                IO.puts("   Summary: #{String.slice(report.summary, 0, 50)}...")
                IO.puts("   Sources: #{length(report.sources)}")
                IO.puts("   Risk: #{report.risk_assessment.overall_risk}")

                # Test 5: Export to Markdown
                IO.puts("\n📝 Step 5: Exporting to markdown...")
                markdown = Prismatic.Investigations.EpistemicReport.to_markdown(report)

                # Save markdown to file
                File.write!("/tmp/demo-test-report.md", markdown)

                IO.puts("✅ Markdown exported to: /tmp/demo-test-report.md")
                IO.puts("   Length: #{String.length(markdown)} characters")

                # Test 6: Complete Run
                IO.puts("\n🏁 Step 6: Completing run...")
                case Investigations.complete_run(run) do
                  {:ok, completed_run} ->
                    IO.puts("✅ Run completed: #{completed_run.id}")
                    IO.puts("   Status: #{completed_run.status}")
                    IO.puts("   Duration: #{completed_run.duration_ms}ms")
                    IO.puts("   Started: #{completed_run.started_at}")
                    IO.puts("   Completed: #{completed_run.completed_at}")

                    IO.puts("\n🎉 DEMO SUCCESS - VERTICAL SLICE VALIDATED")
                    IO.puts("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
                    IO.puts("\n📊 Summary:")
                    IO.puts("   ✅ Case Creation: SUCCESS")
                    IO.puts("   ✅ Run Initialization: SUCCESS")
                    IO.puts("   ✅ IR Result Storage: SUCCESS")
                    IO.puts("   ✅ Report Generation: SUCCESS")
                    IO.puts("   ✅ Markdown Export: SUCCESS")
                    IO.puts("   ✅ Run Completion: SUCCESS")
                    IO.puts("\n💡 Demo report available at: /tmp/demo-test-report.md")
                    IO.puts("💡 View with: cat /tmp/demo-test-report.md")

                  {:error, reason} ->
                    IO.puts("❌ Failed to complete run: #{inspect(reason)}")
                end

              {:error, reason} ->
                IO.puts("❌ Failed to create report: #{inspect(reason)}")
            end

          {:error, reason} ->
            IO.puts("❌ Failed to create IR result: #{inspect(reason)}")
        end

      {:error, reason} ->
        IO.puts("❌ Failed to start epistemic run: #{inspect(reason)}")
    end

  {:error, reason} ->
    IO.puts("❌ Failed to create case: #{inspect(reason)}")
end

IO.puts("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
IO.puts("🎯 QUICK DEMO TEST COMPLETE")