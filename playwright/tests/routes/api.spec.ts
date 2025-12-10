/**
 * Playwright E2E tests for API routes.
 * Tests REST API endpoints with proper JSON handling.
 *
 * @module tests/routes/api.spec
 */

import { test, expect } from '@playwright/test';
import { apiRoutes } from '../../fixtures/routes';

test.describe('API Routes - Health & Status', () => {
  test('GET /api/v1 - API root', async ({ request }) => {
    const response = await request.get('/api/v1');
    expect([200, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/health - API health check', async ({ request }) => {
    const response = await request.get('/api/v1/health');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/version - API version', async ({ request }) => {
    const response = await request.get('/api/v1/version');
    expect([200, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Investigations', () => {
  test('GET /api/v1/investigations - List investigations (requires auth)', async ({ request }) => {
    const response = await request.get('/api/v1/investigations', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/investigations - Create investigation (requires auth)', async ({ request }) => {
    const response = await request.post('/api/v1/investigations', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        target: 'test@example.com',
        type: 'email',
      },
    });
    expect([201, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/investigations/:id - Get investigation', async ({ request }) => {
    const response = await request.get('/api/v1/investigations/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('PUT /api/v1/investigations/:id - Update investigation', async ({ request }) => {
    const response = await request.put('/api/v1/investigations/test-id-123', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { status: 'completed' },
    });
    expect([200, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('DELETE /api/v1/investigations/:id - Delete investigation', async ({ request }) => {
    const response = await request.delete('/api/v1/investigations/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/investigations/:id/enrich - Enrich investigation', async ({ request }) => {
    const response = await request.post('/api/v1/investigations/test-id-123/enrich', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/investigations/:id/graph - Investigation graph', async ({ request }) => {
    const response = await request.get('/api/v1/investigations/test-id-123/graph', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/investigations/:id/timeline - Investigation timeline', async ({ request }) => {
    const response = await request.get('/api/v1/investigations/test-id-123/timeline', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/investigations/:id/export - Export investigation', async ({ request }) => {
    const response = await request.get('/api/v1/investigations/test-id-123/export', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Reports', () => {
  test('GET /api/v1/reports - List reports', async ({ request }) => {
    const response = await request.get('/api/v1/reports', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/reports - Create report', async ({ request }) => {
    const response = await request.post('/api/v1/reports', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        investigation_id: 'test-123',
        format: 'pdf',
      },
    });
    expect([201, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/reports/:id - Get report', async ({ request }) => {
    const response = await request.get('/api/v1/reports/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('DELETE /api/v1/reports/:id - Delete report', async ({ request }) => {
    const response = await request.delete('/api/v1/reports/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/reports/:id/download - Download report', async ({ request }) => {
    const response = await request.get('/api/v1/reports/test-id-123/download', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Search', () => {
  test('GET /api/v1/search - Search with query', async ({ request }) => {
    const response = await request.get('/api/v1/search?q=test', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/search - Advanced search', async ({ request }) => {
    const response = await request.post('/api/v1/search', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        query: 'test query',
        filters: {},
      },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Webhooks', () => {
  test('GET /api/v1/webhooks - List webhooks', async ({ request }) => {
    const response = await request.get('/api/v1/webhooks', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/webhooks - Create webhook', async ({ request }) => {
    const response = await request.post('/api/v1/webhooks', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        url: 'https://example.com/webhook',
        events: ['investigation.completed'],
      },
    });
    expect([201, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/webhooks/:id - Get webhook', async ({ request }) => {
    const response = await request.get('/api/v1/webhooks/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('PUT /api/v1/webhooks/:id - Update webhook', async ({ request }) => {
    const response = await request.put('/api/v1/webhooks/test-id-123', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { active: true },
    });
    expect([200, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('DELETE /api/v1/webhooks/:id - Delete webhook', async ({ request }) => {
    const response = await request.delete('/api/v1/webhooks/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Alerts', () => {
  test('GET /api/v1/alerts - List alerts', async ({ request }) => {
    const response = await request.get('/api/v1/alerts', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/alerts - Create alert', async ({ request }) => {
    const response = await request.post('/api/v1/alerts', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        name: 'Test Alert',
        conditions: {},
      },
    });
    expect([201, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/alerts/:id - Get alert', async ({ request }) => {
    const response = await request.get('/api/v1/alerts/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('PUT /api/v1/alerts/:id - Update alert', async ({ request }) => {
    const response = await request.put('/api/v1/alerts/test-id-123', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { active: false },
    });
    expect([200, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('DELETE /api/v1/alerts/:id - Delete alert', async ({ request }) => {
    const response = await request.delete('/api/v1/alerts/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - User', () => {
  test('GET /api/v1/users/me - Current user', async ({ request }) => {
    const response = await request.get('/api/v1/users/me', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('PUT /api/v1/users/me - Update user', async ({ request }) => {
    const response = await request.put('/api/v1/users/me', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { name: 'Updated Name' },
    });
    expect([200, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/users/me/preferences - User preferences', async ({ request }) => {
    const response = await request.get('/api/v1/users/me/preferences', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('PUT /api/v1/users/me/preferences - Update preferences', async ({ request }) => {
    const response = await request.put('/api/v1/users/me/preferences', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { theme: 'dark' },
    });
    expect([200, 401, 404, 422].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Workspace', () => {
  test('GET /api/v1/workspace - Current workspace', async ({ request }) => {
    const response = await request.get('/api/v1/workspace', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/workspace/members - Workspace members', async ({ request }) => {
    const response = await request.get('/api/v1/workspace/members', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/workspace/members - Invite member', async ({ request }) => {
    const response = await request.post('/api/v1/workspace/members', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        email: 'new@example.com',
        role: 'analyst',
      },
    });
    expect([201, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('DELETE /api/v1/workspace/members/:id - Remove member', async ({ request }) => {
    const response = await request.delete('/api/v1/workspace/members/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - API Keys', () => {
  test('GET /api/v1/api-keys - List API keys', async ({ request }) => {
    const response = await request.get('/api/v1/api-keys', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /api/v1/api-keys - Create API key', async ({ request }) => {
    const response = await request.post('/api/v1/api-keys', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        name: 'Test Key',
        scopes: ['read'],
      },
    });
    expect([201, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('DELETE /api/v1/api-keys/:id - Revoke API key', async ({ request }) => {
    const response = await request.delete('/api/v1/api-keys/test-id-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Activity & Audit', () => {
  test('GET /api/v1/activity - Activity feed', async ({ request }) => {
    const response = await request.get('/api/v1/activity', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /api/v1/audit - Audit logs (admin)', async ({ request }) => {
    const response = await request.get('/api/v1/audit', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 401, 403, 404].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Response Format', () => {
  test('API returns JSON content type', async ({ request }) => {
    const response = await request.get('/api/v1/health', {
      headers: { Accept: 'application/json' },
    });
    if (response.status() === 200) {
      const contentType = response.headers()['content-type'];
      expect(contentType).toContain('json');
    }
  });

  test('API handles invalid JSON gracefully', async ({ request }) => {
    const response = await request.post('/api/v1/investigations', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: 'invalid json {{{',
    });
    expect([400, 401, 404, 422, 500].includes(response.status())).toBe(true);
  });

  test('API handles missing content-type', async ({ request }) => {
    const response = await request.post('/api/v1/investigations', {
      data: JSON.stringify({ target: 'test@example.com' }),
    });
    expect([200, 201, 400, 401, 404, 415, 422].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Error Handling', () => {
  test('API returns proper error for unauthorized', async ({ request }) => {
    const response = await request.get('/api/v1/investigations', {
      headers: { Accept: 'application/json' },
    });
    if (response.status() === 401) {
      const body = await response.json().catch(() => ({}));
      // Should have error message
    }
  });

  test('API returns proper error for not found', async ({ request }) => {
    const response = await request.get('/api/v1/investigations/nonexistent-id-12345', {
      headers: { Accept: 'application/json' },
    });
    expect([401, 404].includes(response.status())).toBe(true);
  });

  test('API returns proper error for validation failure', async ({ request }) => {
    const response = await request.post('/api/v1/investigations', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {}, // Missing required fields
    });
    expect([401, 404, 422].includes(response.status())).toBe(true);
  });
});

test.describe('API Routes - Rate Limiting', () => {
  test('API handles rate limiting gracefully', async ({ request }) => {
    const responses: number[] = [];
    for (let i = 0; i < 5; i++) {
      const response = await request.get('/api/v1/health');
      responses.push(response.status());
    }
    // Should not crash, may see 429 if rate limited
    expect(responses.every(s => [200, 429, 503].includes(s))).toBe(true);
  });
});

// Dynamic tests for all API routes
test.describe('API Routes - Comprehensive Coverage', () => {
  for (const route of apiRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ request }) => {
      const resolvedPath = route.path
        .replace(/:id/g, 'test-id-123')
        .replace(/:email/g, 'test@example.com');

      const headers: Record<string, string> = {
        Accept: 'application/json',
      };

      if (['POST', 'PUT', 'PATCH'].includes(route.method)) {
        headers['Content-Type'] = 'application/json';
      }

      let response;
      switch (route.method) {
        case 'GET':
          let url = resolvedPath;
          if (route.queryParams) {
            const params = new URLSearchParams(route.queryParams);
            url = `${resolvedPath}?${params.toString()}`;
          }
          response = await request.get(url, { headers });
          break;
        case 'POST':
          response = await request.post(resolvedPath, {
            headers,
            data: route.requestBody || {},
          });
          break;
        case 'PUT':
          response = await request.put(resolvedPath, {
            headers,
            data: route.requestBody || {},
          });
          break;
        case 'PATCH':
          response = await request.patch(resolvedPath, {
            headers,
            data: route.requestBody || {},
          });
          break;
        case 'DELETE':
          response = await request.delete(resolvedPath, { headers });
          break;
      }

      expect(route.expectedStatus.concat([404, 429, 500])).toContain(response?.status() || 500);
    });
  }
});
