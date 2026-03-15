[38;2;248;248;242mIO.puts("🚀 QUANTUM APPLICATIONS STATUS CHECK")[0m
[38;2;248;248;242mIO.puts("=====================================")[0m

[38;2;248;248;242m# Test quantum security module loading[0m
[38;2;248;248;242mcase Code.ensure_loaded(PrismaticQuantumSecurity) do[0m
[38;2;248;248;242m  {:module, _} -> [0m
[38;2;248;248;242m    IO.puts("✅ PrismaticQuantumSecurity: LOADED")[0m
[38;2;248;248;242m  {:error, reason} -> [0m
[38;2;248;248;242m    IO.puts("❌ PrismaticQuantumSecurity: ERROR - #{reason}")[0m
[38;2;248;248;242mend[0m

[38;2;248;248;242m# Test quantum consciousness module loading[0m
[38;2;248;248;242mcase Code.ensure_loaded(PrismaticQuantumConsciousness) do[0m
[38;2;248;248;242m  {:module, _} -> [0m
[38;2;248;248;242m    IO.puts("✅ PrismaticQuantumConsciousness: LOADED")[0m
[38;2;248;248;242m  {:error, reason} -> [0m
[38;2;248;248;242m    IO.puts("❌ PrismaticQuantumConsciousness: ERROR - #{reason}")[0m
[38;2;248;248;242mend[0m

[38;2;248;248;242m# Get quantum security status[0m
[38;2;248;248;242mtry do[0m
[38;2;248;248;242m  case Code.ensure_loaded(PrismaticQuantumSecurity.Application) do[0m
[38;2;248;248;242m    {:module, mod} -> [0m
[38;2;248;248;242m      mode = apply(mod, :compilation_mode, [])[0m
[38;2;248;248;242m      enabled = apply(mod, :quantum_enabled?, [])[0m
[38;2;248;248;242m      IO.puts("📊 Quantum Security: mode=#{mode}, enabled=#{enabled}")[0m
[38;2;248;248;242m    _ -> [0m
[38;2;248;248;242m      IO.puts("⚠️ Quantum Security Application: NOT AVAILABLE")[0m
[38;2;248;248;242m  end[0m
[38;2;248;248;242mrescue[0m
[38;2;248;248;242m  e -> IO.puts("❌ Quantum Security Status: ERROR - #{Exception.message(e)}")[0m
[38;2;248;248;242mend[0m

[38;2;248;248;242m# Get quantum consciousness status[0m
[38;2;248;248;242mtry do[0m
[38;2;248;248;242m  status = PrismaticQuantumConsciousness.status()[0m
[38;2;248;248;242m  IO.puts("📊 Quantum Consciousness: generation=#{status.generation}")[0m
[38;2;248;248;242m  IO.puts("📊 Environment: quantum_mode=#{status.environment.quantum_mode}")[0m
[38;2;248;248;242mrescue[0m
[38;2;248;248;242m  e -> IO.puts("❌ Quantum Consciousness Status: ERROR - #{Exception.message(e)}")[0m
[38;2;248;248;242mend[0m

[38;2;248;248;242mIO.puts("=====================================")[0m
[38;2;248;248;242mIO.puts("🎯 QUANTUM TEST COMPLETE")[0m
