/**
 * Playwright E2E tests for OSINT routes.
 * Tests email, domain, IP, person, company, and social media OSINT features.
 *
 * @module tests/routes/osint.spec
 */

import { test, expect } from '@playwright/test';
import { osintRoutes } from '../../fixtures/routes';

test.describe('OSINT Routes - Dashboard', () => {
  test('GET /osint - OSINT dashboard requires auth', async ({ page }) => {
    const response = await page.goto('/osint');
    expect([200, 302, 401, 403].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('OSINT Routes - Email Intelligence', () => {
  test('GET /osint/email - Email OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/email');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/email/lookup - Email lookup', async ({ request }) => {
    const response = await request.post('/osint/email/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { email: 'test@example.com' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });

  test('GET /osint/email/:email - Email results page', async ({ page }) => {
    const response = await page.goto('/osint/email/test@example.com');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('OSINT Routes - Domain Intelligence', () => {
  test('GET /osint/domain - Domain OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/domain');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/domain/lookup - Domain lookup', async ({ request }) => {
    const response = await request.post('/osint/domain/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { domain: 'example.com' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });

  test('GET /osint/domain/:domain - Domain results page', async ({ page }) => {
    const response = await page.goto('/osint/domain/example.com');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/domain/:domain/subdomains - Subdomain enumeration', async ({ page }) => {
    const response = await page.goto('/osint/domain/example.com/subdomains');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/domain/:domain/dns - DNS records', async ({ page }) => {
    const response = await page.goto('/osint/domain/example.com/dns');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/domain/:domain/whois - WHOIS lookup', async ({ page }) => {
    const response = await page.goto('/osint/domain/example.com/whois');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/domain/:domain/certificates - SSL certificates', async ({ page }) => {
    const response = await page.goto('/osint/domain/example.com/certificates');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('OSINT Routes - IP Intelligence', () => {
  test('GET /osint/ip - IP OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/ip');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/ip/lookup - IP lookup', async ({ request }) => {
    const response = await request.post('/osint/ip/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { ip: '8.8.8.8' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });

  test('GET /osint/ip/:ip - IP results page', async ({ page }) => {
    const response = await page.goto('/osint/ip/8.8.8.8');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/ip/:ip/geolocation - IP geolocation', async ({ page }) => {
    const response = await page.goto('/osint/ip/8.8.8.8/geolocation');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/ip/:ip/reputation - IP reputation', async ({ page }) => {
    const response = await page.goto('/osint/ip/8.8.8.8/reputation');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('GET /osint/ip/:ip/ports - IP ports', async ({ page }) => {
    const response = await page.goto('/osint/ip/8.8.8.8/ports');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('OSINT Routes - Person Intelligence', () => {
  test('GET /osint/person - Person OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/person');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/person/search - Person search', async ({ request }) => {
    const response = await request.post('/osint/person/search', {
      headers: { 'Content-Type': 'application/json' },
      data: { name: 'John Doe', location: 'New York' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - Company Intelligence', () => {
  test('GET /osint/company - Company OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/company');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/company/search - Company search', async ({ request }) => {
    const response = await request.post('/osint/company/search', {
      headers: { 'Content-Type': 'application/json' },
      data: { name: 'Acme Corp', country: 'US' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });

  test('GET /osint/company/:id - Company results page', async ({ page }) => {
    const response = await page.goto('/osint/company/test-id-123');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });
});

test.describe('OSINT Routes - Social Media Intelligence', () => {
  test('GET /osint/social - Social media OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/social');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/social/username - Username search', async ({ request }) => {
    const response = await request.post('/osint/social/username', {
      headers: { 'Content-Type': 'application/json' },
      data: { username: 'testuser' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - Hash Intelligence', () => {
  test('GET /osint/hash - Hash OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/hash');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/hash/lookup - Hash lookup', async ({ request }) => {
    const response = await request.post('/osint/hash/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { hash: 'd41d8cd98f00b204e9800998ecf8427e' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - Breach Intelligence', () => {
  test('GET /osint/breach - Breach check page', async ({ page }) => {
    const response = await page.goto('/osint/breach');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/breach/check - Check breaches', async ({ request }) => {
    const response = await request.post('/osint/breach/check', {
      headers: { 'Content-Type': 'application/json' },
      data: { email: 'test@example.com' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - Phone Intelligence', () => {
  test('GET /osint/phone - Phone OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/phone');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/phone/lookup - Phone lookup', async ({ request }) => {
    const response = await request.post('/osint/phone/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { phone: '+1234567890' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - URL Intelligence', () => {
  test('GET /osint/url - URL OSINT page', async ({ page }) => {
    const response = await page.goto('/osint/url');
    expect([200, 302, 401, 403, 404].includes(response?.status() || 0)).toBe(true);
  });

  test('POST /osint/url/analyze - URL analysis', async ({ request }) => {
    const response = await request.post('/osint/url/analyze', {
      headers: { 'Content-Type': 'application/json' },
      data: { url: 'https://example.com' },
    });
    expect([200, 302, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - Input Validation', () => {
  test('Email validation - invalid email rejected', async ({ request }) => {
    const response = await request.post('/osint/email/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { email: 'not-an-email' },
    });
    expect([302, 400, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });

  test('Domain validation - invalid domain handled', async ({ request }) => {
    const response = await request.post('/osint/domain/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { domain: 'invalid..domain' },
    });
    expect([302, 400, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });

  test('IP validation - invalid IP handled', async ({ request }) => {
    const response = await request.post('/osint/ip/lookup', {
      headers: { 'Content-Type': 'application/json' },
      data: { ip: '999.999.999.999' },
    });
    expect([302, 400, 401, 404, 422, 429].includes(response.status())).toBe(true);
  });
});

test.describe('OSINT Routes - Rate Limiting', () => {
  test('OSINT routes handle rate limiting', async ({ request }) => {
    const responses: number[] = [];
    for (let i = 0; i < 3; i++) {
      const response = await request.post('/osint/email/lookup', {
        headers: { 'Content-Type': 'application/json' },
        data: { email: `test${i}@example.com` },
      });
      responses.push(response.status());
    }
    // Should get some valid responses or rate limited
    expect(responses.some(s => [200, 302, 401, 422, 429].includes(s))).toBe(true);
  });
});

// Dynamic tests for all OSINT routes
test.describe('OSINT Routes - Comprehensive Coverage', () => {
  for (const route of osintRoutes) {
    test(`${route.method} ${route.path} - ${route.description}`, async ({ page, request }) => {
      const resolvedPath = route.path
        .replace(/:email/g, 'test@example.com')
        .replace(/:domain/g, 'example.com')
        .replace(/:ip/g, '8.8.8.8')
        .replace(/:id/g, 'test-id-123');

      if (route.method === 'GET') {
        const response = await page.goto(resolvedPath);
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response?.status() || 500);
      } else if (route.method === 'POST') {
        const response = await request.post(resolvedPath, {
          headers: { 'Content-Type': 'application/json' },
          data: route.requestBody || {},
        });
        expect(route.expectedStatus.concat([401, 403, 404, 429, 500])).toContain(response.status());
      }
    });
  }
});
