# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule SparklineWeb.Auth.LogInLive do
  @moduledoc """
  LiveView for the user login page.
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
      <!-- Left Side - Authentication Form -->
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
              Welcome back
            </h2>
            <p class="mt-2 text-center text-sm text-gray-600">
              Sign in to continue to your account
            </p>
          </div>
          
    <!-- Authentication Form -->
          <form action="/auth/session" method="post" class="mt-8 space-y-6">
            <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
            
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
                autocomplete="current-password"
                class="w-full px-3 py-2 border border-gray-300 rounded-lg focus:ring-2 focus:ring-red-500 focus:border-transparent transition-colors text-gray-900 placeholder-gray-400"
                aria-label="Password"
                aria-required="true"
              />
            </div>
            
    <!-- Remember Me & Forgot Password -->
            <div class="flex items-center justify-between">
              <div class="flex items-center">
                <input
                  id="remember-me"
                  name="remember-me"
                  type="checkbox"
                  class="h-4 w-4 text-red-600 focus:ring-red-500 border-gray-300 rounded"
                />
                <label for="remember-me" class="ml-2 block text-sm text-gray-700">
                  Remember me
                </label>
              </div>

              <div class="text-sm">
                <a
                  href="/auth/forgot-password"
                  class="font-medium text-red-600 hover:text-red-500 transition-colors"
                >
                  Forgot password?
                </a>
              </div>
            </div>
            
    <!-- Submit Button -->
            <button
              type="submit"
              class="w-full bg-red-600 text-white py-3 rounded-lg hover:bg-red-700 transition-colors font-medium focus:outline-none focus:ring-2 focus:ring-offset-2 focus:ring-red-500"
            >
              Sign in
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
          
    <!-- Sign Up Link -->
          <p class="text-center text-sm text-gray-600">
            Don't have an account?
            <.link
              navigate="/auth/sign-up"
              class="font-medium text-red-600 hover:text-red-500 transition-colors"
            >
              Sign up
            </.link>
          </p>
        </div>
      </div>
      
    <!-- Right Side - Branding (Hidden on mobile) -->
      <div class="hidden lg:flex flex-1 bg-gradient-to-br from-gray-50 to-gray-100 items-center justify-center p-12">
        <div class="max-w-lg">
          <h3 class="text-4xl font-bold text-gray-900 mb-6">
            Know before you post.
          </h3>
          <p class="text-lg text-gray-600 leading-relaxed mb-8">
            Get AI-powered content analysis that tells you exactly whether to post—and why.
            Make confident decisions with actionable verdicts in seconds.
          </p>
          
    <!-- Feature List -->
          <div class="space-y-4">
            <div class="flex items-start">
              <svg
                class="w-5 h-5 mr-3 mt-0.5 flex-shrink-0 text-green-500"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-gray-700">Instant content analysis</span>
            </div>
            <div class="flex items-start">
              <svg
                class="w-5 h-5 mr-3 mt-0.5 flex-shrink-0 text-green-500"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-gray-700">Clear post/don't post verdicts</span>
            </div>
            <div class="flex items-start">
              <svg
                class="w-5 h-5 mr-3 mt-0.5 flex-shrink-0 text-green-500"
                fill="currentColor"
                viewBox="0 0 20 20"
              >
                <path
                  fill-rule="evenodd"
                  d="M16.707 5.293a1 1 0 010 1.414l-8 8a1 1 0 01-1.414 0l-4-4a1 1 0 011.414-1.414L8 12.586l7.293-7.293a1 1 0 011.414 0z"
                  clip-rule="evenodd"
                />
              </svg>
              <span class="text-gray-700">Actionable improvement tips</span>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
