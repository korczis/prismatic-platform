#!/usr/bin/env elixir

# ARCHER SUPREME PERFORMANCE: Validator Baseline Benchmark
#
# Standalone benchmark script that measures validator performance WITHOUT
# requiring full application startup. Focuses on pure validation logic.
#
# Usage:
#   cd apps/prismatic_web
#   mix run benchmark/validators_baseline.exs

alias PrismaticWeb.Security.DisclosureValidator
alias PrismaticWeb.Security.InvestigationValidator
alias PrismaticWeb.Security.OperationsValidator
alias PrismaticWeb.Security.SettingValidator

# Compile the validators
Code.require_file("../lib/prismatic_web/security/operations_validator.ex", __DIR__)
Code.require_file("../lib/prismatic_web/security/investigation_validator.ex", __DIR__)
Code.require_file("../lib/prismatic_web/security/disclosure_validator.ex", __DIR__)
Code.require_file("../lib/prismatic_web/security/setting_validator.ex", __DIR__)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("🏹 ARCHER SUPREME PERFORMANCE BASELINE - Validator Benchmarks")
IO.puts(String.duplicate("=", 80))
IO.puts("")

# Benchmark configuration - quick baseline
config = %{
  warmup: 1,
  time: 3,
  memory_time: 1,
  print: [
    benchmarking: true,
    fast_warning: false,
    configuration: false
  ]
}

# ============================================================================
# OPERATIONS VALIDATOR BENCHMARK
# ============================================================================
IO.puts("\n📊 OPERATIONS VALIDATOR - Baseline Performance")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "validate_status (valid)" => fn ->
      OperationsValidator.validate_status("running")
    end,
    "validate_status (invalid)" => fn ->
      OperationsValidator.validate_status("malicious_attack_vector")
    end,
    "validate_priority (valid)" => fn ->
      OperationsValidator.validate_priority("high")
    end,
    "validate_taxonomy (valid)" => fn ->
      OperationsValidator.validate_taxonomy("tactical")
    end,
    "validate_classification (valid)" => fn ->
      OperationsValidator.validate_classification("secret")
    end,
    "validate_tab (valid)" => fn ->
      OperationsValidator.validate_tab("overview")
    end,
    "validate_view_mode (valid)" => fn ->
      OperationsValidator.validate_view_mode("grid")
    end,
    "validate_role (valid)" => fn ->
      OperationsValidator.validate_role("operator")
    end,
    "validate_sort_order (valid)" => fn ->
      OperationsValidator.validate_sort_order("asc")
    end,
    "validate_status_with_fallback (valid)" => fn ->
      OperationsValidator.validate_status_with_fallback("running", :pending)
    end,
    "validate_status_with_fallback (invalid)" => fn ->
      OperationsValidator.validate_status_with_fallback("attack", :pending)
    end
  },
  config
)

# ============================================================================
# INVESTIGATION VALIDATOR BENCHMARK
# ============================================================================
IO.puts("\n📊 INVESTIGATION VALIDATOR - Baseline Performance")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "validate_category (valid)" => fn ->
      InvestigationValidator.validate_category("identity")
    end,
    "validate_category (invalid)" => fn ->
      InvestigationValidator.validate_category("malicious_category")
    end,
    "validate_risk_level (valid)" => fn ->
      InvestigationValidator.validate_risk_level("high")
    end,
    "validate_recommendation (valid)" => fn ->
      InvestigationValidator.validate_recommendation("go")
    end,
    "validate_status (valid)" => fn ->
      InvestigationValidator.validate_status("active")
    end,
    "validate_tab (valid)" => fn ->
      InvestigationValidator.validate_tab("legal")
    end,
    "validate_category_with_fallback (valid)" => fn ->
      InvestigationValidator.validate_category_with_fallback("identity", :overview)
    end,
    "validate_category_with_fallback (invalid)" => fn ->
      InvestigationValidator.validate_category_with_fallback("attack", :overview)
    end
  },
  config
)

# ============================================================================
# DISCLOSURE VALIDATOR BENCHMARK
# ============================================================================
IO.puts("\n📊 DISCLOSURE VALIDATOR - Baseline Performance")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "validate_decision (valid)" => fn ->
      DisclosureValidator.validate_decision("approve")
    end,
    "validate_decision (invalid)" => fn ->
      DisclosureValidator.validate_decision("malicious_decision")
    end,
    "validate_status (valid)" => fn ->
      DisclosureValidator.validate_status("draft")
    end,
    "validate_stage (valid)" => fn ->
      DisclosureValidator.validate_stage("review")
    end,
    "validate_channel (valid)" => fn ->
      DisclosureValidator.validate_channel("email")
    end,
    "validate_channels (list)" => fn ->
      DisclosureValidator.validate_channels(["email", "portal", "slack"])
    end,
    "validate_decision_with_fallback (valid)" => fn ->
      DisclosureValidator.validate_decision_with_fallback("approve", :reject)
    end,
    "validate_decision_with_fallback (invalid)" => fn ->
      DisclosureValidator.validate_decision_with_fallback("attack", :reject)
    end
  },
  config
)

# ============================================================================
# SETTING VALIDATOR BENCHMARK
# ============================================================================
IO.puts("\n📊 SETTING VALIDATOR - Baseline Performance")
IO.puts(String.duplicate("-", 80))

Benchee.run(
  %{
    "validate_section (valid)" => fn ->
      SettingValidator.validate_section("general")
    end,
    "validate_section (invalid)" => fn ->
      SettingValidator.validate_section("malicious_section")
    end,
    "validate_key (valid)" => fn ->
      SettingValidator.validate_key("general", "mode")
    end,
    "validate_key (invalid section)" => fn ->
      SettingValidator.validate_key("attack_section", "mode")
    end,
    "validate_key (invalid key)" => fn ->
      SettingValidator.validate_key("general", "malicious_key")
    end,
    "validate_setting (valid)" => fn ->
      SettingValidator.validate_setting("general", "mode")
    end,
    "validate_tab (valid)" => fn ->
      SettingValidator.validate_tab("monitoring")
    end,
    "validate_section_with_fallback (valid)" => fn ->
      SettingValidator.validate_section_with_fallback("general", :advanced)
    end,
    "validate_section_with_fallback (invalid)" => fn ->
      SettingValidator.validate_section_with_fallback("attack", :advanced)
    end,
    "validate_key_with_fallback (valid)" => fn ->
      SettingValidator.validate_key_with_fallback("general", "mode", :health_check_interval)
    end
  },
  config
)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("✅ ARCHER SUPREME BASELINE: COMPLETE")
IO.puts(String.duplicate("=", 80))
IO.puts("")
IO.puts("📊 BASELINE METRICS ESTABLISHED")
IO.puts("")
IO.puts("Next Steps:")
IO.puts("  1. Analyze bottlenecks in validation logic")
IO.puts("  2. Optimize string matching and list membership checks")
IO.puts("  3. Reduce telemetry overhead in hot paths")
IO.puts("  4. Implement compile-time optimizations")
IO.puts("  5. Re-run benchmarks to measure improvements")
IO.puts("")
