import { Page, expect } from '@playwright/test';
import { selectors, routes } from './test-data';

/**
 * Base page object with common functionality
 */
export class BasePage {
  constructor(protected page: Page) {}

  async goto(path: string) {
    await this.page.goto(path);
  }

  async waitForPageLoad() {
    await this.page.waitForLoadState('networkidle');
  }

  async expectUrl(path: string) {
    await expect(this.page).toHaveURL(new RegExp(path));
  }

  async expectVisible(selector: string) {
    await expect(this.page.locator(selector)).toBeVisible();
  }

  async expectText(selector: string, text: string) {
    await expect(this.page.locator(selector)).toContainText(text);
  }
}

/**
 * Authentication page object
 */
export class AuthPage extends BasePage {
  async gotoLogin() {
    await this.goto(routes.login);
  }

  async gotoRegister() {
    await this.goto(routes.register);
  }

  async fillEmail(email: string) {
    await this.page.fill(selectors.auth.emailInput, email);
  }

  async fillPassword(password: string) {
    await this.page.fill(selectors.auth.passwordInput, password);
  }

  async fillConfirmPassword(password: string) {
    await this.page.fill(selectors.auth.confirmPasswordInput, password);
  }

  async fillName(name: string) {
    await this.page.fill(selectors.auth.nameInput, name);
  }

  async submitForm() {
    await this.page.click(selectors.auth.submitButton);
  }

  async login(email: string, password: string) {
    await this.gotoLogin();
    await this.fillEmail(email);
    await this.fillPassword(password);
    await this.submitForm();
    await this.waitForPageLoad();
  }

  async register(email: string, password: string, name: string) {
    await this.gotoRegister();
    await this.fillEmail(email);
    await this.fillPassword(password);
    await this.fillConfirmPassword(password);
    await this.fillName(name);
    await this.submitForm();
    await this.waitForPageLoad();
  }

  async expectLoginSuccess() {
    await this.expectUrl(routes.dashboard);
  }

  async expectRegistrationSuccess() {
    // After registration, user should be redirected to dashboard or verification page
    await expect(this.page).toHaveURL(/(dashboard|verify)/);
  }

  async expectLoginError(message?: string) {
    await this.expectVisible(selectors.common.errorAlert);
    if (message) {
      await this.expectText(selectors.common.errorAlert, message);
    }
  }
}

/**
 * Dashboard page object
 */
export class DashboardPage extends BasePage {
  async goto() {
    await super.goto(routes.dashboard);
  }

  async expectDashboardLoaded() {
    await this.waitForPageLoad();
    // Dashboard should have main content visible
    await expect(this.page.locator('main')).toBeVisible();
  }

  async expectHealthStatus() {
    await this.expectVisible(selectors.dashboard.healthStatus);
  }

  async clickInvestigations() {
    await this.page.click(selectors.nav.investigations);
  }

  async clickAdapters() {
    await this.page.click(selectors.nav.adapters);
  }
}

/**
 * Console page object (Code Console / LLM Chat)
 */
export class ConsolePage extends BasePage {
  async goto() {
    await super.goto(routes.console);
  }

  async expectConsoleLoaded() {
    await this.waitForPageLoad();
    await expect(this.page.locator('text=Code Console')).toBeVisible();
  }

  async selectProvider(provider: string) {
    await this.page.selectOption(selectors.console.providerSelect, provider);
  }

  async setModel(model: string) {
    await this.page.fill(selectors.console.modelInput, model);
  }

  async setTemperature(temperature: number) {
    await this.page.fill(selectors.console.temperatureInput, String(temperature));
  }

  async setMaxTokens(tokens: number) {
    await this.page.fill(selectors.console.maxTokensInput, String(tokens));
  }

  async setSystemPrompt(prompt: string) {
    await this.page.fill(selectors.console.systemPromptTextarea, prompt);
  }

  async setFileContext(context: string) {
    await this.page.fill(selectors.console.fileContextTextarea, context);
  }

  async sendMessage(message: string) {
    await this.page.fill(selectors.console.messageInput, message);
    await this.page.click(selectors.console.sendButton);
  }

  async clearChat() {
    await this.page.click(selectors.console.clearChatButton);
  }

  async expectProviderHeader(provider: string) {
    await expect(this.page.locator('body')).toContainText(new RegExp(provider, 'i'));
  }

  async expectModelInHeader(model: string) {
    await expect(this.page.locator('body')).toContainText(model);
  }

  async expectTemperatureInHeader(temp: string) {
    await expect(this.page.locator('body')).toContainText(`Temperature: ${temp}`);
  }
}

/**
 * Investigations page object
 */
export class InvestigationsPage extends BasePage {
  async goto() {
    await super.goto(routes.investigations);
  }

  async gotoNew() {
    await super.goto(routes.newInvestigation);
  }

  async expectInvestigationsLoaded() {
    await this.waitForPageLoad();
    await expect(this.page.locator('main')).toBeVisible();
  }

  async search(query: string) {
    await this.page.fill(selectors.investigations.searchInput, query);
    await this.page.press(selectors.investigations.searchInput, 'Enter');
  }

  async filterByType(type: string) {
    await this.page.selectOption(selectors.investigations.typeFilter, type);
  }

  async clickNewInvestigation() {
    await this.page.click(selectors.investigations.newButton);
  }

  async expectResults() {
    await this.expectVisible(selectors.investigations.resultsList);
  }
}
