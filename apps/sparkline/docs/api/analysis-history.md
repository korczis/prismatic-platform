# Analysis History API

## Overview

The Analysis History API provides endpoints for retrieving and managing the history of content analyses performed through the Sparkline API. Each workspace maintains its own analysis history with automatic retention management.

## Features

- **Automatic Persistence**: All successful analyses are automatically saved to the database
- **Retention Management**: Only the 10 most recent analyses are kept per workspace (older ones are automatically deleted)
- **Workspace Isolation**: Each workspace can only access its own analysis history
- **Efficient Retrieval**: Optimized queries for fast history retrieval

## Endpoints

### GET /api/sparkline/v1/history

Retrieves the most recent successful analyses for the authenticated workspace.

#### Parameters

| Parameter | Type | Description | Default | Max |
|-----------|------|-------------|---------|-----|
| `limit` | integer | Number of analyses to return | 10 | 100 |

#### Response

```json
{
  "data": [
    {
      "id": "550e8400-e29b-41d4-a716-446655440000",
      "input_type": "text",
      "input_content": "Just launched our new AI-powered content...",
      "platform": "linkedin",
      "confidence_score": 0.87,
      "result_summary": "Post, score: 87%, confidence: 87%",
      "processing_time_ms": 1234,
      "created_at": "2025-01-06T12:00:00Z"
    }
  ],
  "meta": {
    "count": 1,
    "limit": 10
  }
}
```

### DELETE /api/sparkline/v1/history/:id

Deletes a specific analysis from the history. Only analyses belonging to the authenticated workspace can be deleted.

#### Parameters

| Parameter | Type | Description |
|-----------|------|-------------|
| `id` | UUID | Analysis ID to delete |

#### Response

- **204 No Content**: Analysis successfully deleted
- **404 Not Found**: Analysis not found or doesn't belong to workspace

## Authentication

All history endpoints require API key authentication:

```bash
curl -H "Authorization: Bearer YOUR_API_KEY" \
  https://api.sparkline.com/api/sparkline/v1/history
```

## Implementation Details

### Database Schema

The `analyses` table stores all analysis records with the following key fields:
- `workspace_id`: Links analysis to workspace
- `status`: Must be "completed" to appear in history
- `input_type`: Type of content analyzed (text/image/combined)
- `confidence_score`: Analysis confidence (0.0-1.0)
- `result_summary`: Brief summary of results
- `processing_time_ms`: Time taken for analysis

### Retention Policy

When a new analysis is created:
1. Analysis is saved to the database
2. Background task checks if workspace has >10 analyses
3. If yes, oldest analyses are deleted to maintain limit of 10

This happens automatically and transparently to maintain optimal database performance.

### Query Optimization

The history query is optimized with:
- Composite index on `(workspace_id, status, archived_at, inserted_at)`
- Limited field selection to reduce data transfer
- Efficient subquery for retention management

## Usage Examples

### Retrieve Recent Analyses

```bash
# Get default 10 most recent
curl -H "Authorization: Bearer YOUR_API_KEY" \
  https://api.sparkline.com/api/sparkline/v1/history

# Get specific number (e.g., 5)
curl -H "Authorization: Bearer YOUR_API_KEY" \
  "https://api.sparkline.com/api/sparkline/v1/history?limit=5"
```

### Delete an Analysis

```bash
curl -X DELETE \
  -H "Authorization: Bearer YOUR_API_KEY" \
  https://api.sparkline.com/api/sparkline/v1/history/550e8400-e29b-41d4-a716-446655440000
```

## Error Handling

Common error responses:

- **401 Unauthorized**: Missing or invalid API key
- **404 Not Found**: Analysis not found or doesn't belong to workspace
- **500 Internal Server Error**: Database error (rare)

## Notes

- The `input_content` field is truncated to 200 characters in the response
- Only analyses with `status = "completed"` appear in history
- Analyses are ordered by creation date (newest first)
- The platform field is extracted from analysis metadata

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
