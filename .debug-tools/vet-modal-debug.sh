#!/bin/bash

# VET Modal Automated Debug Script
# Collects ALL diagnostic info before LLM consultation

VET_ID="$1"
DEBUG_OUTPUT="debug-$(date +%Y-%m-%d-%H%M%S).md"

echo "# VET Modal Debug Report: $VET_ID" > "$DEBUG_OUTPUT"
echo "Generated: $(date)" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 1. Database verification
echo "## 1. Database State" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
fly ssh console -a prismatic-prod -C "bin/prismatic_platform eval '
case PrismaticCer.Vetting.get_vetting_by_id(\"$VET_ID\") do
  {:ok, vetting} ->
    IO.puts(\"✅ VET EXISTS\")
    IO.puts(\"ID: #{vetting.id}\")
    IO.puts(\"Company: #{vetting.company_name}\")
    IO.puts(\"Risk Level: #{vetting.risk_level}\")

    # Check data structure
    IO.puts(\"\\n--- Beneficial Owners Structure ---\")
    case vetting.beneficial_owners do
      [owner | _] ->
        IO.puts(\"First owner keys: #{inspect(Map.keys(owner))}\")
        IO.puts(\"Name access test:\")
        IO.puts(\"  owner[:name] = #{inspect(owner[:name])}\")
        IO.puts(\"  owner[\\\"name\\\"] = #{inspect(owner[\"name\"])}\")
      [] ->
        IO.puts(\"No beneficial owners\")
    end

  {:error, reason} ->
    IO.puts(\"❌ VET NOT FOUND: #{inspect(reason)}\")
end
'" 2>/dev/null >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 2. Template analysis
echo "## 2. Template Analysis" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "Template file: apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex" >> "$DEBUG_OUTPUT"
grep -n "beneficial_owners" apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex | head -5 >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"
echo "Key access patterns:" >> "$DEBUG_OUTPUT"
grep -n "\.name\|\.role\|\.share" apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex | head -10 >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 3. Error logs
echo "## 3. Recent Error Logs" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
fly logs -a prismatic-prod --since=30m 2>&1 | grep -i -E "error|crash|keyerror|$VET_ID" | tail -10 >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 4. Compilation check
echo "## 4. Compilation Status" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
mix compile 2>&1 | grep -E "warning|error" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 5. Helper functions check
echo "## 5. Helper Functions Status" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "Checking for defensive helper functions..." >> "$DEBUG_OUTPUT"
grep -n "get_owner_name\|get_vetting_field\|safe_get_nested" apps/prismatic_web/lib/prismatic_web/live/cer/cer_dashboard_live.ex >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 6. Test coverage
echo "## 6. Related Test Coverage" >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
find apps -name "*test*" -path "*/cer/*" -name "*.exs" | head -5 >> "$DEBUG_OUTPUT"
echo "\`\`\`" >> "$DEBUG_OUTPUT"
echo "" >> "$DEBUG_OUTPUT"

# 7. Diagnostic summary
echo "## 7. Automated Diagnosis" >> "$DEBUG_OUTPUT"

# Quick pattern matching
if grep -q "KeyError.*:name" <<< "$(fly logs -a prismatic-prod --since=30m 2>/dev/null)"; then
    echo "🔍 **PATTERN DETECTED**: String/Atom key mismatch" >> "$DEBUG_OUTPUT"
    echo "- Likely cause: Template expects atom keys, production data has string keys" >> "$DEBUG_OUTPUT"
    echo "- Fix: Add helper functions for dual key access" >> "$DEBUG_OUTPUT"
elif ! fly ssh console -a prismatic-prod -C "bin/prismatic_platform eval 'PrismaticCer.Vetting.get_vetting_by_id(\"$VET_ID\")'" 2>/dev/null | grep -q "✅"; then
    echo "🔍 **PATTERN DETECTED**: VET not found in database" >> "$DEBUG_OUTPUT"
    echo "- Likely cause: Phantom VET or data loss" >> "$DEBUG_OUTPUT"
    echo "- Fix: Add error handling for missing VETs" >> "$DEBUG_OUTPUT"
else
    echo "🔍 **NO OBVIOUS PATTERN**: Manual investigation required" >> "$DEBUG_OUTPUT"
fi

echo "" >> "$DEBUG_OUTPUT"
echo "Debug report saved: $DEBUG_OUTPUT"
echo "Use this report with LLM for efficient diagnosis."