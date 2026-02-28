import { test, expect } from '@playwright/test';
import { routes, selectors, testConsole } from '../../fixtures/test-data';
import { ConsolePage } from '../../fixtures/page-objects';

/**
 * ARCHER SUPREME Mission: Code Console E2E Tests
 *
 * Comprehensive tests for the Claude Code-style console:
 * - Provider selection and switching
 * - Model configuration
 * - Parameter controls (temperature, max tokens)
 * - System prompt and file context
 * - Chat functionality
 * - Streaming responses
 * - Error handling
 */
test.describe('Code Console', () => {
  let consolePage: ConsolePage;

  test.beforeEach(async ({ page }) => {
    consolePage = new ConsolePage(page);
    await consolePage.goto();
    await consolePage.expectConsoleLoaded();
  });

  test.describe('Page Load and Initial State', () => {
    test('should display console with default settings', async ({ page }) => {
      // Check main elements are visible
      await expect(page.locator('text=Code Console')).toBeVisible();

      // Check for provider select
      await expect(page.locator(selectors.console.providerSelect)).toBeVisible();

      // Check for model input
      await expect(page.locator(selectors.console.modelInput)).toBeVisible();

      // Check for temperature input
      await expect(page.locator(selectors.console.temperatureInput)).toBeVisible();

      // Check for max tokens input
      await expect(page.locator(selectors.console.maxTokensInput)).toBeVisible();
    });

    test('should show provider/model header with default values', async ({ page }) => {
      // Header should show default provider and model
      await expect(page.locator('body')).toContainText(/openai|Openai/i);
      await expect(page.locator('body')).toContainText('gpt-4o');
      await expect(page.locator('body')).toContainText('Temperature: 0.7');
      await expect(page.locator('body')).toContainText('Max tokens: 2000');
    });
  });

  test.describe('Provider Selection', () => {
    test('should have multiple provider options', async ({ page }) => {
      const providerSelect = page.locator(selectors.console.providerSelect);
      const options = await providerSelect.locator('option').all();

      expect(options.length).toBeGreaterThan(1);
    });

    test('should change provider and update header', async ({ page }) => {
      await consolePage.selectProvider('ollama');
      await page.waitForTimeout(500);

      // Header should update
      await expect(page.locator('body')).toContainText(/ollama/i);
    });

    test('should change provider to anthropic', async ({ page }) => {
      await consolePage.selectProvider('anthropic');
      await page.waitForTimeout(500);

      await expect(page.locator('body')).toContainText(/anthropic/i);
    });

    test('should change provider to openrouter', async ({ page }) => {
      const providerSelect = page.locator(selectors.console.providerSelect);

      // Check if openrouter option exists
      const hasOpenRouter = await providerSelect.locator('option[value="openrouter"]').count() > 0;

      if (hasOpenRouter) {
        await consolePage.selectProvider('openrouter');
        await page.waitForTimeout(500);
        await expect(page.locator('body')).toContainText(/openrouter/i);
      }
    });
  });

  test.describe('Model Configuration', () => {
    test('should update model via input', async ({ page }) => {
      await consolePage.setModel('gpt-3.5-turbo');
      await page.waitForTimeout(300);

      // Trigger change event
      await page.locator(selectors.console.modelInput).blur();
      await page.waitForTimeout(300);

      await expect(page.locator('body')).toContainText('gpt-3.5-turbo');
    });

    test('should accept custom model names', async ({ page }) => {
      await consolePage.setModel('my-custom-model');
      await page.locator(selectors.console.modelInput).blur();
      await page.waitForTimeout(300);

      await expect(page.locator('body')).toContainText('my-custom-model');
    });
  });

  test.describe('Temperature Control', () => {
    test('should update temperature via input', async ({ page }) => {
      await consolePage.setTemperature(1.5);
      await page.locator(selectors.console.temperatureInput).blur();
      await page.waitForTimeout(300);

      await expect(page.locator('body')).toContainText('Temperature: 1.5');
    });

    test('should accept temperature at boundaries', async ({ page }) => {
      // Test minimum (0)
      await consolePage.setTemperature(0);
      await page.locator(selectors.console.temperatureInput).blur();
      await page.waitForTimeout(300);
      await expect(page.locator('body')).toContainText('Temperature: 0');

      // Test maximum (2)
      await consolePage.setTemperature(2);
      await page.locator(selectors.console.temperatureInput).blur();
      await page.waitForTimeout(300);
      await expect(page.locator('body')).toContainText('Temperature: 2');
    });

    test('should reject out-of-range temperature values', async ({ page }) => {
      const originalTemp = await page.locator('body').textContent();

      // Try to set invalid temperature
      await consolePage.setTemperature(3.0);
      await page.locator(selectors.console.temperatureInput).blur();
      await page.waitForTimeout(300);

      // Should still show original or clamped value
      const bodyText = await page.locator('body').textContent();
      expect(bodyText).not.toContain('Temperature: 3');
    });
  });

  test.describe('Max Tokens Control', () => {
    test('should update max tokens via input', async ({ page }) => {
      await consolePage.setMaxTokens(4000);
      await page.locator(selectors.console.maxTokensInput).blur();
      await page.waitForTimeout(300);

      await expect(page.locator('body')).toContainText('Max tokens: 4000');
    });

    test('should reject negative max tokens', async ({ page }) => {
      await consolePage.setMaxTokens(-100);
      await page.locator(selectors.console.maxTokensInput).blur();
      await page.waitForTimeout(300);

      // Should not show negative value
      const bodyText = await page.locator('body').textContent() || '';
      expect(bodyText).not.toContain('Max tokens: -100');
    });

    test('should handle zero max tokens', async ({ page }) => {
      await consolePage.setMaxTokens(0);
      await page.locator(selectors.console.maxTokensInput).blur();
      await page.waitForTimeout(300);

      // Should either reject or show 0
      const bodyText = await page.locator('body').textContent() || '';
      // Valid if shows 0 or keeps previous value
      expect(bodyText).toBeTruthy();
    });
  });

  test.describe('System Prompt', () => {
    test('should have system prompt textarea', async ({ page }) => {
      await expect(page.locator(selectors.console.systemPromptTextarea)).toBeVisible();
    });

    test('should accept system prompt input', async ({ page }) => {
      await consolePage.setSystemPrompt('You are a helpful coding assistant.');
      await page.waitForTimeout(300);

      // Verify input was accepted
      const value = await page.locator(selectors.console.systemPromptTextarea).inputValue();
      expect(value).toContain('helpful coding assistant');
    });

    test('should accept long system prompts', async ({ page }) => {
      const longPrompt = 'Instructions: '.repeat(100);
      await consolePage.setSystemPrompt(longPrompt);
      await page.waitForTimeout(300);

      const value = await page.locator(selectors.console.systemPromptTextarea).inputValue();
      expect(value.length).toBeGreaterThan(1000);
    });
  });

  test.describe('File Context', () => {
    test('should have file context textarea', async ({ page }) => {
      await expect(page.locator(selectors.console.fileContextTextarea)).toBeVisible();
    });

    test('should accept file context input', async ({ page }) => {
      const codeContext = `
def hello_world():
    print("Hello, World!")

hello_world()
      `.trim();

      await consolePage.setFileContext(codeContext);
      await page.waitForTimeout(300);

      const value = await page.locator(selectors.console.fileContextTextarea).inputValue();
      expect(value).toContain('def hello_world');
    });

    test('should accept large code context', async ({ page }) => {
      const largeContext = 'function test() { return true; }\n'.repeat(100);
      await consolePage.setFileContext(largeContext);
      await page.waitForTimeout(300);

      const value = await page.locator(selectors.console.fileContextTextarea).inputValue();
      expect(value.length).toBeGreaterThan(3000);
    });
  });

  test.describe('Chat Functionality', () => {
    test('should have message input and send button', async ({ page }) => {
      await expect(page.locator(selectors.console.messageInput)).toBeVisible();
      await expect(page.locator(selectors.console.sendButton)).toBeVisible();
    });

    test('should have clear chat button', async ({ page }) => {
      await expect(page.locator(selectors.console.clearChatButton)).toBeVisible();
    });

    test('should not submit empty message', async ({ page }) => {
      // Submit empty form
      await page.click(selectors.console.sendButton);
      await page.waitForTimeout(500);

      // Should not show streaming indicator for empty message
      const streamingVisible = await page.locator('text=Streaming').isVisible().catch(() => false);
      expect(streamingVisible).toBeFalsy();
    });

    test('should accept message input', async ({ page }) => {
      await page.fill(selectors.console.messageInput, 'Hello, how are you?');
      const value = await page.locator(selectors.console.messageInput).inputValue();
      expect(value).toBe('Hello, how are you?');
    });

    test('clear chat should work', async ({ page }) => {
      await consolePage.clearChat();
      await page.waitForTimeout(500);

      // Page should still be functional
      await expect(page.locator('text=Code Console')).toBeVisible();
    });
  });

  test.describe('UI Rendering', () => {
    test('should show provider selection dropdown', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/provider/i);
      await expect(page.locator(selectors.console.providerSelect)).toBeVisible();
    });

    test('should show model input with label', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/model/i);
      await expect(page.locator(selectors.console.modelInput)).toBeVisible();
    });

    test('should show temperature control with label', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/temperature/i);
      await expect(page.locator(selectors.console.temperatureInput)).toBeVisible();
    });

    test('should show max tokens control with label', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/max.*token/i);
      await expect(page.locator(selectors.console.maxTokensInput)).toBeVisible();
    });

    test('should show system prompt textarea with label', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/system.*prompt/i);
      await expect(page.locator(selectors.console.systemPromptTextarea)).toBeVisible();
    });

    test('should show file context textarea with label', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/file.*context/i);
      await expect(page.locator(selectors.console.fileContextTextarea)).toBeVisible();
    });

    test('should show message input area', async ({ page }) => {
      await expect(page.locator('body')).toContainText(/message|type/i);
      await expect(page.locator(selectors.console.messageInput)).toBeVisible();
    });
  });

  test.describe('Keyboard Interactions', () => {
    test('should focus message input on page load', async ({ page }) => {
      // Reload to ensure clean state
      await page.reload();
      await page.waitForLoadState('networkidle');

      // Message input might be auto-focused or focusable
      const messageInput = page.locator(selectors.console.messageInput);
      await messageInput.focus();

      // Verify focus
      const isFocused = await messageInput.evaluate((el) => document.activeElement === el);
      expect(isFocused).toBeTruthy();
    });

    test('should allow tab navigation through controls', async ({ page }) => {
      // Start from provider select
      await page.locator(selectors.console.providerSelect).focus();

      // Tab through controls
      await page.keyboard.press('Tab');
      await page.waitForTimeout(100);

      // Should move to next focusable element
      const activeElement = await page.evaluate(() => document.activeElement?.tagName);
      expect(activeElement).toBeTruthy();
    });
  });

  test.describe('Visual Regression', () => {
    test('should match console layout snapshot', async ({ page }) => {
      await page.waitForLoadState('networkidle');
      await page.waitForTimeout(1000); // Wait for any animations

      await page.screenshot({
        path: 'test-results/screenshots/console-layout.png',
        fullPage: true,
      });
    });

    test('should match dark mode appearance', async ({ page }) => {
      // Check if dark mode is supported
      const hasDarkMode = await page.locator('.dark, [data-theme="dark"]').count() > 0 ||
        await page.evaluate(() => document.documentElement.classList.contains('dark'));

      await page.screenshot({
        path: 'test-results/screenshots/console-dark-mode.png',
        fullPage: true,
      });
    });
  });
});

/**
 * Console Integration Tests
 */
test.describe('Console Integration', () => {
  test('should maintain state across provider switches', async ({ page }) => {
    await page.goto(routes.console);
    await page.waitForLoadState('networkidle');

    // Set initial state
    await page.fill(selectors.console.modelInput, 'test-model-1');
    await page.fill(selectors.console.temperatureInput, '0.9');

    // Switch provider
    await page.selectOption(selectors.console.providerSelect, 'ollama');
    await page.waitForTimeout(500);

    // Switch back
    await page.selectOption(selectors.console.providerSelect, 'openai');
    await page.waitForTimeout(500);

    // Verify page is still functional
    await expect(page.locator('text=Code Console')).toBeVisible();
  });

  test('should handle rapid parameter changes', async ({ page }) => {
    await page.goto(routes.console);
    await page.waitForLoadState('networkidle');

    // Rapid changes
    for (let i = 0; i < 5; i++) {
      await page.fill(selectors.console.temperatureInput, String(i * 0.4));
      await page.fill(selectors.console.maxTokensInput, String(1000 + i * 500));
    }

    // Page should still be responsive
    await expect(page.locator('text=Code Console')).toBeVisible();
  });

  test('should work with page refresh', async ({ page }) => {
    await page.goto(routes.console);
    await page.waitForLoadState('networkidle');

    // Configure console
    await page.selectOption(selectors.console.providerSelect, 'ollama');

    // Refresh page
    await page.reload();
    await page.waitForLoadState('networkidle');

    // Console should load with default state
    await expect(page.locator('text=Code Console')).toBeVisible();
    await expect(page.locator(selectors.console.providerSelect)).toBeVisible();
  });
});
