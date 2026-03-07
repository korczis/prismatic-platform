#!/bin/bash
set -euo pipefail
# GitLab CI Pipeline Status Checker
# Uses GitLab API to check pipeline status and ensure CI passes

set -Eeuo pipefail

export GL_PAT="***REMOVED***m286MQp1Omo5MXYK.01.101g1wfz7"

echo "🔍 Checking GitLab CI Pipeline Status..."
echo ""

# Get project ID
PROJECT_ID=$(curl -s --header "PRIVATE-TOKEN: $GL_PAT" \
  "https://gitlab.com/api/v4/projects/korczis%2Fprismatic-platform" | \
  jq -r '.id')

echo "📦 Project ID: $PROJECT_ID"
echo ""

# Get recent pipelines
echo "📊 Recent Pipelines (last 5):"
echo "─────────────────────────────────────────────────────────────"
curl -s --header "PRIVATE-TOKEN: $GL_PAT" \
  "https://gitlab.com/api/v4/projects/$PROJECT_ID/pipelines?per_page=5" | \
  jq -r '.[] | "ID: \(.id) | Status: \(.status) | Branch: \(.ref) | Created: \(.created_at)"'
echo ""

# Get latest pipeline on main
echo "🎯 Latest Pipeline on 'main' branch:"
echo "─────────────────────────────────────────────────────────────"
LATEST_MAIN_PIPELINE=$(curl -s --header "PRIVATE-TOKEN: $GL_PAT" \
  "https://gitlab.com/api/v4/projects/$PROJECT_ID/pipelines?ref=main&per_page=1")

PIPELINE_ID=$(echo "$LATEST_MAIN_PIPELINE" | jq -r '.[0].id')
PIPELINE_STATUS=$(echo "$LATEST_MAIN_PIPELINE" | jq -r '.[0].status')
PIPELINE_REF=$(echo "$LATEST_MAIN_PIPELINE" | jq -r '.[0].ref')
PIPELINE_SHA=$(echo "$LATEST_MAIN_PIPELINE" | jq -r '.[0].sha')

echo "Pipeline ID: $PIPELINE_ID"
echo "Status: $PIPELINE_STATUS"
echo "Branch: $PIPELINE_REF"
echo "Commit SHA: $PIPELINE_SHA"
echo ""

# Get pipeline jobs
echo "📋 Pipeline Jobs:"
echo "─────────────────────────────────────────────────────────────"
curl -s --header "PRIVATE-TOKEN: $GL_PAT" \
  "https://gitlab.com/api/v4/projects/$PROJECT_ID/pipelines/$PIPELINE_ID/jobs" | \
  jq -r '.[] | "[\(.status)] \(.name) (stage: \(.stage))"'
echo ""

# Check if pipeline passed
if [ "$PIPELINE_STATUS" = "success" ]; then
  echo "✅ GitLab CI Pipeline PASSED"
  exit 0
elif [ "$PIPELINE_STATUS" = "failed" ]; then
  echo "❌ GitLab CI Pipeline FAILED"
  echo ""
  echo "Failed jobs:"
  curl -s --header "PRIVATE-TOKEN: $GL_PAT" \
    "https://gitlab.com/api/v4/projects/$PROJECT_ID/pipelines/$PIPELINE_ID/jobs" | \
    jq -r '.[] | select(.status == "failed") | "- \(.name) (stage: \(.stage))"'
  exit 1
elif [ "$PIPELINE_STATUS" = "running" ] || [ "$PIPELINE_STATUS" = "pending" ]; then
  echo "⏳ GitLab CI Pipeline is still running/pending"
  exit 0
else
  echo "⚠️  GitLab CI Pipeline status: $PIPELINE_STATUS"
  exit 0
fi
