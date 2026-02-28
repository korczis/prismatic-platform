# ChatGPT Project Sync - Setup Guide

Complete guide for setting up automatic ChatGPT synchronization on merge to main.

## Quick Start

### 1. Set Environment Variables

```bash
# Required
export OPENAI_API_KEY="sk-..."

# Optional - for notifications
export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/..."

# Optional - for S3 backup
export AWS_S3_BUCKET="your-bucket-name"
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
```

### 2. Test Locally

```bash
# Run sync
./scripts/chatgpt-project-sync.sh --dry-run --verbose

# Or via mix
mix chatgpt.sync --dry-run
```

### 3. Configure GitLab CI/CD

Add variables in GitLab:
1. Go to Settings > CI/CD > Variables
2. Add each variable:

| Variable | Value | Masked | Protected |
|----------|-------|--------|-----------|
| `OPENAI_API_KEY` | `sk-...` | Yes | Yes |
| `PRISMATIC_ASSISTANT_ID` | (optional) | No | Yes |
| `SLACK_WEBHOOK_URL` | `https://...` | Yes | No |
| `AWS_S3_BUCKET` | `bucket-name` | No | Yes |
| `AWS_ACCESS_KEY_ID` | `AKIA...` | Yes | Yes |
| `AWS_SECRET_ACCESS_KEY` | `...` | Yes | Yes |

### 4. Verify CI Integration

The sync job runs automatically on:
- Every merge to main
- Scheduled pipelines (nightly)
- Manual trigger via GitLab UI

## Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    Merge to Main Branch                         │
└─────────────────────────────┬───────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    GitLab CI Pipeline                           │
│                   chatgpt:sync:main job                         │
└─────────────────────────────┬───────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│                    pack-sources.sh                              │
│              Creates optimized source archive                   │
└─────────────────────────────┬───────────────────────────────────┘
                              │
                              ▼
┌─────────────────────────────────────────────────────────────────┐
│               chatgpt-project-sync.sh                           │
│                                                                 │
│  ┌─────────────────┐  ┌─────────────────┐  ┌─────────────────┐ │
│  │ Assistants API  │  │   S3 Backup     │  │  Notifications  │ │
│  │   (Primary)     │  │   (Secondary)   │  │     (Slack)     │ │
│  └────────┬────────┘  └────────┬────────┘  └────────┬────────┘ │
│           │                    │                    │          │
│           ▼                    ▼                    ▼          │
│     ┌──────────┐         ┌──────────┐         ┌──────────┐    │
│     │ OpenAI   │         │   AWS    │         │  Slack   │    │
│     │ Platform │         │   S3     │         │ Webhook  │    │
│     └──────────┘         └──────────┘         └──────────┘    │
└─────────────────────────────────────────────────────────────────┘
```

## Sync Methods

### 1. OpenAI Assistants API (Primary)

Creates or updates an OpenAI Assistant with the project archive.

**Pros:**
- Fully automated, no manual steps
- API accessible via Assistants Playground or SDK
- File search and code interpreter enabled
- Automatic file versioning

**Cons:**
- Uses OpenAI API credits
- Not visible in ChatGPT Projects UI (different feature)

**Output:**
- Assistant ID saved to `.chatgpt-assistant-id`
- Can query via: `openai.beta.assistants.retrieve("asst_...")`

### 2. S3 Backup (Secondary)

Uploads archive to S3 for backup and manual retrieval.

**Pros:**
- Persistent storage
- Can be manually uploaded to ChatGPT Projects
- Presigned URL for easy sharing
- Versioned storage

**Cons:**
- Requires AWS account
- Manual step to upload to ChatGPT Projects

**Output:**
- Presigned URL saved to `.chatgpt-s3-url`
- URL valid for 7 days

## Commands

### Mix Tasks

```bash
# Sync to ChatGPT ecosystem
mix chatgpt.sync
mix chatgpt.sync --method all --notify

# Check sync status
mix chatgpt.status
mix chatgpt.status --history
mix chatgpt.status --json
```

### Shell Scripts

```bash
# Full sync with all methods
./scripts/chatgpt-project-sync.sh --method all --notify

# Dry run
./scripts/chatgpt-project-sync.sh --dry-run --verbose

# Use existing archive
./scripts/chatgpt-project-sync.sh --archive existing.zip
```

### Slash Commands

```bash
# Via Claude Code
/chatgpt-sync
/chatgpt-sync --method all --notify
```

## Monitoring

### Sync Metrics

Metrics recorded to `.claude/metrics/chatgpt-sync.jsonl`:

```json
{
  "timestamp": "2026-01-21T14:30:00Z",
  "method": "assistants",
  "archive": "prismatic-platform-full-20260121.zip",
  "assistant_id": "asst_abc123",
  "commit": "abc1234",
  "branch": "main"
}
```

### Check Status

```bash
# CLI
mix chatgpt.status

# JSON output
mix chatgpt.status --json
```

### GitLab Artifacts

Sync artifacts saved for 30 days:
- `*.zip` - Source archive
- `*.manifest.json` - Archive manifest
- `.chatgpt-assistant-id` - Assistant ID
- `.chatgpt-s3-url` - S3 presigned URL
- `chatgpt-sync-report.json` - Sync report

## Troubleshooting

### "OPENAI_API_KEY not set"

```bash
# Check if set
echo $OPENAI_API_KEY

# Set it
export OPENAI_API_KEY="sk-..."
```

### "File upload failed"

1. Check file size < 512MB
2. Verify API key permissions
3. Check OpenAI API status: https://status.openai.com

### "Assistant update failed"

1. Verify assistant ID: `cat .chatgpt-assistant-id`
2. Check assistant exists via API
3. Verify API key has `assistants:write` permission

### CI Job Fails

1. Check GitLab CI/CD variables are set
2. Check job logs for specific error
3. Try manual trigger to reproduce

## Security

### API Key Protection

- Store in GitLab CI/CD variables with **Masked** option
- Use **Protected** option for production keys
- Never commit API keys to repository

### S3 Security

- Use IAM role with minimal permissions
- Enable S3 bucket versioning
- Set appropriate bucket policy

## Customization

### Custom Project Name

```bash
./scripts/chatgpt-project-sync.sh --project-name "my-custom-project"
```

### Update Specific Assistant

```bash
export PRISMATIC_ASSISTANT_ID="asst_abc123"
./scripts/chatgpt-project-sync.sh
```

### Custom Archive

```bash
# Create custom archive
./scripts/pack-sources.sh --fast --output-dir /tmp

# Use it for sync
./scripts/chatgpt-project-sync.sh --archive /tmp/prismatic-platform-fast-*.zip
```

## Integration with Other Tools

### Slack Notifications

Set `SLACK_WEBHOOK_URL` for automatic notifications on sync completion.

### GitLab MR Comments

Automatic comment added to merge requests when sync completes.

### Metrics Dashboard

View sync history via `mix chatgpt.status --history`.

## Related Documentation

- [pack-sources.sh](../../scripts/pack-sources.sh) - Archive creation
- [chatgpt-project-sync.sh](../../scripts/chatgpt-project-sync.sh) - Sync script
- [.gitlab-ci/chatgpt-sync.yml](../../.gitlab-ci/chatgpt-sync.yml) - CI configuration
- [AIAD Command](../../.aiad/commands/chatgpt-sync.cmd.md) - Command specification

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
