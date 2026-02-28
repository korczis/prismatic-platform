#!/bin/bash
# Simple approach to fix all remaining Benchee files one by one

set -e

FILES=(
    "../apps/prismatic_mycelial_nx/lib/prismatic_mycelial_nx/benchmark/suite.ex"
    "../apps/prismatic_mycelial_nx/lib/prismatic_mycelial_nx/benchmark/pipeline_benchmark.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/core.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/domain_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/czech_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/ip_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/email_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/adapter_benchmarks.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/threat_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/breach_intelligence.ex"
)

echo "Checking and fixing ${#FILES[@]} files..."

for file in "${FILES[@]}"; do
    if [[ -f "$file" ]]; then
        # Check if file has Benchee.run but not Code.ensure_loaded?
        if grep -q "Benchee\.run" "$file" && ! grep -q "Code.ensure_loaded?(Benchee)" "$file"; then
            echo "Processing: $file"

            # Create backup
            cp "$file" "${file}.backup"

            # Use sed to perform the transformation
            # This is a complex multi-line replacement, but let's try a simpler approach
            # First, let's just check what pattern exists

            if grep -A 20 "result =" "$file" | grep -q "{:ok, analyze_results"; then
                echo "  Pattern: result = + {:ok, analyze_results} - like crypto_intelligence.ex"

                # Use a Python one-liner to do the replacement
                python3 - "$file" << 'EOF'
import sys
import re

file_path = sys.argv[1]
with open(file_path, 'r') as f:
    content = f.read()

# Pattern for result = Benchee.run(...) followed by {:ok, analyze_results(...)}
pattern = r'(\s*)result =\s*\n(\s+)Benchee\.run\(\s*\n(.*?)\n(\s+)\)\s*\n\s*\{:ok, analyze_results\(([^)]+)\)\}'

def replacement(match):
    indent = match.group(1)
    args = match.group(3)
    result_var = match.group(5)
    return f"""{indent}result =
{indent}  if Code.ensure_loaded?(Benchee) do
{indent}    Benchee.run(
{args}
{indent}    )
{indent}  else
{indent}    {{:error, :benchee_not_available}}
{indent}  end

{indent}case result do
{indent}  {{:error, :benchee_not_available}} = error -> error
{indent}  benchmark_result -> {{:ok, analyze_results(benchmark_result)}}
{indent}end"""

content = re.sub(pattern, replacement, content, flags=re.MULTILINE | re.DOTALL)

with open(file_path, 'w') as f:
    f.write(content)
EOF

                if grep -q "Code.ensure_loaded?(Benchee)" "$file"; then
                    echo "  ✓ Fixed with Python script"
                else
                    echo "  ! Python fix failed, reverting"
                    mv "${file}.backup" "$file"
                fi

            elif grep -A 5 -B 2 "Benchee\.run" "$file" | grep -q ":ok"; then
                echo "  Pattern: Benchee.run + :ok - like api_benchmark.ex"

                # For simpler pattern Benchee.run(..., opts) followed by :ok
                sed -i.bak -E '
                    /Benchee\.run\([^)]*opts\)/{
                        N
                        s/(\s*)Benchee\.run\(([^)]*)\)\s*\n(\s*):ok/\1result =\
\1  if Code.ensure_loaded?(Benchee) do\
\1    Benchee.run(\2)\
\1  else\
\1    {:error, :benchee_not_available}\
\1  end\
\
\1case result do\
\1  {:error, :benchee_not_available} = error -> error\
\1  _ -> :ok\
\1end/
                    }
                ' "$file"

                if grep -q "Code.ensure_loaded?(Benchee)" "$file"; then
                    echo "  ✓ Fixed with sed"
                    rm "${file}.bak"
                else
                    echo "  ! Sed fix failed, reverting"
                    mv "${file}.bak" "$file"
                fi

            else
                echo "  ! Unknown pattern, skipping"
            fi
        else
            echo "  - Already fixed or no Benchee.run: $file"
        fi
    else
        echo "  ! File not found: $file"
    fi
done

echo "Testing compilation..."
if mix clean && mix compile --warnings-as-errors 2>&1 | grep -q "Benchee\.run"; then
    echo "❌ Still have warnings"
    mix compile --warnings-as-errors 2>&1 | grep -c "Benchee\.run" | head -1
else
    echo "✓ All warnings fixed!"
fi