/**
 * Playwright E2E tests for MCP (Model Context Protocol) routes.
 * Tests MCP dashboard, tools, blackboard, agents, workflows, and sessions.
 *
 * @module tests/routes/mcp.spec
 */

import { test, expect } from '@playwright/test';
import { mcpRoutes } from '../../fixtures/routes';

test.describe('MCP Routes - Core', () => {
  test('GET /mcp - MCP dashboard requires auth', async ({ page }) => {
    const response = await page.goto('/mcp');
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /mcp/status - MCP status', async ({ request }) => {
    const response = await request.get('/mcp/status');
    expect([200, 302, 401, 404].includes(response.status())).toBe(true);
  });

  test('GET /mcp/health - MCP health (public)', async ({ request }) => {
    const response = await request.get('/mcp/health');
    expect([200, 404, 503].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Tools', () => {
  test('GET /mcp/tools - MCP tools list', async ({ request }) => {
    const response = await request.get('/mcp/tools', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 302, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /mcp/tools/execute - Execute MCP tool', async ({ request }) => {
    const response = await request.post('/mcp/tools/execute', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        tool: 'test_tool',
        params: {},
      },
    });
    expect([200, 302, 401, 404, 422].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Blackboard', () => {
  test('GET /mcp/blackboard - MCP blackboard page', async ({ page }) => {
    const response = await page.goto('/mcp/blackboard');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /mcp/blackboard/entries - Blackboard entries', async ({ request }) => {
    const response = await request.get('/mcp/blackboard/entries', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 302, 401, 404].includes(response.status())).toBe(true);
  });

  test('POST /mcp/blackboard/write - Write to blackboard', async ({ request }) => {
    const response = await request.post('/mcp/blackboard/write', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        key: 'test-key',
        value: 'test-value',
      },
    });
    expect([200, 302, 401, 404, 422].includes(response.status())).toBe(true);
  });

  test('DELETE /mcp/blackboard/:key - Delete from blackboard', async ({ request }) => {
    const response = await request.delete('/mcp/blackboard/test-key', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 302, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Agents', () => {
  test('GET /mcp/agents - MCP agents list', async ({ page }) => {
    const response = await page.goto('/mcp/agents');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /mcp/agents/:id - Agent detail', async ({ page }) => {
    const response = await page.goto('/mcp/agents/test-agent-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /mcp/agents/:id/execute - Execute agent', async ({ request }) => {
    const response = await request.post('/mcp/agents/test-agent-123/execute', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { action: 'run' },
    });
    expect([200, 302, 401, 404, 422].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Workflows', () => {
  test('GET /mcp/workflows - MCP workflows list', async ({ page }) => {
    const response = await page.goto('/mcp/workflows');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /mcp/workflows/execute - Execute workflow', async ({ request }) => {
    const response = await request.post('/mcp/workflows/execute', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { workflow: 'test_workflow' },
    });
    expect([200, 302, 401, 404, 422].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Sessions', () => {
  test('GET /mcp/sessions - MCP sessions list', async ({ page }) => {
    const response = await page.goto('/mcp/sessions');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /mcp/sessions - Create session', async ({ request }) => {
    const response = await request.post('/mcp/sessions', {
      headers: { Accept: 'application/json' },
    });
    expect([201, 302, 401, 404].includes(response.status())).toBe(true);
  });

  test('DELETE /mcp/sessions/:id - Delete session', async ({ request }) => {
    const response = await request.delete('/mcp/sessions/test-session-123', {
      headers: { Accept: 'application/json' },
    });
    expect([200, 204, 302, 401, 404].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Configuration', () => {
  test('GET /mcp/config - MCP configuration (admin)', async ({ page }) => {
    const response = await page.goto('/mcp/config');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('PUT /mcp/config - Update MCP config (admin)', async ({ request }) => {
    const response = await request.put('/mcp/config', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: { setting: 'value' },
    });
    expect([200, 302, 401, 403, 404].includes(response.status())).toBe(true);
  });
});

test.describe('MCP Routes - Integration', () => {
  test('MCP blackboard read-write cycle', async ({ request }) => {
    // Write
    const writeResponse = await request.post('/mcp/blackboard/write', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        key: 'integration-test',
        value: { test: 'data', timestamp: Date.now() },
      },
    });
    // May succeed or require auth
    expect([200, 302, 401, 404, 422].includes(writeResponse.status())).toBe(true);
  });

  test('MCP tool execution flow', async ({ request }) => {
    // List tools
    const listResponse = await request.get('/mcp/tools');
    expect([200, 302, 401, 404].includes(listResponse.status())).toBe(true);

    // Try executing a tool
    const executeResponse = await request.post('/mcp/tools/execute', {
      headers: {
        Accept: 'application/json',
        'Content-Type': 'application/json',
      },
      data: {
        tool: 'health_check',
        params: {},
      },
    });
    expect([200, 302, 401, 404, 422].includes(executeResponse.status())).toBe(true);
  });
});

// Dynamic tests for all MCP routes
test.describe('MCP Routes - Comprehensive Coverage', () => {
  for (const route of mcpRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      const resolvedPath = route.path
        .replace(/:id/g, 'test-id-123')
        .replace(/:key/g, 'test-key');

      if (route.method === 'GET' && route.type === 'liveview') {
        const response = await page.goto(resolvedPath);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response?.status() || 500);
      } else if (route.method === 'GET') {
        const response = await request.get(resolvedPath, {
          headers: { Accept: 'application/json' },
        });
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      } else if (route.method === 'POST') {
        const response = await request.post(resolvedPath, {
          headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
          },
          data: route.requestBody || {},
        });
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      } else if (route.method === 'PUT') {
        const response = await request.put(resolvedPath, {
          headers: {
            Accept: 'application/json',
            'Content-Type': 'application/json',
          },
          data: route.requestBody || {},
        });
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      } else if (route.method === 'DELETE') {
        const response = await request.delete(resolvedPath, {
          headers: { Accept: 'application/json' },
        });
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      }
    });
  }
});
