#!/bin/bash

# Remove unused function warnings by commenting them out temporarily

echo "Cleaning unused functions in core_engine.ex..."

# Comment out all unused functions
cat > /tmp/unused_functions.txt << 'EOF'
score_for_platform
suggest_platform_edits
score_feature_richness
score_engagement_potential
score_content_structure
rate_signals
rate_signal_strength
identify_uncertainty_sources
generate_cross_posting_strategy
determine_optimal_sequence
detect_pattern_clarity
calculate_model_confidence
calculate_feature_completeness
calculate_content_confidence
EOF

# For each unused function, add a comment
for func in $(cat /tmp/unused_functions.txt); do
  echo "Commenting out: $func"
  sed -i '' "/defp ${func}(/,/^  end$/s/^/  # /" lib/sparkline/analysis/core_engine.ex 2>/dev/null || true
done

echo "Done!"