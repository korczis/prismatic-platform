[38;2;248;248;242m# Test quantum applications startup[0m
[38;2;248;248;242mIO.puts("🚀 Testing Quantum Applications...")[0m

[38;2;248;248;242m# Check environment variables[0m
[38;2;248;248;242mIO.puts("Environment Variables:")[0m
[38;2;248;248;242mIO.puts("  QUANTUM_ENABLED: #{System.get_env("QUANTUM_ENABLED", "not set")}")[0m
[38;2;248;248;242mIO.puts("  PRISMATIC_QUANTUM_MODE: #{System.get_env("PRISMATIC_QUANTUM_MODE", "not set")}")[0m

[38;2;248;248;242m# Test loading quantum security module[0m
[38;2;248;248;242mcase Code.ensure_loaded(PrismaticQuantumSecurity) do[0m
[38;2;248;248;242m  {:module, _} -> IO.puts("✅ PrismaticQuantumSecurity module loaded successfully")[0m
[38;2;248;248;242m  {:error, reason} -> IO.puts("❌ PrismaticQuantumSecurity failed: #{inspect(reason)}")[0m
[38;2;248;248;242mend[0m

[38;2;248;248;242m# Test loading quantum consciousness module  [0m
[38;2;248;248;242mcase Code.ensure_loaded(PrismaticQuantumConsciousness) do[0m
[38;2;248;248;242m  {:module, _} -> IO.puts("✅ PrismaticQuantumConsciousness module loaded successfully")[0m
[38;2;248;248;242m  {:error, reason} -> IO.puts("❌ PrismaticQuantumConsciousness failed: #{inspect(reason)}")[0m
[38;2;248;248;242mend[0m

[38;2;248;248;242mIO.puts("🎯 Quantum test completed!")[0m
