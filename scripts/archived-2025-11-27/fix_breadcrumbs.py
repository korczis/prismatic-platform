#!/usr/bin/env python3
import re
import sys
from pathlib import Path

# List of files
files = [
    "apps/prismatic_web/lib/prismatic_web/live/kernel_settings_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/labs/show_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/labs/new_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/labs/sessions_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/cognition_traits_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/societies/index_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/societies/investigation_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_market_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_operations_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_consolidation_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/dark_web_intelligence_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_channel_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/cognition_dashboard_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_adr_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/migration_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/agent_detail_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_cohort_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_risk_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/system_health_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_dashboard_enhanced_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/operations_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/cognition_entity_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_forecast_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/mcp_dashboard_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_ai_platform_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/blackboard_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/financial_intelligence_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_intelligence_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/adapter_management_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_dashboard_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_diagnostics_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/blackboard_frames_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/adapter_creation_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/cognition_modalities_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_revenue_metric_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/llm_hub_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/analytics_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/apps/show_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/apps/telemetry_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/apps/settings_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/kernel_diagnostics_enhanced_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/enterprise_dependencies_live.ex",
    "apps/prismatic_web/lib/prismatic_web/live/adapter_live.ex",
]

# Pattern to match auto_breadcrumb (single or multi-line)
pattern = re.compile(r'<\.auto_breadcrumb[\s\S]*?/?>', re.MULTILINE)

for file_path in files:
    path = Path(file_path)
    if not path.exists():
        print(f"Warning: {file_path} not found")
        continue

    print(f"Processing {file_path}")
    content = path.read_text()

    # Replace all auto_breadcrumb with commented version
    def replace_func(match):
        return f"<%!-- {match.group(0)} --%>"

    new_content = pattern.sub(replace_func, content)

    if new_content != content:
        path.write_text(new_content)
        print(f"  ✓ Updated")
    else:
        print(f"  - No changes")

print("Done!")
