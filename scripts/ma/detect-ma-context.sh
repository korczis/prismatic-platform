#!/usr/bin/env bash
set -euo pipefail
# M&A Context Detection Script
# ECHO SQUAD DEPLOYMENT - 2025-12-13

set -Eeuo pipefail

# Automatic M&A context detection with confidence scoring

detect_ma_keywords() {
  local context="$1"
  local confidence=0

  # Convert to lowercase for matching
  local normalized=$(echo "$context" | tr '[:upper:]' '[:lower:]')

  # Primary keywords (+40 points each)
  local primary_keywords=(
    "acquisition"
    "merger"
    "m&a"
    "m & a"
    "due diligence"
    "deal evaluation"
    "target company"
    "valuation"
    "strategic transaction"
  )

  for keyword in "${primary_keywords[@]}"; do
    if [[ "$normalized" =~ $keyword ]]; then
      confidence=$((confidence + 40))
    fi
  done

  # Secondary keywords (+20 points each)
  local secondary_keywords=(
    "synergy"
    "integration"
    "competitive bidding"
    "strategic rationale"
    "earnout"
    "post-merger"
    "post merger"
    "acquirer"
    "target analysis"
  )

  for keyword in "${secondary_keywords[@]}"; do
    if [[ "$normalized" =~ $keyword ]]; then
      confidence=$((confidence + 20))
    fi
  done

  # Tertiary keywords (+10 points each)
  local tertiary_keywords=(
    "acquiree"
    "deal structure"
    "integration planning"
    "change management"
    "cultural fit"
    "synergy realization"
    "deal negotiation"
  )

  for keyword in "${tertiary_keywords[@]}"; do
    if [[ "$normalized" =~ $keyword ]]; then
      confidence=$((confidence + 10))
    fi
  done

  # Cap at 100
  if [[ $confidence -gt 100 ]]; then
    confidence=100
  fi

  # Determine detection status
  local status="NO_MA"
  local level="NONE"

  if [[ $confidence -ge 80 ]]; then
    status="MA_DETECTED"
    level="MANDATORY"
  elif [[ $confidence -ge 70 ]]; then
    status="MA_DETECTED"
    level="HIGH"
  elif [[ $confidence -ge 50 ]]; then
    status="MA_DETECTED"
    level="MEDIUM"
  elif [[ $confidence -ge 30 ]]; then
    status="MA_POTENTIAL"
    level="LOW"
  fi

  echo "{\"status\":\"$status\",\"level\":\"$level\",\"confidence\":$confidence}"

  # Return exit code based on detection
  if [[ $confidence -ge 50 ]]; then
    return 0  # M&A detected
  else
    return 1  # No M&A
  fi
}

# Main execution
if [[ $# -eq 0 ]]; then
  echo "Usage: $0 <context_text>"
  echo "Example: $0 'Evaluating TechCorp acquisition for AI capabilities'"
  exit 1
fi

context="$*"
detect_ma_keywords "$context"
exit_code=$?

exit $exit_code
