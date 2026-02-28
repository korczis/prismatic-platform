#!/bin/bash

echo "Testing HOPAX Commercial Register extraction on production..."
fly ssh console --app prismatic-prod -C 'bin/prismatic_platform eval "
IO.puts(\"Testing Commercial Register ICO resolution for HOPAX...\")
result = PrismaticOsintSources.Adapters.Czech.CommercialRegister.get_details(\"60779713\")
case result do
  {:ok, data} ->
    other_facts = Map.get(data, :other_facts, \"NO OTHER_FACTS\")
    IO.puts(\"\\n=== HOPAX OTHER FACTS ===\")
    IO.puts(other_facts)
    IO.puts(\"\\n=== Court Ruling Check ===\")
    has_court_ruling = String.contains?(other_facts, \"rozsudku\") or String.contains?(other_facts, \"trest\")
    IO.puts(\"Has court ruling: #{has_court_ruling}\")
  other ->
    IO.inspect(other, label: \"Error\")
end
"'