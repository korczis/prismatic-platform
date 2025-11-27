# Minimal E2E validation - can run outside IEx
alias Prismatic.Investigations

# Create test case
{:ok, test_case} = Investigations.create_case(%{
  identifier: "minimal-test@example.com",
  identifier_type: :email,
  priority: :normal,
  tags: ["minimal-test"]
})

IO.puts("✅ Case created: #{test_case.id}")

# Start run
{:ok, run} = Investigations.start_epistemic_run(test_case)
IO.puts("✅ Run created: #{run.id}, Status: #{run.status}")

# List all cases
cases = Investigations.list_cases()
IO.puts("✅ Total cases: #{length(cases)}")

IO.puts("\n🎉 Minimal validation PASSED")
