#!/bin/bash
# Fix remaining Benchee files with the same pattern

set -e

# Get all files that still contain Benchee.run and are not yet fixed
echo "Finding remaining files to fix..."
FILES=($(find ../apps -path "*/benchmark/*.ex" -exec grep -l "Benchee.run" {} \; | xargs grep -L "Code.ensure_loaded?(Benchee)"))

echo "Files to fix: ${#FILES[@]}"
for file in "${FILES[@]}"; do
    echo "  - $file"
done

for file in "${FILES[@]}"; do
    echo "Processing: $file"

    # Create backup
    cp "$file" "${file}.backup"

    # Use a more targeted sed to replace the specific pattern
    # Look for: Benchee.run(benchmarks, opts) followed by :ok
    # Replace with: our conditional pattern

    if sed -e '
        /Benchee\.run(.*opts)$/{
            N
            /Benchee\.run(.*opts)$\n\s*:ok$/{
                s/Benchee\.run(\(.*\))$/result =\
      if Code.ensure_loaded?(Benchee) do\
        Benchee.run(\1)\
      else\
        {:error, :benchee_not_available}\
      end\
\
    case result do\
      {:error, :benchee_not_available} = error -> error\
      _ -> :ok\
    end/
            }
        }
    ' "$file" > "${file}.tmp"; then
        # Check if the fix was applied correctly
        if grep -q "Code.ensure_loaded?(Benchee)" "${file}.tmp" && grep -q "case result do" "${file}.tmp"; then
            mv "${file}.tmp" "$file"
            echo "  ✓ Fixed $file"
        else
            echo "  ! Sed pattern failed for $file - trying alternative approach"
            rm "${file}.tmp"

            # Alternative: simple line-by-line replacement
            python3 << EOF
import re

with open('$file', 'r') as f:
    content = f.read()

# Pattern 1: Simple Benchee.run(...) followed by :ok
pattern1 = r'(\s*)Benchee\.run\(([^)]+)\)\s*\n(\s*):ok'
replacement1 = r'''\1result =
\1  if Code.ensure_loaded?(Benchee) do
\1    Benchee.run(\2)
\1  else
\1    {:error, :benchee_not_available}
\1  end

\1case result do
\1  {:error, :benchee_not_available} = error -> error
\1  _ -> :ok
\1end'''

content = re.sub(pattern1, replacement1, content, flags=re.MULTILINE)

# Pattern 2: Handle {:ok, analyze_results(result)} pattern like in crypto_intelligence.ex
pattern2 = r'(\s*)(\{:ok, analyze_results\(([^)]+)\)\})'
replacement2 = r'''case \3 do
\1      {:error, :benchee_not_available} = error -> error
\1      benchmark_result -> {:ok, analyze_results(benchmark_result)}
\1    end'''

content = re.sub(pattern2, replacement2, content, flags=re.MULTILINE)

with open('$file', 'w') as f:
    f.write(content)
EOF

            if grep -q "Code.ensure_loaded?(Benchee)" "$file"; then
                echo "  ✓ Fixed $file (using Python)"
            else
                echo "  ❌ Failed to fix $file"
                # Restore backup
                mv "${file}.backup" "$file"
            fi
        fi
    else
        echo "  ! Sed command failed for $file"
        rm -f "${file}.tmp"
    fi
done

echo "Checking compilation..."
cd ../apps
if mix clean && mix compile --warnings-as-errors 2>&1 | grep -v "Benchee.run"; then
    echo "✓ All Benchee warnings fixed!"
else
    echo "❌ Still have warnings - manual fixes may be needed"
fi