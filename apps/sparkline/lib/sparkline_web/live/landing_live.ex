# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule SparklineWeb.LandingLive do
  @moduledoc """
  LiveView for the Sparkline landing page.
  """
  use SparklineWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-base-100">
      <!-- Hero Section -->
      <div class="hero min-h-[70vh] bg-gradient-to-b from-base-300 to-base-100">
        <div class="hero-content text-center">
          <div class="max-w-md">
            <h1 class="text-6xl font-black text-primary mb-2">SPARKLINE</h1>
            <p class="text-xl font-semibold text-primary mb-6">Instant Content Verdicts</p>
            <p class="py-4 text-lg text-base-content">
              Stop guessing. Get decisive verdicts on your content's viral potential.
              Our AI delivers clear yes/no decisions in seconds, not suggestions.
            </p>
            <div class="flex gap-4 justify-center">
              <a href="/auth/sign-up" class="btn btn-primary btn-lg">Get Your Verdict</a>
              <a href="/auth/log-in" class="btn btn-outline btn-lg">Log In</a>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Features Section -->
      <div class="py-16 px-4 bg-base-200">
        <div class="max-w-6xl mx-auto">
          <h2 class="text-4xl font-bold text-center mb-12">No More Guessing Games</h2>
          <div class="grid md:grid-cols-3 gap-8">
            <div class="card bg-base-100 border border-base-300">
              <div class="card-body">
                <h3 class="card-title text-primary">Binary Verdicts</h3>
                <p class="text-base-content">
                  Post or don't post. Clear decisions, not vague suggestions. Know exactly what to do.
                </p>
              </div>
            </div>
            <div class="card bg-base-100 border border-base-300">
              <div class="card-body">
                <h3 class="card-title text-primary">5-Second Analysis</h3>
                <p class="text-base-content">
                  Upload. Analyze. Verdict. No waiting, no fluff. Get your answer instantly.
                </p>
              </div>
            </div>
            <div class="card bg-base-100 border border-base-300">
              <div class="card-body">
                <h3 class="card-title text-primary">Viral Probability</h3>
                <p class="text-base-content">
                  Know your content's exact viral potential. No hopes, just hard numbers.
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Pricing Section -->
      <div class="py-16 px-4 bg-base-100">
        <div class="max-w-6xl mx-auto">
          <h2 class="text-3xl font-bold text-center mb-12">Simple, Transparent Pricing</h2>
          <div class="grid md:grid-cols-3 gap-8">
            <!-- Free Plan -->
            <div class="card bg-base-100">
              <div class="card-body">
                <h3 class="text-xl font-bold">Free</h3>
                <div class="text-3xl font-bold text-primary my-4">
                  $0<span class="text-base font-normal">/month</span>
                </div>
                <ul class="space-y-2 mb-6">
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    10 analyses per month
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Basic features
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Community support
                  </li>
                </ul>
                <a href="/auth/sign-up" class="btn btn-outline btn-block">Start Free</a>
              </div>
            </div>
            
    <!-- Pro Plan -->
            <div class="card bg-base-100 border-2 border-primary">
              <div class="card-body">
                <div class="badge badge-primary">Most Popular</div>
                <h3 class="text-xl font-bold">Pro</h3>
                <div class="text-3xl font-bold text-primary my-4">
                  $29<span class="text-base font-normal">/month</span>
                </div>
                <ul class="space-y-2 mb-6">
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    500 analyses per month
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Advanced features
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Priority support
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    API access
                  </li>
                </ul>
                <a href="/auth/sign-up" class="btn btn-primary btn-block">Get Pro</a>
              </div>
            </div>
            
    <!-- Enterprise Plan -->
            <div class="card bg-base-100">
              <div class="card-body">
                <h3 class="text-xl font-bold">Enterprise</h3>
                <div class="text-3xl font-bold text-primary my-4">Custom</div>
                <ul class="space-y-2 mb-6">
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Unlimited analyses
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Custom integrations
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    Dedicated support
                  </li>
                  <li class="flex items-center">
                    <svg class="w-5 h-5 text-success mr-2" fill="currentColor" viewBox="0 0 20 20">
                      <path
                        fill-rule="evenodd"
                        d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                        clip-rule="evenodd"
                      >
                      </path>
                    </svg>
                    SLA guarantees
                  </li>
                </ul>
                <a href="/auth/sign-up" class="btn btn-outline btn-block">Contact Sales</a>
              </div>
            </div>
          </div>
        </div>
      </div>
      
    <!-- CTA Section -->
      <div class="py-16 px-4 bg-gradient-to-t from-base-300 to-base-100">
        <div class="max-w-4xl mx-auto text-center">
          <h2 class="text-4xl font-bold mb-6">Stop Wasting Content</h2>
          <p class="text-xl mb-8 text-base-content">
            Every post without a verdict is a gamble. Start winning.
          </p>
          <div class="flex gap-4 justify-center">
            <a href="/auth/sign-up" class="btn btn-primary btn-lg">Get Your First Verdict</a>
            <a href="/auth/log-in" class="btn btn-outline btn-lg">Log In</a>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
