# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule SparklineWeb.App.SettingsLive do
  @moduledoc """
  LiveView for managing workspace and account settings.
  """
  use SparklineWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:active_tab, :settings)
      |> assign(:page_title, "Settings - Sparkline")

    {:ok, socket, layout: {SparklineWeb.Layouts, :app}}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="space-y-6">
      <h1 class="text-3xl font-bold">Settings</h1>
      
    <!-- Profile Settings -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Profile Information</h2>

          <form class="space-y-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text">Name</span>
              </label>
              <input type="text" value="John Doe" class="input input-bordered" />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text">Email</span>
              </label>
              <input type="email" value="john@example.com" class="input input-bordered" />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text">Company</span>
              </label>
              <input type="text" placeholder="Optional" class="input input-bordered" />
            </div>

            <div class="pt-2">
              <button class="btn btn-primary">Save Changes</button>
            </div>
          </form>
        </div>
      </div>
      
    <!-- Password Settings -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Change Password</h2>

          <form class="space-y-4">
            <div class="form-control">
              <label class="label">
                <span class="label-text">Current Password</span>
              </label>
              <input type="password" class="input input-bordered" />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text">New Password</span>
              </label>
              <input type="password" class="input input-bordered" />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text">Confirm New Password</span>
              </label>
              <input type="password" class="input input-bordered" />
            </div>

            <div class="pt-2">
              <button class="btn btn-primary">Update Password</button>
            </div>
          </form>
        </div>
      </div>
      
    <!-- API Settings -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">API Keys</h2>

          <div class="alert alert-info mb-4">
            <svg
              xmlns="http://www.w3.org/2000/svg"
              fill="none"
              viewBox="0 0 24 24"
              class="stroke-current shrink-0 w-6 h-6"
            >
              <path
                stroke-linecap="round"
                stroke-linejoin="round"
                stroke-width="2"
                d="M13 16h-1v-4h-1m1-4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"
              >
              </path>
            </svg>
            <span>Upgrade to Pro plan to access API features</span>
          </div>

          <div class="bg-base-100 p-4 rounded-lg">
            <p class="text-base-content opacity-50 text-center">No API keys generated</p>
          </div>

          <div class="mt-4">
            <button class="btn btn-outline" disabled>Generate New API Key</button>
          </div>
        </div>
      </div>
      
    <!-- Notification Settings -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Notifications</h2>

          <div class="space-y-4">
            <div class="form-control">
              <label class="label cursor-pointer justify-between">
                <span class="label-text">Email notifications for completed analyses</span>
                <input type="checkbox" class="toggle toggle-primary" checked />
              </label>
            </div>

            <div class="form-control">
              <label class="label cursor-pointer justify-between">
                <span class="label-text">Weekly usage summary</span>
                <input type="checkbox" class="toggle toggle-primary" />
              </label>
            </div>

            <div class="form-control">
              <label class="label cursor-pointer justify-between">
                <span class="label-text">Product updates and announcements</span>
                <input type="checkbox" class="toggle toggle-primary" checked />
              </label>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Account Actions -->
      <div class="card bg-base-200">
        <div class="card-body">
          <h2 class="card-title mb-4">Account Actions</h2>

          <div class="space-y-4">
            <div class="flex justify-between items-center">
              <div>
                <h3 class="font-bold">Sign Out</h3>
                <p class="text-sm opacity-70">Sign out of your account on this device</p>
              </div>
              <form method="post" action="/auth/session" class="m-0">
                <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />
                <input type="hidden" name="_method" value="delete" />
                <button type="submit" class="btn btn-outline">Sign Out</button>
              </form>
            </div>
          </div>
        </div>
      </div>
      
    <!-- Danger Zone -->
      <div class="card bg-base-200 border-2 border-error">
        <div class="card-body">
          <h2 class="card-title mb-4 text-error">Danger Zone</h2>

          <div class="space-y-4">
            <div class="flex justify-between items-center">
              <div>
                <h3 class="font-bold">Delete Account</h3>
                <p class="text-sm opacity-70">Permanently delete your account and all data</p>
              </div>
              <button class="btn btn-error btn-outline">Delete Account</button>
            </div>
          </div>
        </div>
      </div>
    </div>
    """
  end
end
