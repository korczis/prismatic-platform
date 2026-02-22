# Sparkline Staging Smoke Test - User Guide

## Quick Start

The smoke test allows you to quickly test Sparkline's viral potential analysis on staging environment.

### Basic Usage

```bash
# Test with a simple text
./scripts/smoke.sh "Check out our new AI-powered platform launch!" > analysis.json

# View the JSON result
cat analysis.json | jq '.'

# Or get the JSON with a summary
./scripts/smoke.sh "Check out our new AI-powered platform launch!" --summary
```

## What It Does

1. **Authenticates** with the staging environment using saved credentials
2. **Sends your text** for viral potential analysis
3. **Returns full JSON response** with analysis results
4. **Saves results** to timestamped files for history

## Output Locations

Every test run saves results in multiple places:

- **`scripts/_smoke_runs/<timestamp>__<slug>.json`** - Timestamped archive
- **`scripts/_smoke_runs/_last.json`** - Always the latest result
- **`_last_engine_response.json`** - Legacy location (root folder)
- **`stdout`** - Pure JSON output (can be piped or redirected)

## Command Options

```bash
./scripts/smoke.sh "your text here" [options]

Options:
  --image-url URL      # Custom image URL (default: sample image)
  --platform PLATFORM  # Platform: linkedin, twitter, etc (default: linkedin)
  --title TITLE        # Analysis title (default: Product Launch Post Analysis)
  --campaign CAMPAIGN  # Campaign name (default: Q1-2025-Launch)
  --summary           # Show human-readable summary after JSON output
```

## Examples

### 1. Basic Analysis (Pure JSON Output)

```bash
./scripts/smoke.sh "Amazing product launch today!"
```
Output: Full JSON to stdout (can be piped to other tools)

### 2. Save to Specific File

```bash
./scripts/smoke.sh "Amazing product launch today!" > my_analysis.json
```

### 3. With Summary Display

```bash
./scripts/smoke.sh "Amazing product launch today!" --summary
```
Output: JSON to stdout, then summary info to stderr

### 4. Custom Platform and Image

```bash
./scripts/smoke.sh "Check this out!" \
  --platform twitter \
  --image-url "https://example.com/image.jpg" \
  --summary
```

### 5. Pipeline to Another Tool

```bash
# Extract just the viral potential score
./scripts/smoke.sh "New feature announcement" | \
  jq '.analysis_traits.virality_scores.viral_potential'

# Check if viral potential was detected
./scripts/smoke.sh "Breaking news!" | \
  jq '.platform_intelligence.decision_gates_summary.viral_potential_detected'
```

## Understanding the Output

The JSON response contains:

- **`analysis_traits.virality_scores.viral_potential`** - Numerical score (0-100)
- **`platform_intelligence.decision_gates_summary.viral_potential_detected`** - true/false
- **`explanations.why`** - Text explanation of viral potential
- **`analysis.decision_label`** - Interpretation type
- **`meta.warnings`** - Any warnings or issues

## Viewing Results

### Latest Result

```bash
# View formatted
cat scripts/_smoke_runs/_last.json | jq '.'

# Get specific field
cat scripts/_smoke_runs/_last.json | jq '.analysis_traits.virality_scores.viral_potential'
```

### Browse History

```bash
# List all past runs
ls -la scripts/_smoke_runs/

# View a specific run
cat scripts/_smoke_runs/20260118_143022__check_out_our_new_ai.json | jq '.'
```

## Troubleshooting

### Error: "Credentials file not found"

The script expects credentials at:
```
/Users/linhnguyen/dev/prismatic-platform/sparkline/staging_login.rtf
```

This file should contain:
- Line 1: Email address
- Line 2: Password

### Error: "Missing required tools"

Install missing dependencies:
```bash
brew install jq      # JSON processor
brew install curl    # HTTP client
# textutil is included with macOS
```

### Error: "Failed to obtain JWT token"

1. Check credentials file exists and is readable
2. Verify email/password are correct
3. Ensure staging environment is accessible
4. Check network connectivity

### Error: "Invalid JSON response"

1. Check if the API endpoint is responding
2. Look at the saved response file for raw output
3. Verify network connectivity to staging

## Integration Examples

### With CI/CD

```bash
# In a CI pipeline
./scripts/smoke.sh "$TEST_CONTENT" || exit 1

# Check if viral potential exceeds threshold
SCORE=$(./scripts/smoke.sh "$CONTENT" | jq '.analysis_traits.virality_scores.viral_potential')
if [ $(echo "$SCORE > 75" | bc) -eq 1 ]; then
  echo "High viral potential detected!"
fi
```

### Batch Testing

```bash
# Test multiple texts
for text in "Launch day!" "New feature" "Breaking news"; do
  echo "Testing: $text"
  ./scripts/smoke.sh "$text" > "test_${text// /_}.json"
done
```

### Monitoring Script

```bash
#!/bin/bash
# Simple monitoring
while true; do
  ./scripts/smoke.sh "Test content" > /dev/null 2>&1
  if [ $? -eq 0 ]; then
    echo "$(date): API healthy"
  else
    echo "$(date): API issue detected"
  fi
  sleep 300  # Check every 5 minutes
done
```

## Best Practices

1. **Pure JSON by Default**: Script outputs only JSON to stdout for easy piping
2. **Use `--summary` for Debugging**: Add flag when you need human-readable output
3. **Check Exit Codes**: Script returns 0 on success, 1 on failure
4. **Timestamps in Filenames**: Automatic archival with sortable timestamps
5. **Keep Credentials Secure**: Never commit staging_login.rtf to git

## Advanced Usage

### Custom JSON Processing

```bash
# Create a report from multiple analyses
{
  echo "["
  ./scripts/smoke.sh "Text 1" | jq -c '.'
  echo ","
  ./scripts/smoke.sh "Text 2" | jq -c '.'
  echo "]"
} | jq '.'
```

### Comparison Testing

```bash
# Compare two different texts
TEXT1_SCORE=$(./scripts/smoke.sh "Professional announcement" | \
  jq '.analysis_traits.virality_scores.viral_potential')

TEXT2_SCORE=$(./scripts/smoke.sh "BREAKING: Amazing news!!!" | \
  jq '.analysis_traits.virality_scores.viral_potential')

echo "Text 1 Score: $TEXT1_SCORE"
echo "Text 2 Score: $TEXT2_SCORE"
```

## Support

For issues or questions:
1. Check this README first
2. Review error messages carefully (sent to stderr)
3. Check saved JSON files for full response details
4. Verify staging environment status

---

**Note**: This script is configured for staging environment only (`https://api.viral.expert`).
Never include passwords or JWT tokens in logs or reports.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
