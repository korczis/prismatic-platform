# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule SparklineWeb.Auth.SignUpLive do
  @moduledoc """
  LiveView for the user registration page.
  """
  use SparklineWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <!-- Split-Screen Authentication Layout - Clean Prismatic Design -->
    <div class="min-h-screen flex">
      <!-- Left Side - Registration Form -->
      <div class="flex-1 flex items-center justify-center bg-white px-6 py-12 lg:px-8">
        <div class="w-full max-w-md space-y-8">
          <!-- Header with Logo -->
          <div>
            <!-- Logo -->
            <a href="/" class="flex items-center gap-3 justify-center mb-8">
              <div class="w-10 h-10 rounded-lg bg-red-600 flex items-center justify-center">
                <svg class="w-5 h-5 text-white" fill="currentColor" viewBox="0 0 24 24">
                  <path d="M7 2v11h3v9l7-12h-4l4-8z" />
                </svg>
              </div>
              <span class="text-2xl font-bold text-gray-900">Verdict</span>
            </a>
            
    <!-- Page Title -->
            <h2 class="text-center text-3xl font-bold tracking-tight text-gray-900">
              Create your account
            </h2>
            <p class="mt-2 text-center text-sm text-gray-600">
              Start analyzing your content with AI
            </p>
          </div>
          
    <!-- Registration Form -->
          <form action="/auth/register" method="post" class="mt-8 space-y-6">
            <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
            
    <!-- Name Input (Optional but good UX) -->
            <div>
              <label for="name" class="block text-sm font-medium text-gray-700 mb-1">
                Full name
              </label>
              <input
                type="text"
                id="name"
                name="name"
                placeholder="John Doe"
                autocomplete="name"
                class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent transition-colors text-gray-900 placeholder-gray-400"
                aria-label="Full name"
              />
            </div>
            
    <!-- Email Input -->
            <div>
              <label for="email" class="block text-sm font-medium text-gray-700 mb-1">
                Email address
              </label>
              <input
                type="email"
                id="email"
                name="email"
                placeholder="you@example.com"
                required
                autocomplete="email"
                class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent transition-colors text-gray-900 placeholder-gray-400"
                aria-label="Email address"
                aria-required="true"
              />
            </div>
            
    <!-- Password Input -->
            <div>
              <label for="password" class="block text-sm font-medium text-gray-700 mb-1">
                Password
              </label>
              <input
                type="password"
                id="password"
                name="password"
                placeholder="••••••••"
                required
                autocomplete="new-password"
                class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent transition-colors text-gray-900 placeholder-gray-400"
                aria-label="Password"
                aria-required="true"
              />
              <p class="mt-1 text-xs text-gray-500">
                Must be at least 8 characters
              </p>
            </div>
            
    <!-- Terms and Conditions -->
            <div class="flex items-start">
              <input
                id="terms"
                name="terms"
                type="checkbox"
                required
                class="h-4 w-4 mt-0.5 text-red-600 focus:ring-red-500 border-gray-300 rounded"
                aria-required="true"
              />
              <label for="terms" class="ml-2 block text-sm text-gray-700">
                I agree to the
                <a href="/terms" class="text-red-600 hover:text-red-500 transition-colors">
                  Terms of Service
                </a>
                and
                <a href="/privacy" class="text-red-600 hover:text-red-500 transition-colors">
                  Privacy Policy
                </a>
              </label>
            </div>
            
    <!-- Submit Button -->
            <button
              type="submit"
              class="w-full bg-red-600 text-white py-3 rounded-lg hover:bg-red-700 transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
            >
              Create account
            </button>
          </form>
          
    <!-- Divider -->
          <div class="relative mt-6">
            <div class="absolute inset-0 flex items-center" aria-hidden="true">
              <div class="w-full border-t border-gray-300"></div>
            </div>
            <div class="relative flex justify-center text-sm">
              <span class="bg-white px-2 text-gray-500">Or</span>
            </div>
          </div>
          
    <!-- Sign In Link -->
          <p class="text-center text-sm text-gray-600">
            Already have an account?
            <.link
              navigate="/auth/log-in"
              class="font-medium text-red-600 hover:text-red-500 transition-colors"
            >
              Sign in
            </.link>
          </p>
        </div>
      </div>
      
    <!-- Right Side - Branding (Hidden on mobile) -->
      <div class="hidden lg:flex flex-1 bg-gradient-to-br from-gray-50 to-gray-100 items-center justify-center p-12">
        <div class="max-w-lg">
          <h3 class="text-4xl font-bold text-gray-900 mb-6">
            Join thousands making smarter content decisions
          </h3>
          <p class="text-lg text-gray-600 leading-relaxed mb-8">
            Start using AI to analyze your content before you post.
            Get clear verdicts and actionable insights in seconds.
          </p>
          
    <!-- Stats/Trust Indicators -->
          <div class="grid grid-cols-3 gap-6 mb-8">
            <div>
              <div class="text-3xl font-bold text-gray-900">10K+</div>
              <div class="text-sm text-gray-600">Active users</div>
            </div>
            <div>
              <div class="text-3xl font-bold text-gray-900">1M+</div>
              <div class="text-sm text-gray-600">Posts analyzed</div>
            </div>
            <div>
              <div class="text-3xl font-bold text-gray-900">99%</div>
              <div class="text-sm text-gray-600">Accuracy rate</div>
            </div>
          </div>
          
    <!-- Security Badge -->
          <div class="flex items-center text-sm text-gray-600">
            <svg class="w-4 h-4 mr-2 text-green-500" fill="currentColor" viewBox="0 0 20 20">
              <path
                fill-rule="evenodd"
                d="M2.166 4.999A11.954 11.954 0 0010 1.944 11.954 11.954 0 0017.834 5c.11.65.166 1.32.166 2.001 0 5.225-3.34 9.67-8 11.317C5.34 16.67 2 12.225 2 7c0-.682.057-1.35.166-2.001zm11.541 3.708a1 1 0 00-1.414-1.414L9 10.586 7.707 9.293a1 1 0 00-1.414 1.414l2 2a1 1 0 001.414 0l4-4z"
                clip-rule="evenodd"
              />
            </svg>
            Your data is encrypted and secure
          </div>
        </div>
      </div>
    </div>
    """
  end
end
