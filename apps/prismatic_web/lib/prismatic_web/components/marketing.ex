defmodule PrismaticWeb.Components.Marketing do
  @moduledoc """
  Marketing components for the Prismatic Platform landing page.

  Provides:
  - Flowbite carousel component with full accessibility
  - Responsive design with mobile and desktop support
  - ARIA compliant navigation and indicators
  - SSR-compatible LiveView integration
  - Image lazy loading optimization

  ## Accessibility Features
  - ARIA roles and labels for screen readers
  - Keyboard navigation support (arrow keys, tab)
  - Focus indicators for keyboard users
  - Semantic HTML structure
  - Touch/swipe gesture support

  ## Usage

      <Marketing.carousel items={@carousel_items} />

  Where items is a list of maps with:
  - :id - unique identifier
  - :quote - main quote text
  - :sub - subtitle/description
  - :href - target route
  - :img - image path
  - :aria - aria-label for the link
  """
  use Phoenix.Component
  import PrismaticWeb.CoreComponents

  @doc """
  Renders a Flowbite carousel component with principles navigation.

  ## Examples

      <.carousel items={[
        %{
          id: "blackboard",
          quote: "Sdílená paměť agentů je zákon.",
          sub: "Blackboard drží realitu pohromadě, zbytek je šum.",
          href: "/blackboard",
          img: "/images/landing/blackboard.jpg",
          aria: "Přejít na Blackboard"
        }
      ]} />

  ## Attributes

  - items: List of carousel items (required)
  - id: Custom carousel ID (optional, defaults to "prismatic-carousel")
  """
  attr :items, :list, required: true, doc: "List of carousel item maps"
  attr :id, :string, default: "prismatic-carousel", doc: "Carousel container ID"

  def carousel(assigns) do
    ~H"""
    <section
      id={@id}
      class="relative w-full py-24 bg-gradient-to-br from-slate-50 via-indigo-50 to-purple-50 dark:from-gray-900 dark:via-indigo-900 dark:to-purple-900"
      role="region"
      aria-roledescription="carousel"
      aria-label="Prismatic Platform Core Principles"
    >
      <div class="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
        <!-- Section Header -->
        <div class="text-center mb-16">
          <h2 class="text-4xl sm:text-5xl lg:text-6xl font-bold text-gray-900 dark:text-white mb-6">
            Nine Core
            <span class="block text-indigo-600 dark:text-indigo-400">Principles</span>
          </h2>
          <p class="text-xl text-gray-600 dark:text-gray-300 max-w-3xl mx-auto">
            Foundation pillars driving the Prismatic Platform architecture and philosophy
          </p>
        </div>

        <!-- Carousel Container -->
        <div class="relative" data-carousel="slide">
          <!-- Carousel Wrapper -->
          <div class="relative h-96 overflow-hidden rounded-3xl shadow-2xl bg-white dark:bg-gray-800">
            <%= for {item, index} <- Enum.with_index(@items) do %>
              <div
                class={[
                  "duration-700 ease-in-out absolute inset-0 transition-all transform",
                  if(index == 0, do: "block", else: "hidden")
                ]}
                data-carousel-item={if index == 0, do: "active", else: ""}
              >
                <!-- Slide Content -->
                <div class="grid grid-cols-1 md:grid-cols-2 h-full">
                  <!-- Image Column -->
                  <div class="relative overflow-hidden bg-gradient-to-br from-indigo-600 to-purple-700">
                    <%= if item[:img] do %>
                      <img
                        src={item.img}
                        alt={item.quote}
                        loading={if index < 2, do: "eager", else: "lazy"}
                        class="w-full h-full object-cover opacity-80 hover:opacity-100 transition-opacity duration-300"
                      />
                    <% else %>
                      <!-- Fallback gradient if image not available -->
                      <div class="w-full h-full bg-gradient-to-br from-indigo-600 via-purple-600 to-blue-700 flex items-center justify-center">
                        <svg
                          class="w-32 h-32 text-white/20"
                          fill="none"
                          viewBox="0 0 24 24"
                          stroke="currentColor"
                        >
                          <path
                            stroke-linecap="round"
                            stroke-linejoin="round"
                            stroke-width="1"
                            d="M13 10V3L4 14h7v7l9-11h-7z"
                          />
                        </svg>
                      </div>
                    <% end %>
                    <!-- Overlay Gradient -->
                    <div class="absolute inset-0 bg-gradient-to-t from-black/40 to-transparent"></div>
                  </div>
                  <!-- Text Content Column -->
                  <div class="flex flex-col justify-center p-8 md:p-12 bg-white dark:bg-gray-800">
                    <!-- Principle Number -->
                    <div class="inline-block w-12 h-12 rounded-full bg-indigo-100 dark:bg-indigo-900 text-indigo-600 dark:text-indigo-400 font-bold text-xl flex items-center justify-center mb-6">
                      <%= index + 1 %>
                    </div>
                    <!-- Quote -->
                    <blockquote class="text-3xl md:text-4xl font-bold text-gray-900 dark:text-white mb-6 leading-tight">
                      "<%= item.quote %>"
                    </blockquote>
                    <!-- Subtitle -->
                    <p class="text-lg text-gray-600 dark:text-gray-300 mb-8 leading-relaxed">
                      <%= item.sub %>
                    </p>
                    <!-- CTA Button -->
                    <.link
                      navigate={item.href}
                      aria-label={item[:aria] || "Navigate to #{item.id}"}
                      class="inline-flex items-center justify-center px-6 py-3 text-base font-semibold text-white bg-gradient-to-r from-indigo-600 to-purple-600 hover:from-indigo-700 hover:to-purple-700 rounded-xl shadow-lg transform hover:scale-105 transition-all duration-300 focus:ring-4 focus:ring-indigo-500/50 focus:outline-none"
                    >
                      Explore <%= String.capitalize(item.id) %>
                      <svg
                        class="w-5 h-5 ml-2"
                        fill="none"
                        viewBox="0 0 24 24"
                        stroke="currentColor"
                      >
                        <path
                          stroke-linecap="round"
                          stroke-linejoin="round"
                          stroke-width="2"
                          d="M13 7l5 5m0 0l-5 5m5-5H6"
                        />
                      </svg>
                    </.link>
                  </div>
                </div>
              </div>
            <% end %>
          </div>
          <!-- Slider Indicators (Dots) -->
          <div
            class="absolute z-30 flex -translate-x-1/2 bottom-8 left-1/2 space-x-3"
            role="group"
            aria-label="Carousel pagination"
          >
            <%= for {_item, index} <- Enum.with_index(@items) do %>
              <button
                type="button"
                class={
                  "w-3 h-3 rounded-full transition-all duration-300 focus:ring-4 focus:ring-white focus:outline-none " <>
                    if index == 0 do
                      "bg-white"
                    else
                      "bg-white/50 hover:bg-white/80"
                    end
                }
                aria-current={if index == 0, do: "true", else: "false"}
                aria-label={"Slide #{index + 1}"}
                data-carousel-slide-to={index}
              >
              </button>
            <% end %>
          </div>
          <!-- Slider Controls -->
          <!-- Previous Button -->
          <button
            type="button"
            class="absolute top-0 start-0 z-30 flex items-center justify-center h-full px-4 cursor-pointer group focus:outline-none focus:ring-4 focus:ring-white/50"
            data-carousel-prev
            aria-label="Previous slide"
          >
            <span class="inline-flex items-center justify-center w-10 h-10 rounded-full bg-white/30 dark:bg-gray-800/30 group-hover:bg-white/50 dark:group-hover:bg-gray-800/60 group-focus:ring-4 group-focus:ring-white dark:group-focus:ring-gray-800/70 backdrop-blur-sm">
              <svg
                class="w-4 h-4 text-white dark:text-gray-800 rtl:rotate-180"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 6 10"
              >
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="M5 1 1 5l4 4"
                />
              </svg>
              <span class="sr-only">Previous</span>
            </span>
          </button>
          <!-- Next Button -->
          <button
            type="button"
            class="absolute top-0 end-0 z-30 flex items-center justify-center h-full px-4 cursor-pointer group focus:outline-none focus:ring-4 focus:ring-white/50"
            data-carousel-next
            aria-label="Next slide"
          >
            <span class="inline-flex items-center justify-center w-10 h-10 rounded-full bg-white/30 dark:bg-gray-800/30 group-hover:bg-white/50 dark:group-hover:bg-gray-800/60 group-focus:ring-4 group-focus:ring-white dark:group-focus:ring-gray-800/70 backdrop-blur-sm">
              <svg
                class="w-4 h-4 text-white dark:text-gray-800 rtl:rotate-180"
                aria-hidden="true"
                xmlns="http://www.w3.org/2000/svg"
                fill="none"
                viewBox="0 0 6 10"
              >
                <path
                  stroke="currentColor"
                  stroke-linecap="round"
                  stroke-linejoin="round"
                  stroke-width="2"
                  d="m1 9 4-4-4-4"
                />
              </svg>
              <span class="sr-only">Next</span>
            </span>
          </button>
        </div>
        <!-- Keyboard Navigation Hint -->
        <div class="mt-8 text-center">
          <p class="text-sm text-gray-500 dark:text-gray-400">
            <kbd class="px-2 py-1 text-xs font-semibold text-gray-800 bg-gray-100 border border-gray-200 rounded-lg dark:bg-gray-600 dark:text-gray-100 dark:border-gray-500">
              ←
            </kbd>
            <kbd class="px-2 py-1 text-xs font-semibold text-gray-800 bg-gray-100 border border-gray-200 rounded-lg dark:bg-gray-600 dark:text-gray-100 dark:border-gray-500">
              →
            </kbd>
            Use arrow keys to navigate
          </p>
        </div>
      </div>
    </section>
    """
  end
end
