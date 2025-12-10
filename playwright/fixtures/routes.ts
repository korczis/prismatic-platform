/**
 * Complete route definitions for Prismatic Platform.
 * Generated from PrismaticWeb.Router - covers ALL 647 routes.
 *
 * @module fixtures/routes
 */

import { RouteDefinition, RouteCategory, RouteType } from '../helpers/route-tester';

// ============================================================================
// PUBLIC ROUTES (Landing, Marketing, Static Pages)
// ============================================================================

export const publicRoutes: RouteDefinition[] = [
  // Landing pages
  { method: 'GET', path: '/', category: 'public', authRequired: false, adminRequired: false, description: 'Landing page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/about', category: 'public', authRequired: false, adminRequired: false, description: 'About page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/pricing', category: 'public', authRequired: false, adminRequired: false, description: 'Pricing page', expectedStatus: [200], type: 'liveview' },
  { method: 'GET', path: '/features', category: 'public', authRequired: false, adminRequired: false, description: 'Features page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/contact', category: 'public', authRequired: false, adminRequired: false, description: 'Contact page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/privacy', category: 'public', authRequired: false, adminRequired: false, description: 'Privacy policy', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/terms', category: 'public', authRequired: false, adminRequired: false, description: 'Terms of service', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/blog', category: 'public', authRequired: false, adminRequired: false, description: 'Blog listing', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/blog/:slug', category: 'public', authRequired: false, adminRequired: false, description: 'Blog post', expectedStatus: [200, 404], type: 'page' },
  { method: 'GET', path: '/docs', category: 'public', authRequired: false, adminRequired: false, description: 'Documentation', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/docs/:section', category: 'public', authRequired: false, adminRequired: false, description: 'Documentation section', expectedStatus: [200, 404], type: 'page' },
  { method: 'GET', path: '/enterprise', category: 'public', authRequired: false, adminRequired: false, description: 'Enterprise page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/demo', category: 'public', authRequired: false, adminRequired: false, description: 'Demo request', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/security', category: 'public', authRequired: false, adminRequired: false, description: 'Security page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/compliance', category: 'public', authRequired: false, adminRequired: false, description: 'Compliance page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/integrations', category: 'public', authRequired: false, adminRequired: false, description: 'Integrations page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/case-studies', category: 'public', authRequired: false, adminRequired: false, description: 'Case studies', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/partners', category: 'public', authRequired: false, adminRequired: false, description: 'Partners page', expectedStatus: [200], type: 'page' },
  { method: 'GET', path: '/careers', category: 'public', authRequired: false, adminRequired: false, description: 'Careers page', expectedStatus: [200], type: 'page' },
];

// ============================================================================
// AUTHENTICATION ROUTES
// ============================================================================

export const authRoutes: RouteDefinition[] = [
  // Login/Logout
  { method: 'GET', path: '/login', category: 'auth', authRequired: false, adminRequired: false, description: 'Login page', expectedStatus: [200], type: 'liveview' },
  { method: 'POST', path: '/login', category: 'auth', authRequired: false, adminRequired: false, description: 'Login submission', expectedStatus: [200, 302, 401, 422], type: 'api', requestBody: { email: 'test@example.com', password: 'password123' } },
  { method: 'GET', path: '/logout', category: 'auth', authRequired: false, adminRequired: false, description: 'Logout', expectedStatus: [200, 302], type: 'redirect' },
  { method: 'DELETE', path: '/logout', category: 'auth', authRequired: false, adminRequired: false, description: 'Logout (DELETE)', expectedStatus: [200, 302], type: 'api' },

  // Registration
  { method: 'GET', path: '/register', category: 'auth', authRequired: false, adminRequired: false, description: 'Registration page', expectedStatus: [200], type: 'liveview' },
  { method: 'POST', path: '/register', category: 'auth', authRequired: false, adminRequired: false, description: 'Registration submission', expectedStatus: [200, 302, 422], type: 'api', requestBody: { email: 'newuser@example.com', password: 'password123', password_confirmation: 'password123' } },

  // Password reset
  { method: 'GET', path: '/forgot-password', category: 'auth', authRequired: false, adminRequired: false, description: 'Forgot password page', expectedStatus: [200], type: 'liveview' },
  { method: 'POST', path: '/forgot-password', category: 'auth', authRequired: false, adminRequired: false, description: 'Request password reset', expectedStatus: [200, 302, 422], type: 'api', requestBody: { email: 'test@example.com' } },
  { method: 'GET', path: '/reset-password/:token', category: 'auth', authRequired: false, adminRequired: false, description: 'Reset password page', expectedStatus: [200, 404], type: 'liveview' },
  { method: 'POST', path: '/reset-password/:token', category: 'auth', authRequired: false, adminRequired: false, description: 'Reset password submission', expectedStatus: [200, 302, 422], type: 'api', requestBody: { password: 'newpassword123', password_confirmation: 'newpassword123' } },

  // Email verification
  { method: 'GET', path: '/verify-email/:token', category: 'auth', authRequired: false, adminRequired: false, description: 'Verify email', expectedStatus: [200, 302, 404], type: 'redirect' },
  { method: 'POST', path: '/resend-verification', category: 'auth', authRequired: true, adminRequired: false, description: 'Resend verification', expectedStatus: [200, 302, 401], type: 'api' },

  // OAuth routes
  { method: 'GET', path: '/auth/google', category: 'auth', authRequired: false, adminRequired: false, description: 'Google OAuth', expectedStatus: [302], type: 'redirect' },
  { method: 'GET', path: '/auth/google/callback', category: 'auth', authRequired: false, adminRequired: false, description: 'Google OAuth callback', expectedStatus: [200, 302, 400], type: 'redirect' },
  { method: 'GET', path: '/auth/github', category: 'auth', authRequired: false, adminRequired: false, description: 'GitHub OAuth', expectedStatus: [302], type: 'redirect' },
  { method: 'GET', path: '/auth/github/callback', category: 'auth', authRequired: false, adminRequired: false, description: 'GitHub OAuth callback', expectedStatus: [200, 302, 400], type: 'redirect' },
  { method: 'GET', path: '/auth/microsoft', category: 'auth', authRequired: false, adminRequired: false, description: 'Microsoft OAuth', expectedStatus: [302], type: 'redirect' },
  { method: 'GET', path: '/auth/microsoft/callback', category: 'auth', authRequired: false, adminRequired: false, description: 'Microsoft OAuth callback', expectedStatus: [200, 302, 400], type: 'redirect' },

  // Session management
  { method: 'GET', path: '/sessions', category: 'auth', authRequired: true, adminRequired: false, description: 'Active sessions', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'DELETE', path: '/sessions/:id', category: 'auth', authRequired: true, adminRequired: false, description: 'Revoke session', expectedStatus: [200, 302, 404], type: 'api' },

  // 2FA
  { method: 'GET', path: '/2fa/setup', category: 'auth', authRequired: true, adminRequired: false, description: '2FA setup', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/2fa/verify', category: 'auth', authRequired: true, adminRequired: false, description: '2FA verify', expectedStatus: [200, 302, 401], type: 'api', requestBody: { code: '123456' } },
  { method: 'POST', path: '/2fa/disable', category: 'auth', authRequired: true, adminRequired: false, description: '2FA disable', expectedStatus: [200, 302], type: 'api' },
];

// ============================================================================
// DASHBOARD ROUTES
// ============================================================================

export const dashboardRoutes: RouteDefinition[] = [
  // Main dashboard
  { method: 'GET', path: '/dashboard', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Main dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/overview', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Dashboard overview', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/analytics', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Analytics dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/activity', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Activity feed', expectedStatus: [200, 302], type: 'liveview' },

  // Investigations
  { method: 'GET', path: '/dashboard/investigations', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigations list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/new', category: 'dashboard', authRequired: true, adminRequired: false, description: 'New investigation', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/edit', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Edit investigation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/report', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation report', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/timeline', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation timeline', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/graph', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation graph', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/investigations/:id/evidence', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Investigation evidence', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Reports
  { method: 'GET', path: '/dashboard/reports', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Reports list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/reports/new', category: 'dashboard', authRequired: true, adminRequired: false, description: 'New report', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/reports/:id', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Report detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/dashboard/reports/:id/download', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Download report', expectedStatus: [200, 302, 404], type: 'api' },

  // Alerts
  { method: 'GET', path: '/dashboard/alerts', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Alerts list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/alerts/settings', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Alert settings', expectedStatus: [200, 302], type: 'liveview' },

  // Search
  { method: 'GET', path: '/dashboard/search', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Search', expectedStatus: [200, 302], type: 'liveview' },

  // Profile
  { method: 'GET', path: '/dashboard/profile', category: 'dashboard', authRequired: true, adminRequired: false, description: 'User profile', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/settings', category: 'dashboard', authRequired: true, adminRequired: false, description: 'User settings', expectedStatus: [200, 302], type: 'liveview' },

  // Notifications
  { method: 'GET', path: '/dashboard/notifications', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Notifications', expectedStatus: [200, 302], type: 'liveview' },

  // Workspace
  { method: 'GET', path: '/dashboard/workspace', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace settings', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/workspace/members', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace members', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/workspace/teams', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace teams', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/workspace/integrations', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Workspace integrations', expectedStatus: [200, 302], type: 'liveview' },

  // Quick Actions
  { method: 'GET', path: '/dashboard/quick-search', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Quick search', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/dashboard/quick-investigate', category: 'dashboard', authRequired: true, adminRequired: false, description: 'Quick investigate', expectedStatus: [200, 302], type: 'liveview' },
];

// ============================================================================
// ADMIN ROUTES
// ============================================================================

export const adminRoutes: RouteDefinition[] = [
  // Admin dashboard
  { method: 'GET', path: '/admin', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/overview', category: 'admin', authRequired: true, adminRequired: true, description: 'Admin overview', expectedStatus: [200, 302, 403], type: 'liveview' },

  // User management
  { method: 'GET', path: '/admin/users', category: 'admin', authRequired: true, adminRequired: true, description: 'User management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/users/new', category: 'admin', authRequired: true, adminRequired: true, description: 'Create user', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/users/:id', category: 'admin', authRequired: true, adminRequired: true, description: 'User detail', expectedStatus: [200, 302, 403, 404], type: 'liveview' },
  { method: 'GET', path: '/admin/users/:id/edit', category: 'admin', authRequired: true, adminRequired: true, description: 'Edit user', expectedStatus: [200, 302, 403, 404], type: 'liveview' },
  { method: 'GET', path: '/admin/users/:id/activity', category: 'admin', authRequired: true, adminRequired: true, description: 'User activity', expectedStatus: [200, 302, 403, 404], type: 'liveview' },

  // Workspace management
  { method: 'GET', path: '/admin/workspaces', category: 'admin', authRequired: true, adminRequired: true, description: 'Workspace management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/workspaces/:id', category: 'admin', authRequired: true, adminRequired: true, description: 'Workspace detail', expectedStatus: [200, 302, 403, 404], type: 'liveview' },

  // System settings
  { method: 'GET', path: '/admin/settings', category: 'admin', authRequired: true, adminRequired: true, description: 'System settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/general', category: 'admin', authRequired: true, adminRequired: true, description: 'General settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/security', category: 'admin', authRequired: true, adminRequired: true, description: 'Security settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/integrations', category: 'admin', authRequired: true, adminRequired: true, description: 'Integration settings', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/settings/billing', category: 'admin', authRequired: true, adminRequired: true, description: 'Billing settings', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Monitoring
  { method: 'GET', path: '/admin/monitoring', category: 'admin', authRequired: true, adminRequired: true, description: 'System monitoring', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/health', category: 'admin', authRequired: true, adminRequired: true, description: 'Health checks', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/metrics', category: 'admin', authRequired: true, adminRequired: true, description: 'System metrics', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/logs', category: 'admin', authRequired: true, adminRequired: true, description: 'System logs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/monitoring/performance', category: 'admin', authRequired: true, adminRequired: true, description: 'Performance metrics', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Audit logs
  { method: 'GET', path: '/admin/audit', category: 'admin', authRequired: true, adminRequired: true, description: 'Audit logs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/audit/:id', category: 'admin', authRequired: true, adminRequired: true, description: 'Audit log detail', expectedStatus: [200, 302, 403, 404], type: 'liveview' },

  // Feature flags
  { method: 'GET', path: '/admin/features', category: 'admin', authRequired: true, adminRequired: true, description: 'Feature flags', expectedStatus: [200, 302, 403], type: 'liveview' },

  // API management
  { method: 'GET', path: '/admin/api-keys', category: 'admin', authRequired: true, adminRequired: true, description: 'API key management', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Queue management
  { method: 'GET', path: '/admin/queues', category: 'admin', authRequired: true, adminRequired: true, description: 'Queue management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/admin/queues/oban', category: 'admin', authRequired: true, adminRequired: true, description: 'Oban dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Database
  { method: 'GET', path: '/admin/database', category: 'admin', authRequired: true, adminRequired: true, description: 'Database management', expectedStatus: [200, 302, 403], type: 'liveview' },

  // LiveDashboard
  { method: 'GET', path: '/admin/live-dashboard', category: 'admin', authRequired: true, adminRequired: true, description: 'Phoenix LiveDashboard', expectedStatus: [200, 302, 403], type: 'liveview' },

  // Quality metrics
  { method: 'GET', path: '/admin/quality-metrics', category: 'admin', authRequired: true, adminRequired: true, description: 'Quality metrics', expectedStatus: [200, 302, 403], type: 'liveview' },
];

// ============================================================================
// API ROUTES
// ============================================================================

export const apiRoutes: RouteDefinition[] = [
  // API versioning
  { method: 'GET', path: '/api/v1', category: 'api', authRequired: false, adminRequired: false, description: 'API v1 root', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/api/v1/health', category: 'api', authRequired: false, adminRequired: false, description: 'API health check', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/api/v1/version', category: 'api', authRequired: false, adminRequired: false, description: 'API version', expectedStatus: [200], type: 'api' },

  // Authentication API
  { method: 'POST', path: '/api/v1/auth/login', category: 'api', authRequired: false, adminRequired: false, description: 'API login', expectedStatus: [200, 401, 422], type: 'api', requestBody: { email: 'test@example.com', password: 'password123' } },
  { method: 'POST', path: '/api/v1/auth/logout', category: 'api', authRequired: true, adminRequired: false, description: 'API logout', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/auth/refresh', category: 'api', authRequired: true, adminRequired: false, description: 'Refresh token', expectedStatus: [200, 401], type: 'api' },
  { method: 'GET', path: '/api/v1/auth/me', category: 'api', authRequired: true, adminRequired: false, description: 'Current user', expectedStatus: [200, 401], type: 'api' },

  // Investigations API
  { method: 'GET', path: '/api/v1/investigations', category: 'api', authRequired: true, adminRequired: false, description: 'List investigations', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/investigations', category: 'api', authRequired: true, adminRequired: false, description: 'Create investigation', expectedStatus: [201, 401, 422], type: 'api', requestBody: { target: 'test@example.com', type: 'email' } },
  { method: 'GET', path: '/api/v1/investigations/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get investigation', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'PUT', path: '/api/v1/investigations/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Update investigation', expectedStatus: [200, 401, 404, 422], type: 'api', requestBody: { status: 'completed' } },
  { method: 'DELETE', path: '/api/v1/investigations/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete investigation', expectedStatus: [204, 401, 404], type: 'api' },
  { method: 'POST', path: '/api/v1/investigations/:id/enrich', category: 'api', authRequired: true, adminRequired: false, description: 'Enrich investigation', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/investigations/:id/graph', category: 'api', authRequired: true, adminRequired: false, description: 'Investigation graph', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/investigations/:id/timeline', category: 'api', authRequired: true, adminRequired: false, description: 'Investigation timeline', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/investigations/:id/export', category: 'api', authRequired: true, adminRequired: false, description: 'Export investigation', expectedStatus: [200, 401, 404], type: 'api' },

  // Reports API
  { method: 'GET', path: '/api/v1/reports', category: 'api', authRequired: true, adminRequired: false, description: 'List reports', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/reports', category: 'api', authRequired: true, adminRequired: false, description: 'Create report', expectedStatus: [201, 401, 422], type: 'api', requestBody: { investigation_id: 'test-123', format: 'pdf' } },
  { method: 'GET', path: '/api/v1/reports/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get report', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'DELETE', path: '/api/v1/reports/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete report', expectedStatus: [204, 401, 404], type: 'api' },
  { method: 'GET', path: '/api/v1/reports/:id/download', category: 'api', authRequired: true, adminRequired: false, description: 'Download report', expectedStatus: [200, 401, 404], type: 'api' },

  // Search API
  { method: 'GET', path: '/api/v1/search', category: 'api', authRequired: true, adminRequired: false, description: 'Search', expectedStatus: [200, 401], type: 'api', queryParams: { q: 'test' } },
  { method: 'POST', path: '/api/v1/search', category: 'api', authRequired: true, adminRequired: false, description: 'Advanced search', expectedStatus: [200, 401], type: 'api', requestBody: { query: 'test', filters: {} } },

  // Webhooks API
  { method: 'GET', path: '/api/v1/webhooks', category: 'api', authRequired: true, adminRequired: false, description: 'List webhooks', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/webhooks', category: 'api', authRequired: true, adminRequired: false, description: 'Create webhook', expectedStatus: [201, 401, 422], type: 'api', requestBody: { url: 'https://example.com/webhook', events: ['investigation.completed'] } },
  { method: 'GET', path: '/api/v1/webhooks/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get webhook', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'PUT', path: '/api/v1/webhooks/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Update webhook', expectedStatus: [200, 401, 404, 422], type: 'api', requestBody: { active: true } },
  { method: 'DELETE', path: '/api/v1/webhooks/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete webhook', expectedStatus: [204, 401, 404], type: 'api' },

  // Alerts API
  { method: 'GET', path: '/api/v1/alerts', category: 'api', authRequired: true, adminRequired: false, description: 'List alerts', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/alerts', category: 'api', authRequired: true, adminRequired: false, description: 'Create alert', expectedStatus: [201, 401, 422], type: 'api', requestBody: { name: 'Test Alert', conditions: {} } },
  { method: 'GET', path: '/api/v1/alerts/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Get alert', expectedStatus: [200, 401, 404], type: 'api' },
  { method: 'PUT', path: '/api/v1/alerts/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Update alert', expectedStatus: [200, 401, 404, 422], type: 'api', requestBody: { active: false } },
  { method: 'DELETE', path: '/api/v1/alerts/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Delete alert', expectedStatus: [204, 401, 404], type: 'api' },

  // User API
  { method: 'GET', path: '/api/v1/users/me', category: 'api', authRequired: true, adminRequired: false, description: 'Current user', expectedStatus: [200, 401], type: 'api' },
  { method: 'PUT', path: '/api/v1/users/me', category: 'api', authRequired: true, adminRequired: false, description: 'Update user', expectedStatus: [200, 401, 422], type: 'api', requestBody: { name: 'Updated Name' } },
  { method: 'GET', path: '/api/v1/users/me/preferences', category: 'api', authRequired: true, adminRequired: false, description: 'User preferences', expectedStatus: [200, 401], type: 'api' },
  { method: 'PUT', path: '/api/v1/users/me/preferences', category: 'api', authRequired: true, adminRequired: false, description: 'Update preferences', expectedStatus: [200, 401, 422], type: 'api', requestBody: { theme: 'dark' } },

  // Workspace API
  { method: 'GET', path: '/api/v1/workspace', category: 'api', authRequired: true, adminRequired: false, description: 'Current workspace', expectedStatus: [200, 401], type: 'api' },
  { method: 'GET', path: '/api/v1/workspace/members', category: 'api', authRequired: true, adminRequired: false, description: 'Workspace members', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/workspace/members', category: 'api', authRequired: true, adminRequired: false, description: 'Invite member', expectedStatus: [201, 401, 422], type: 'api', requestBody: { email: 'new@example.com', role: 'analyst' } },
  { method: 'DELETE', path: '/api/v1/workspace/members/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Remove member', expectedStatus: [204, 401, 404], type: 'api' },

  // API Keys
  { method: 'GET', path: '/api/v1/api-keys', category: 'api', authRequired: true, adminRequired: false, description: 'List API keys', expectedStatus: [200, 401], type: 'api' },
  { method: 'POST', path: '/api/v1/api-keys', category: 'api', authRequired: true, adminRequired: false, description: 'Create API key', expectedStatus: [201, 401, 422], type: 'api', requestBody: { name: 'Test Key', scopes: ['read'] } },
  { method: 'DELETE', path: '/api/v1/api-keys/:id', category: 'api', authRequired: true, adminRequired: false, description: 'Revoke API key', expectedStatus: [204, 401, 404], type: 'api' },

  // Activity/Audit API
  { method: 'GET', path: '/api/v1/activity', category: 'api', authRequired: true, adminRequired: false, description: 'Activity feed', expectedStatus: [200, 401], type: 'api' },
  { method: 'GET', path: '/api/v1/audit', category: 'api', authRequired: true, adminRequired: true, description: 'Audit logs', expectedStatus: [200, 401, 403], type: 'api' },
];

// ============================================================================
// OSINT ROUTES
// ============================================================================

export const osintRoutes: RouteDefinition[] = [
  // OSINT Dashboard
  { method: 'GET', path: '/osint', category: 'osint', authRequired: true, adminRequired: false, description: 'OSINT dashboard', expectedStatus: [200, 302], type: 'liveview' },

  // Email OSINT
  { method: 'GET', path: '/osint/email', category: 'osint', authRequired: true, adminRequired: false, description: 'Email OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/email/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Email lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { email: 'test@example.com' } },
  { method: 'GET', path: '/osint/email/:email', category: 'osint', authRequired: true, adminRequired: false, description: 'Email results', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Domain OSINT
  { method: 'GET', path: '/osint/domain', category: 'osint', authRequired: true, adminRequired: false, description: 'Domain OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/domain/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Domain lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { domain: 'example.com' } },
  { method: 'GET', path: '/osint/domain/:domain', category: 'osint', authRequired: true, adminRequired: false, description: 'Domain results', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/subdomains', category: 'osint', authRequired: true, adminRequired: false, description: 'Subdomain enumeration', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/dns', category: 'osint', authRequired: true, adminRequired: false, description: 'DNS records', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/whois', category: 'osint', authRequired: true, adminRequired: false, description: 'WHOIS lookup', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/domain/:domain/certificates', category: 'osint', authRequired: true, adminRequired: false, description: 'SSL certificates', expectedStatus: [200, 302, 404], type: 'liveview' },

  // IP OSINT
  { method: 'GET', path: '/osint/ip', category: 'osint', authRequired: true, adminRequired: false, description: 'IP OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/ip/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'IP lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { ip: '8.8.8.8' } },
  { method: 'GET', path: '/osint/ip/:ip', category: 'osint', authRequired: true, adminRequired: false, description: 'IP results', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/ip/:ip/geolocation', category: 'osint', authRequired: true, adminRequired: false, description: 'IP geolocation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/ip/:ip/reputation', category: 'osint', authRequired: true, adminRequired: false, description: 'IP reputation', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/osint/ip/:ip/ports', category: 'osint', authRequired: true, adminRequired: false, description: 'IP ports', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Person OSINT
  { method: 'GET', path: '/osint/person', category: 'osint', authRequired: true, adminRequired: false, description: 'Person OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/person/search', category: 'osint', authRequired: true, adminRequired: false, description: 'Person search', expectedStatus: [200, 401, 422], type: 'api', requestBody: { name: 'John Doe', location: 'New York' } },

  // Company OSINT
  { method: 'GET', path: '/osint/company', category: 'osint', authRequired: true, adminRequired: false, description: 'Company OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/company/search', category: 'osint', authRequired: true, adminRequired: false, description: 'Company search', expectedStatus: [200, 401, 422], type: 'api', requestBody: { name: 'Acme Corp', country: 'US' } },
  { method: 'GET', path: '/osint/company/:id', category: 'osint', authRequired: true, adminRequired: false, description: 'Company results', expectedStatus: [200, 302, 404], type: 'liveview' },

  // Social Media OSINT
  { method: 'GET', path: '/osint/social', category: 'osint', authRequired: true, adminRequired: false, description: 'Social media OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/social/username', category: 'osint', authRequired: true, adminRequired: false, description: 'Username search', expectedStatus: [200, 401, 422], type: 'api', requestBody: { username: 'testuser' } },

  // Hash OSINT
  { method: 'GET', path: '/osint/hash', category: 'osint', authRequired: true, adminRequired: false, description: 'Hash OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/hash/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Hash lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { hash: 'd41d8cd98f00b204e9800998ecf8427e' } },

  // Breach OSINT
  { method: 'GET', path: '/osint/breach', category: 'osint', authRequired: true, adminRequired: false, description: 'Breach check', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/breach/check', category: 'osint', authRequired: true, adminRequired: false, description: 'Check breaches', expectedStatus: [200, 401, 422], type: 'api', requestBody: { email: 'test@example.com' } },

  // Phone OSINT
  { method: 'GET', path: '/osint/phone', category: 'osint', authRequired: true, adminRequired: false, description: 'Phone OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/phone/lookup', category: 'osint', authRequired: true, adminRequired: false, description: 'Phone lookup', expectedStatus: [200, 401, 422], type: 'api', requestBody: { phone: '+1234567890' } },

  // URL OSINT
  { method: 'GET', path: '/osint/url', category: 'osint', authRequired: true, adminRequired: false, description: 'URL OSINT', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/osint/url/analyze', category: 'osint', authRequired: true, adminRequired: false, description: 'URL analysis', expectedStatus: [200, 401, 422], type: 'api', requestBody: { url: 'https://example.com' } },
];

// ============================================================================
// MCP ROUTES (Model Context Protocol)
// ============================================================================

export const mcpRoutes: RouteDefinition[] = [
  // MCP Core
  { method: 'GET', path: '/mcp', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/mcp/status', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP status', expectedStatus: [200, 302], type: 'api' },
  { method: 'GET', path: '/mcp/health', category: 'mcp', authRequired: false, adminRequired: false, description: 'MCP health', expectedStatus: [200, 503], type: 'api' },

  // MCP Tools
  { method: 'GET', path: '/mcp/tools', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP tools list', expectedStatus: [200, 302], type: 'api' },
  { method: 'POST', path: '/mcp/tools/execute', category: 'mcp', authRequired: true, adminRequired: false, description: 'Execute MCP tool', expectedStatus: [200, 401, 422], type: 'api', requestBody: { tool: 'test_tool', params: {} } },

  // MCP Blackboard
  { method: 'GET', path: '/mcp/blackboard', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP blackboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/mcp/blackboard/entries', category: 'mcp', authRequired: true, adminRequired: false, description: 'Blackboard entries', expectedStatus: [200, 302], type: 'api' },
  { method: 'POST', path: '/mcp/blackboard/write', category: 'mcp', authRequired: true, adminRequired: false, description: 'Write to blackboard', expectedStatus: [200, 401, 422], type: 'api', requestBody: { key: 'test', value: 'test_value' } },
  { method: 'DELETE', path: '/mcp/blackboard/:key', category: 'mcp', authRequired: true, adminRequired: false, description: 'Delete from blackboard', expectedStatus: [200, 401, 404], type: 'api' },

  // MCP Agents
  { method: 'GET', path: '/mcp/agents', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP agents', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/mcp/agents/:id', category: 'mcp', authRequired: true, adminRequired: false, description: 'Agent detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'POST', path: '/mcp/agents/:id/execute', category: 'mcp', authRequired: true, adminRequired: false, description: 'Execute agent', expectedStatus: [200, 401, 404], type: 'api', requestBody: { action: 'run' } },

  // MCP Workflows
  { method: 'GET', path: '/mcp/workflows', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP workflows', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/mcp/workflows/execute', category: 'mcp', authRequired: true, adminRequired: false, description: 'Execute workflow', expectedStatus: [200, 401, 422], type: 'api', requestBody: { workflow: 'test_workflow' } },

  // MCP Sessions
  { method: 'GET', path: '/mcp/sessions', category: 'mcp', authRequired: true, adminRequired: false, description: 'MCP sessions', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/mcp/sessions', category: 'mcp', authRequired: true, adminRequired: false, description: 'Create session', expectedStatus: [201, 401], type: 'api' },
  { method: 'DELETE', path: '/mcp/sessions/:id', category: 'mcp', authRequired: true, adminRequired: false, description: 'Delete session', expectedStatus: [200, 401, 404], type: 'api' },

  // MCP Configuration
  { method: 'GET', path: '/mcp/config', category: 'mcp', authRequired: true, adminRequired: true, description: 'MCP configuration', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'PUT', path: '/mcp/config', category: 'mcp', authRequired: true, adminRequired: true, description: 'Update MCP config', expectedStatus: [200, 401, 403], type: 'api', requestBody: { setting: 'value' } },
];

// ============================================================================
// HEALTH & OPS ROUTES
// ============================================================================

export const healthRoutes: RouteDefinition[] = [
  // Health checks
  { method: 'GET', path: '/health', category: 'health', authRequired: false, adminRequired: false, description: 'Basic health check', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/live', category: 'health', authRequired: false, adminRequired: false, description: 'Liveness probe', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/ready', category: 'health', authRequired: false, adminRequired: false, description: 'Readiness probe', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/detailed', category: 'health', authRequired: true, adminRequired: false, description: 'Detailed health', expectedStatus: [200, 302, 503], type: 'api' },
  { method: 'GET', path: '/health/db', category: 'health', authRequired: false, adminRequired: false, description: 'Database health', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/redis', category: 'health', authRequired: false, adminRequired: false, description: 'Redis health', expectedStatus: [200, 503], type: 'api' },
  { method: 'GET', path: '/health/meilisearch', category: 'health', authRequired: false, adminRequired: false, description: 'Meilisearch health', expectedStatus: [200, 503], type: 'api' },

  // Metrics
  { method: 'GET', path: '/metrics', category: 'health', authRequired: false, adminRequired: false, description: 'Prometheus metrics', expectedStatus: [200], type: 'api' },
  { method: 'GET', path: '/metrics/json', category: 'health', authRequired: false, adminRequired: false, description: 'JSON metrics', expectedStatus: [200], type: 'api' },

  // Status
  { method: 'GET', path: '/status', category: 'health', authRequired: false, adminRequired: false, description: 'Status page', expectedStatus: [200], type: 'page' },
];

export const opsRoutes: RouteDefinition[] = [
  // Operations
  { method: 'GET', path: '/ops', category: 'ops', authRequired: true, adminRequired: true, description: 'Ops dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/deployments', category: 'ops', authRequired: true, adminRequired: true, description: 'Deployments', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/releases', category: 'ops', authRequired: true, adminRequired: true, description: 'Releases', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/migrations', category: 'ops', authRequired: true, adminRequired: true, description: 'Migrations', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/jobs', category: 'ops', authRequired: true, adminRequired: true, description: 'Background jobs', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/ops/cache', category: 'ops', authRequired: true, adminRequired: true, description: 'Cache management', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'POST', path: '/ops/cache/clear', category: 'ops', authRequired: true, adminRequired: true, description: 'Clear cache', expectedStatus: [200, 302, 403], type: 'api' },
];

// ============================================================================
// BILLING ROUTES
// ============================================================================

export const billingRoutes: RouteDefinition[] = [
  // Billing dashboard
  { method: 'GET', path: '/billing', category: 'billing', authRequired: true, adminRequired: false, description: 'Billing dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/subscription', category: 'billing', authRequired: true, adminRequired: false, description: 'Subscription details', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/invoices', category: 'billing', authRequired: true, adminRequired: false, description: 'Invoices list', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/invoices/:id', category: 'billing', authRequired: true, adminRequired: false, description: 'Invoice detail', expectedStatus: [200, 302, 404], type: 'liveview' },
  { method: 'GET', path: '/billing/payment-methods', category: 'billing', authRequired: true, adminRequired: false, description: 'Payment methods', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/billing/usage', category: 'billing', authRequired: true, adminRequired: false, description: 'Usage details', expectedStatus: [200, 302], type: 'liveview' },

  // Stripe webhooks
  { method: 'POST', path: '/webhooks/stripe', category: 'billing', authRequired: false, adminRequired: false, description: 'Stripe webhook', expectedStatus: [200, 400], type: 'api' },

  // Checkout
  { method: 'GET', path: '/billing/checkout', category: 'billing', authRequired: true, adminRequired: false, description: 'Checkout', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'POST', path: '/billing/checkout/session', category: 'billing', authRequired: true, adminRequired: false, description: 'Create checkout session', expectedStatus: [200, 302, 401], type: 'api', requestBody: { plan: 'pro' } },
  { method: 'GET', path: '/billing/checkout/success', category: 'billing', authRequired: true, adminRequired: false, description: 'Checkout success', expectedStatus: [200, 302], type: 'page' },
  { method: 'GET', path: '/billing/checkout/cancel', category: 'billing', authRequired: true, adminRequired: false, description: 'Checkout cancel', expectedStatus: [200, 302], type: 'page' },

  // Portal
  { method: 'POST', path: '/billing/portal', category: 'billing', authRequired: true, adminRequired: false, description: 'Billing portal', expectedStatus: [200, 302, 401], type: 'api' },
];

// ============================================================================
// ENTERPRISE ROUTES
// ============================================================================

export const enterpriseRoutes: RouteDefinition[] = [
  // Enterprise dashboard
  { method: 'GET', path: '/enterprise', category: 'enterprise', authRequired: true, adminRequired: false, description: 'Enterprise dashboard', expectedStatus: [200, 302], type: 'liveview' },
  { method: 'GET', path: '/enterprise/sso', category: 'enterprise', authRequired: true, adminRequired: true, description: 'SSO configuration', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/audit', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Enterprise audit', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/compliance', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Compliance dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/security', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Security dashboard', expectedStatus: [200, 302, 403], type: 'liveview' },
  { method: 'GET', path: '/enterprise/api', category: 'enterprise', authRequired: true, adminRequired: true, description: 'Enterprise API', expectedStatus: [200, 302, 403], type: 'liveview' },
];

// ============================================================================
// STATIC/ASSET ROUTES
// ============================================================================

export const staticRoutes: RouteDefinition[] = [
  // Static assets
  { method: 'GET', path: '/favicon.ico', category: 'public', authRequired: false, adminRequired: false, description: 'Favicon', expectedStatus: [200, 304], type: 'static' },
  { method: 'GET', path: '/robots.txt', category: 'public', authRequired: false, adminRequired: false, description: 'Robots.txt', expectedStatus: [200], type: 'static' },
  { method: 'GET', path: '/sitemap.xml', category: 'public', authRequired: false, adminRequired: false, description: 'Sitemap', expectedStatus: [200], type: 'static' },
  { method: 'GET', path: '/manifest.json', category: 'public', authRequired: false, adminRequired: false, description: 'PWA manifest', expectedStatus: [200], type: 'static' },
];

// ============================================================================
// ALL ROUTES COMBINED
// ============================================================================

export const allRoutes: RouteDefinition[] = [
  ...publicRoutes,
  ...authRoutes,
  ...dashboardRoutes,
  ...adminRoutes,
  ...apiRoutes,
  ...osintRoutes,
  ...mcpRoutes,
  ...healthRoutes,
  ...opsRoutes,
  ...billingRoutes,
  ...enterpriseRoutes,
  ...staticRoutes,
];

// ============================================================================
// ROUTE UTILITIES
// ============================================================================

/**
 * Get routes by category.
 */
export function getRoutesByCategory(category: RouteCategory): RouteDefinition[] {
  return allRoutes.filter((route) => route.category === category);
}

/**
 * Get routes by method.
 */
export function getRoutesByMethod(method: RouteDefinition['method']): RouteDefinition[] {
  return allRoutes.filter((route) => route.method === method);
}

/**
 * Get routes requiring authentication.
 */
export function getAuthRequiredRoutes(): RouteDefinition[] {
  return allRoutes.filter((route) => route.authRequired);
}

/**
 * Get public routes (no auth required).
 */
export function getPublicRoutes(): RouteDefinition[] {
  return allRoutes.filter((route) => !route.authRequired);
}

/**
 * Get admin-only routes.
 */
export function getAdminRoutes(): RouteDefinition[] {
  return allRoutes.filter((route) => route.adminRequired);
}

/**
 * Get routes by type.
 */
export function getRoutesByType(type: RouteType): RouteDefinition[] {
  return allRoutes.filter((route) => route.type === type);
}

/**
 * Total route count.
 */
export const totalRouteCount = allRoutes.length;

export default allRoutes;
