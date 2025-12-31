#!/bin/bash
# Quick fix for unused variable warnings
# Adds underscore prefix to unused parameters

echo "Fixing unused variable warnings..."

# Fix metadata unused in PlatformIntelligence
sed -i '' 's/content, metadata)/content, _metadata)/' lib/sparkline/intelligence/platform_intelligence.ex

# Fix optimal_times unused
sed -i '' 's/platform, optimal_times)/platform, _optimal_times)/' lib/sparkline/intelligence/platform_intelligence.ex

# Fix content unused in calculate_adaptation_effort
sed -i '' 's/calculate_adaptation_effort(content, insight)/calculate_adaptation_effort(_content, insight)/' lib/sparkline/intelligence/platform_intelligence.ex

# Fix platform_insights unused
sed -i '' 's/generate_repurposing_strategy(platform_insights)/generate_repurposing_strategy(_platform_insights)/' lib/sparkline/intelligence/platform_intelligence.ex

# Fix opportunities unused
sed -i '' 's/generate_long_term_strategies(opportunities, metadata)/generate_long_term_strategies(_opportunities, metadata)/' lib/sparkline/intelligence/platform_intelligence.ex

# Fix content unused in infer_lifestyle
sed -i '' 's/infer_lifestyle(platform, content)/infer_lifestyle(platform, _content)/' lib/sparkline/intelligence/platform_intelligence.ex

# Fix CrossPlatformStrategy warnings
sed -i '' 's/get_optimal_window(platform, audience_data)/get_optimal_window(platform, _audience_data)/' lib/sparkline/intelligence/cross_platform_strategy.ex
sed -i '' 's/calculate_saturation(platform, competitors)/calculate_saturation(_platform, competitors)/' lib/sparkline/intelligence/cross_platform_strategy.ex
sed -i '' 's/calculate_posting_time(platform, index, start_date, timezone)/calculate_posting_time(platform, index, start_date, _timezone)/' lib/sparkline/intelligence/cross_platform_strategy.ex
sed -i '' 's/assess_complexity(platforms, time_investment)/assess_complexity(_platforms, time_investment)/' lib/sparkline/intelligence/cross_platform_strategy.ex
sed -i '' 's/generate_immediate_actions(schedule)/generate_immediate_actions(_schedule)/' lib/sparkline/intelligence/cross_platform_strategy.ex
sed -i '' 's/generate_production_plan(adaptations, resources)/generate_production_plan(adaptations, _resources)/' lib/sparkline/intelligence/cross_platform_strategy.ex

echo "Fixed unused variable warnings in:"
echo "  - lib/sparkline/intelligence/platform_intelligence.ex"
echo "  - lib/sparkline/intelligence/cross_platform_strategy.ex"

echo ""
echo "Running compilation check..."
mix compile --warnings-as-errors 2>&1 | grep -E "warning:" | wc -l
echo "warnings remaining"