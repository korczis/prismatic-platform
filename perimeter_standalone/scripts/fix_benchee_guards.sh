#!/bin/bash
# Fix script to add Code.ensure_loaded? guards around Benchee.run calls

set -e

FILES=(
    "../apps/prismatic_api/benchmark/api_benchmark.ex"
    "../apps/prismatic_api/benchmark/discovery_benchmark.ex"
    "../apps/prismatic_mycelial_nx/lib/prismatic_mycelial_nx/benchmark/suite.ex"
    "../apps/prismatic_mycelial_nx/lib/prismatic_mycelial_nx/benchmark/pipeline_benchmark.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/social_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/core.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/domain_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/czech_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/ip_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/email_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/adapter_benchmarks.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/threat_intelligence.ex"
    "../apps/prismatic_osint_sources/lib/prismatic_osint_sources/benchmark/breach_intelligence.ex"
)

echo "Fixing ${#FILES[@]} benchmark files..."

for file in "${FILES[@]}"; do
    if [[ -f "$file" ]]; then
        echo "Processing: $file"

        # Check if file contains Benchee.run and is not already fixed
        if grep -q "Benchee\.run" "$file" && ! grep -q "Code.ensure_loaded?(Benchee)" "$file"; then
            # Create a backup
            cp "$file" "${file}.backup"

            # Use sed to transform the file
            # Find lines with "Benchee.run(" and replace the result assignment pattern
            sed -E '
                # Look for result = and Benchee.run pattern
                /result\s*=/{
                    # If next lines contain Benchee.run, start transformation
                    N
                    :loop
                    N
                    /Benchee\.run\(/!{
                        b loop
                    }
                    # Found Benchee.run, now capture the full call
                    :capture
                    /\)\s*$/{
                        # Complete Benchee.run call found, apply transformation
                        s/(\s*)result\s*=\s*\n(\s*)Benchee\.run\(/\1result =\n\2  if Code.ensure_loaded?(Benchee) do\n\2    Benchee.run(/
                        s/(\s*)\)\s*$/\1    )\n\1  else\n\1    {:error, :benchee_not_available}\n\1  end/
                        b end
                    }
                    N
                    b capture
                    :end
                }
                # Look for standalone {:ok, analyze_results(result)} pattern
                /\{:ok, analyze_results\(.*\)\}/{
                    s/\{:ok, analyze_results(\([^)]*\))\}/case result do\n      {:error, :benchee_not_available} = error -> error\n      benchmark_result -> {:ok, analyze_results(benchmark_result)}\n    end/
                }
            ' "$file" > "${file}.tmp"

            # If the sed transformation didn't work well, use a simpler approach
            if ! grep -q "Code.ensure_loaded?(Benchee)" "${file}.tmp"; then
                echo "  Sed approach failed, using manual fix for $file"
                rm "${file}.tmp"
                # We'll skip complex sed and use a more reliable approach per file
                echo "  Skipping automated fix for $file - needs manual review"
            else
                mv "${file}.tmp" "$file"
                echo "  ✓ Fixed $file"
            fi
        else
            echo "  - Already fixed or no Benchee.run found: $file"
        fi
    else
        echo "  ! File not found: $file"
    fi
done

echo "Benchmark fix script completed."