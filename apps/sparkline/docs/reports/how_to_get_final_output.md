# How to Get Final Analysis Output from Sparkline API

## Quick Start (Copy & Paste Commands)

This guide provides simple commands to get analysis results from the Sparkline API without any technical setup. Just copy, paste, and run!

## Prerequisites

You need:
1. A terminal (Mac Terminal, Windows PowerShell, or Linux Terminal)
2. Your Sparkline account email and password
3. The text you want to analyze

## Step-by-Step Instructions

### 1. Navigate to the Sparkline directory

Open your terminal and navigate to the sparkline folder:

```bash
cd ~/dev/prismatic-platform/sparkline
```

### 2. Run the Script

Choose your environment and copy the appropriate command:

#### For PRODUCTION (sparkline.fly.dev)

```bash
BASE_URL=https://sparkline.fly.dev \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT="The content you want to analyze goes here" \
./scripts/fetch_analysis_output.sh
```

#### For STAGING (api.viral.expert)

```bash
BASE_URL=https://api.viral.expert \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT="The content you want to analyze goes here" \
./scripts/fetch_analysis_output.sh
```

### 3. Wait for Results

The script will:
1. ✅ Log you in automatically
2. ✅ Create the analysis
3. ✅ Poll for completion (usually takes 8-15 seconds)
4. ✅ Save the final result to the `out/` folder

You'll see progress updates like:
```
🏹 ARCHER SUPREME - Final Analysis Output Automation
============================================================================
⏳ Logging in...
✅ Logged in successfully
⏳ Creating analysis...
✅ Analysis created
⏳ Polling for analysis completion...
✅ Analysis completed!
```

### 4. Find Your Results

After completion, you'll find your files in the `out/` folder:

- **`out/prod_final.json`** - The FINAL RESULT for production (send this to your team!)
- **`out/staging_final.json`** - The FINAL RESULT for staging
- **`out/prod_TIMESTAMP_final.json`** - Timestamped version for record keeping
- Additional debug files (login, create, poll responses)

## Advanced Options

### Analyze with an Image

To include an image in your analysis:

```bash
BASE_URL=https://sparkline.fly.dev \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT="Check out this amazing product launch!" \
IMAGE_URL="https://example.com/your-image.jpg" \
./scripts/fetch_analysis_output.sh
```

### Specify a Platform

To analyze for a specific social platform (default is Twitter):

```bash
BASE_URL=https://sparkline.fly.dev \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT="Your content here" \
PLATFORM="linkedin" \
./scripts/fetch_analysis_output.sh
```

Available platforms: `twitter`, `linkedin`, `facebook`, `instagram`, `tiktok`, `youtube`, `reddit`

### Enable LLM Interpretation

For AI-powered natural language explanations (adds 2-5 seconds):

```bash
BASE_URL=https://sparkline.fly.dev \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT="Your content here" \
INTERPRET=true \
./scripts/fetch_analysis_output.sh
```

## Handling Special Characters in Text

### TEXT with Quotes and Newlines

The script safely handles all special characters including quotes, newlines, and JSON. You do NOT need to escape anything:

```bash
BASE_URL=https://sparkline.fly.dev \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT='This text has "quotes" and even
multiple lines
with special chars like $VAR and `backticks`' \
./scripts/fetch_analysis_output.sh
```

### Loading Text from a File

For complex content with lots of formatting, you can load from a file instead:

```bash
# First, create your content file
cat > my_content.txt << 'EOF'
This is my complex content with "quotes"
Multiple lines
Special characters: $VAR, `code`, \backslash\
Even JSON: {"key": "value"}
EOF

# Then use TEXT_FILE instead of TEXT
BASE_URL=https://sparkline.fly.dev \
EMAIL="your-email@example.com" \
PASSWORD="your-password" \
TEXT_FILE="my_content.txt" \
./scripts/fetch_analysis_output.sh
```

The `TEXT_FILE` option is perfect for:
- Long-form content with complex formatting
- Content copied from other sources
- Templates with special characters
- Avoiding shell escaping issues entirely

## Complete Examples

### Example 1: Simple Twitter Analysis (Production)

```bash
BASE_URL=https://sparkline.fly.dev \
EMAIL="john@company.com" \
PASSWORD="SecurePass123!" \
TEXT="🚀 Just launched our new AI-powered analytics platform! This changes everything for content creators. #AI #Analytics #Launch" \
./scripts/fetch_analysis_output.sh
```

### Example 2: LinkedIn Post with Image (Staging)

```bash
BASE_URL=https://api.viral.expert \
EMAIL="sarah@startup.com" \
PASSWORD="MyPassword456!" \
TEXT="Excited to announce our Series A funding! We're building the future of content optimization." \
IMAGE_URL="https://res.cloudinary.com/demo/image/upload/team_celebration.jpg" \
PLATFORM="linkedin" \
./scripts/fetch_analysis_output.sh
```

### Example 3: Quick Test (Local Development)

```bash
BASE_URL=http://localhost:4000 \
EMAIL="test@example.com" \
PASSWORD="testpass" \
TEXT="Test post for development" \
./scripts/fetch_analysis_output.sh
```

## Understanding the Output

The final JSON file contains comprehensive analysis including:

- **Virality Score**: Likelihood of content going viral (0-100)
- **Platform Recommendations**: Optimized suggestions for each platform
- **Audience Resonance**: How different audience segments will react
- **Confidence Levels**: Statistical confidence in the predictions
- **Improvement Suggestions**: Specific ways to enhance the content

### Sample Output Structure

```json
{
  "meta": {
    "id": "550e8400-e29b-41d4-a716-446655440000",
    "permalink": "https://sparkline.fly.dev/a/abc123",
    "created_at": "2025-01-16T12:00:00Z"
  },
  "analysis": {
    "virality_score": {
      "total": 76.5,
      "breakdown": {...}
    },
    "platforms": {
      "twitter": {...},
      "linkedin": {...}
    },
    "confidence": {
      "overall": 0.89
    }
  }
}
```

## Troubleshooting

### "Permission Denied" Error

If you get a permission error, make the script executable:

```bash
chmod +x scripts/fetch_analysis_output.sh
```

### "Command Not Found: jq"

The script requires `jq` for JSON processing. Install it:

- **Mac**: `brew install jq`
- **Ubuntu/Debian**: `sudo apt-get install jq`
- **Windows**: Download from https://stedolan.github.io/jq/download/

### "Login Failed"

Double-check your email and password. Make sure you're using the correct environment URL.

### "Analysis Still Pending"

If the analysis takes longer than 60 seconds, it might be processing a complex request. Wait a minute and run the script again - it will create a new analysis.

## What to Send to Your Team

After running the script successfully, send these files to your team:

1. **Primary Result**: `out/prod_final.json` (or `out/staging_final.json` for staging)
2. **Backup**: The timestamped version for record keeping
3. **Permalink**: The URL from the output for web viewing

## Security Notes

- Your password is only used for authentication and is not stored
- The JWT token expires after 15 minutes for security
- All responses are saved locally in the `out/` folder
- Never commit files from the `out/` folder to git (they contain sensitive data)

## Need Help?

If you encounter issues:

1. Check that you're in the correct directory (`~/dev/prismatic-platform/sparkline`)
2. Verify your credentials are correct
3. Ensure you have internet connectivity
4. Try the staging environment if production is having issues
5. Contact the development team with the error message and the files in the `out/` folder

---

**Mission: Get Final Analysis Output** ✅ **Status: COMPLETE**

This script eliminates all manual steps. Just set your credentials, run the command, and get your JSON results!

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
