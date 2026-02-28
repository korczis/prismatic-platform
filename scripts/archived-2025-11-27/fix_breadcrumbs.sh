#!/bin/bash
set -Eeuo pipefail

# Script to comment out all auto_breadcrumb references

FILES=(
  "apps/prismatic_web/lib/prismatic_web/live/kernel_settings_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/labs/show_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/labs/new_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/labs/sessions_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/cognition_traits_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/societies/index_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/societies/investigation_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_market_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_operations_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_consolidation_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/dark_web_intelligence_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_channel_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/cognition_dashboard_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_adr_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/migration_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/agent_detail_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_cohort_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_risk_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/system_health_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_dashboard_enhanced_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/operations_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/cognition_entity_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_forecast_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/mcp_dashboard_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_ai_platform_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/blackboard_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/financial_intelligence_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_intelligence_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/adapter_management_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_dashboard_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_diagnostics_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/blackboard_frames_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/adapter_creation_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/cognition_modalities_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_metric_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/analytics_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/apps/show_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/apps/telemetry_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/apps/settings_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/kernel_diagnostics_enhanced_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/enterprise_dependencies_live.ex"
  "apps/prismatic_web/lib/prismatic_web/live/adapter_live.ex"
)

for file in "${FILES[@]}"; do
  if [ -f "$file" ]; then
    echo "Processing $file"
    # Replace <.auto_breadcrumb with <%!-- <.auto_breadcrumb
    # Replace trailing /> with /> --%>
    perl -i -pe 's|(<\.auto_breadcrumb[^/]*/>)|<%!-- $1 --%>|g' "$file"
  else
    echo "Warning: $file not found"
  fi
done

echo "Done! All auto_breadcrumb references commented out."
