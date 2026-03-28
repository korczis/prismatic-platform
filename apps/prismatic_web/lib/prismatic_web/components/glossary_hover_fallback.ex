defmodule PrismaticWeb.GlossaryHoverFallback do
  @moduledoc """
  Fallback component for glossary hover when LiveView is not available.

  Provides graceful degradation for:
  - Static pages without LiveView
  - JavaScript-disabled environments
  - SES lockdown scenarios (MetaMask extension)
  - Mobile devices with limited bandwidth

  Uses minimal JavaScript with progressive enhancement approach.
  """

  use Phoenix.Component

  @doc """
  Renders the glossary hover fallback card for non-LiveView pages.

  Uses minimal JavaScript with progressive enhancement to provide
  hover card functionality when LiveView is not available.
  """
  @spec render(map()) :: Phoenix.LiveView.Rendered.t()
  def render(assigns) do
    ~H"""
    <!-- Minimal glossary hover fallback for non-LiveView pages -->
    <div id="glossary-hover-fallback" class="hidden fixed top-0 left-0 z-50 pointer-events-none">
      <div class="glossary-hover-card transform transition-all duration-200 ease-out">
        <!-- Simple card structure for fallback -->
        <div class="absolute inset-0 bg-gray-900/80 backdrop-blur-md rounded-lg border border-gray-700/50"></div>
        <div class="relative p-4 max-w-sm">
          <div class="flex items-start justify-between mb-2">
            <h3 class="text-white font-semibold text-sm leading-tight pr-2" id="fallback-title">
              Loading...
            </h3>
          </div>
          <p class="text-gray-300 text-xs leading-relaxed mb-3" id="fallback-description">
            Loading glossary term...
          </p>
          <div class="flex items-center justify-between">
            <span class="text-xs font-medium text-gray-400" id="fallback-complexity"></span>
            <a
              href="/hub/glossary"
              id="fallback-link"
              class="text-blue-400 hover:text-blue-300 text-xs font-medium pointer-events-auto"
            >
              Learn more →
            </a>
          </div>
        </div>
        <div class="absolute -bottom-2 left-6 w-4 h-4 bg-gray-900/80 backdrop-blur-md border-r border-b border-gray-700/50 transform rotate-45">
        </div>
      </div>
    </div>

    <script type="module">
      // Minimal fallback hover implementation
      // Only runs when LiveView is not available

      if (!window.liveSocket || !window.liveSocket.isConnected()) {
        const fallbackCard = document.getElementById('glossary-hover-fallback');
        const fallbackTitle = document.getElementById('fallback-title');
        const fallbackDescription = document.getElementById('fallback-description');
        const fallbackComplexity = document.getElementById('fallback-complexity');
        const fallbackLink = document.getElementById('fallback-link');

        let currentTimeout = null;

        // Simple term data cache
        const termCache = new Map();

        function showFallbackCard(slug, event) {
          // Position card
          const x = event.pageX + 15;
          const y = event.pageY + 15;

          fallbackCard.style.left = x + 'px';
          fallbackCard.style.top = y + 'px';
          fallbackCard.classList.remove('hidden');

          // Check cache first
          if (termCache.has(slug)) {
            populateCard(termCache.get(slug), slug);
            return;
          }

          // Show loading state
          fallbackTitle.textContent = 'Loading...';
          fallbackDescription.textContent = 'Loading glossary term...';
          fallbackComplexity.textContent = '';
          fallbackLink.href = `/glossary/${slug}`;

          // Fetch term data
          fetch(`/api/v1/glossary/terms/${slug}`, {
            method: 'GET',
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json'
            }
          })
          .then(response => response.json())
          .then(data => {
            termCache.set(slug, data);
            populateCard(data, slug);
          })
          .catch(error => {
            console.warn('[GlossaryFallback] Failed to load term:', error);
            populateCard({
              title: 'Error Loading Term',
              description: 'Unable to load glossary term. Click to view full page.',
              complexity: null,
              error: true
            }, slug);
          });
        }

        function populateCard(data, slug) {
          fallbackTitle.textContent = data.title || 'Unknown Term';
          fallbackDescription.textContent = truncateText(data.description || '', 100);
          fallbackComplexity.textContent = formatComplexity(data.complexity);
          fallbackLink.href = `/glossary/${slug}`;

          if (data.error) {
            fallbackCard.classList.add('border-red-500/50');
          } else {
            fallbackCard.classList.remove('border-red-500/50');
          }
        }

        function hideFallbackCard() {
          fallbackCard.classList.add('hidden');
        }

        function formatComplexity(complexity) {
          const map = {
            'basic': '●○○○ Basic',
            'intermediate': '●●○○ Intermediate',
            'advanced': '●●●○ Advanced',
            'expert': '●●●● Expert'
          };
          return map[complexity] || '';
        }

        function truncateText(text, maxLength) {
          if (text.length <= maxLength) return text;
          return text.slice(0, maxLength).trim() + '...';
        }

        // Event delegation for glossary links
        document.addEventListener('mouseenter', (e) => {
          const link = e.target.closest('[data-glossary-hover]');
          if (link) {
            const slug = link.getAttribute('data-glossary-hover');
            if (slug) {
              clearTimeout(currentTimeout);
              showFallbackCard(slug, e);
            }
          }
        }, true);

        document.addEventListener('mouseleave', (e) => {
          const link = e.target.closest('[data-glossary-hover]');
          if (link) {
            currentTimeout = setTimeout(hideFallbackCard, 150);
          }
        }, true);

        // Prevent hiding when moving to card
        fallbackCard.addEventListener('mouseenter', () => {
          clearTimeout(currentTimeout);
        });

        fallbackCard.addEventListener('mouseleave', () => {
          hideFallbackCard();
        });

        // ESC key to close
        document.addEventListener('keydown', (e) => {
          if (e.key === 'Escape') {
            hideFallbackCard();
          }
        });
      }
    </script>
    """
  end
end
