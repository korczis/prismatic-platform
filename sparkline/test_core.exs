# Test CORE Engine
alias Sparkline.Analysis.CoreContract

input = %{
  content:
    "Excited to announce our new AI-powered content analysis platform! 🚀 #innovation #tech #startup",
  platform: "linkedin",
  deterministic_seed: 42,
  target_audience: "professional",
  content_goal: "engagement"
}

# Validate input
{:ok, validated} = CoreContract.validate_input(input)

IO.puts("\n✅ Input validated successfully!")
IO.inspect(validated, label: "Validated Input")

# Check contract
spec = CoreContract.contract_specification()
IO.puts("\n📋 Contract Status: #{spec["contract_status"]}")
IO.puts("Version: #{spec["version"]}")
IO.puts("Deterministic Guarantee: #{spec["deterministic_guarantee"]}")

# Check schemas
input_schema = CoreContract.input_schema()
result_schema = CoreContract.result_schema()

IO.puts("\n✅ JSON Schemas defined:")
IO.puts("  - Input schema: #{input_schema["$id"]}")
IO.puts("  - Result schema: #{result_schema["$id"]}")

IO.puts("\n🎯 CORE Contract Implementation Complete!")
