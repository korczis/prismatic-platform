/**
 * Commit Browser JavaScript Hooks
 *
 * Provides:
 * - CommitMarkdownRenderer: Renders commit message markdown using marked.js
 * - CopyToClipboardHook: Copies text to clipboard via server push events
 */

import { marked } from 'marked';

// Configure marked for safe rendering
marked.setOptions({
  gfm: true,
  breaks: true,
});

/**
 * CommitMarkdownRenderer
 *
 * Reads raw markdown from data-content attribute and renders it as HTML
 * using marked.js. Falls back to plain text on error.
 *
 * Usage:
 *   <div phx-hook="CommitMarkdownRenderer" data-content="## Hello" id="md-1">
 *     <pre>fallback plain text</pre>
 *   </div>
 */
const CommitMarkdownRenderer = {
  mounted() {
    this.renderMarkdown();
  },

  updated() {
    this.renderMarkdown();
  },

  renderMarkdown() {
    const content = this.el.dataset.content;

    if (!content || content.trim() === '') {
      return;
    }

    try {
      const html = marked.parse(content);
      this.el.innerHTML = html;
    } catch (_error) {
      // Keep the fallback <pre> content on parse failure
    }
  },
};

/**
 * CopyToClipboardHook
 *
 * Listens for a "copy_to_clipboard" push event from the server and writes
 * the provided text to the system clipboard. Shows a brief visual feedback
 * by swapping the button title.
 *
 * Usage:
 *   <button phx-hook="CopyToClipboardHook" id="copy-btn" title="Copy">
 *     ...
 *   </button>
 *
 * Server push:
 *   push_event(socket, "copy_to_clipboard", %{text: "value"})
 */
const CopyToClipboardHook = {
  mounted() {
    this.handleEvent('copy_to_clipboard', ({ text }) => {
      if (!text) {
        return;
      }

      navigator.clipboard
        .writeText(text)
        .then(() => {
          const originalTitle = this.el.title;
          this.el.title = 'Copied!';
          setTimeout(() => {
            this.el.title = originalTitle;
          }, 2000);
        })
        .catch(() => {
          // Fallback for older browsers
          const textarea = document.createElement('textarea');
          textarea.value = text;
          textarea.style.position = 'fixed';
          textarea.style.opacity = '0';
          document.body.appendChild(textarea);
          textarea.select();
          document.execCommand('copy');
          document.body.removeChild(textarea);
        });
    });
  },
};

export { CommitMarkdownRenderer, CopyToClipboardHook };
