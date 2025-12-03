/**
 * Test data fixtures for Prismatic Platform E2E tests
 *
 * ARCHER SUPREME Mission: Comprehensive test data
 */

export const testUsers = {
  // New user for registration tests
  newUser: {
    email: `test-user-${Date.now()}@prismatic-test.com`,
    password: 'SecureTest123!@#',
    name: 'Test User',
    company: 'Prismatic Test Corp',
  },

  // Existing user for login tests
  existingUser: {
    email: 'e2e-test@prismatic.dev',
    password: 'E2ETestPassword123!',
    name: 'E2E Test User',
  },

  // Admin user for privileged operations
  adminUser: {
    email: 'admin@prismatic.dev',
    password: 'AdminPassword123!',
    name: 'Admin User',
  },
};

export const testInvestigations = {
  companySearch: {
    type: 'legal',
    query: 'Tesla Inc',
    expectedFields: ['company_name', 'registration_number', 'status'],
  },
  personSearch: {
    type: 'profile',
    query: 'John Smith',
    expectedFields: ['name', 'associated_companies'],
  },
  emailSearch: {
    type: 'email',
    query: 'contact@example.com',
    expectedFields: ['email', 'associated_domains'],
  },
};

export const testConsole = {
  providers: ['openai', 'anthropic', 'ollama', 'openrouter'],
  defaultModel: 'gpt-4o',
  testPrompts: [
    'Hello, how are you?',
    'Explain quantum computing in simple terms',
    'Write a haiku about programming',
  ],
  temperatureRange: { min: 0, max: 2 },
  maxTokensRange: { min: 1, max: 4096 },
};

export const routes = {
  // Public routes
  home: '/',
  login: '/login',
  register: '/register',
  forgotPassword: '/forgot-password',

  // Authenticated routes
  dashboard: '/dashboard',
  investigations: '/investigations',
  newInvestigation: '/investigations/new',
  adapters: '/adapters',
  settings: '/settings',
  profile: '/profile',

  // Dev routes
  console: '/dev/console',

  // System routes
  systemCpu: '/system/cpu',
  systemMemory: '/system/memory',
  systemStorage: '/system/storage',

  // Analytics routes
  analyticsOperations: '/analytics/operations',
  analyticsLatency: '/analytics/latency',
};

export const selectors = {
  // Navigation
  nav: {
    dashboard: '[data-test="nav-dashboard"]',
    investigations: '[data-test="nav-investigations"]',
    adapters: '[data-test="nav-adapters"]',
    settings: '[data-test="nav-settings"]',
    userMenu: '[data-test="user-menu"]',
    logout: '[data-test="logout"]',
  },

  // Auth forms
  auth: {
    emailInput: 'input[name="email"]',
    passwordInput: 'input[name="password"]',
    confirmPasswordInput: 'input[name="password_confirmation"]',
    nameInput: 'input[name="name"]',
    submitButton: 'button[type="submit"]',
    registerLink: '[data-test="register-link"]',
    loginLink: '[data-test="login-link"]',
    forgotPasswordLink: '[data-test="forgot-password-link"]',
  },

  // Console
  console: {
    providerSelect: 'select[name="provider"]',
    modelInput: 'input[name="model"]',
    temperatureInput: 'input[name="temperature"]',
    maxTokensInput: 'input[name="max_tokens"]',
    systemPromptTextarea: 'textarea[name="system_prompt"]',
    fileContextTextarea: 'textarea[name="file_context"]',
    messageInput: 'textarea[name="message"]',
    sendButton: 'button[type="submit"]',
    clearChatButton: 'button:has-text("Clear Chat")',
    chatMessages: '[data-test="chat-messages"]',
    streamingIndicator: '[data-test="streaming"]',
  },

  // Dashboard
  dashboard: {
    healthStatus: '[data-test="health-status"]',
    operationsChart: '[data-test="operations-chart"]',
    latencyChart: '[data-test="latency-chart"]',
    adapterList: '[data-test="adapter-list"]',
  },

  // Investigations
  investigations: {
    searchInput: 'input[name="search"]',
    typeFilter: 'select[name="type"]',
    newButton: '[data-test="new-investigation"]',
    resultsList: '[data-test="results-list"]',
    investigationCard: '[data-test="investigation-card"]',
  },

  // Common
  common: {
    loadingSpinner: '[data-test="loading"]',
    errorAlert: '[data-test="error-alert"]',
    successAlert: '[data-test="success-alert"]',
    modal: '[data-test="modal"]',
    modalClose: '[data-test="modal-close"]',
  },
};
