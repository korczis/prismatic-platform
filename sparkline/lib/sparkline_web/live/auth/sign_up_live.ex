defmodule SparklineWeb.Auth.SignUpLive do
  use SparklineWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen flex items-center justify-center bg-base-200">
      <div class="card w-full max-w-md bg-base-100 shadow-xl">
        <div class="card-body">
          <h2 class="card-title text-2xl font-bold text-primary text-center mb-6">Create Account</h2>

          <form action="/auth/register" method="post" class="space-y-4">
            <input type="hidden" name="_csrf_token" value={Phoenix.Controller.get_csrf_token()} />

            <div class="form-control">
              <label class="label">
                <span class="label-text">Email</span>
              </label>
              <input type="email" name="email" placeholder="email@example.com" class="input input-bordered" required />
            </div>

            <div class="form-control">
              <label class="label">
                <span class="label-text">Password</span>
              </label>
              <input type="password" name="password" placeholder="••••••••" class="input input-bordered" required />
            </div>

            <div class="form-control mt-6">
              <button type="submit" class="btn btn-primary">
                Sign Up
              </button>
            </div>
          </form>

          <div class="divider">OR</div>

          <p class="text-center">
            Already have an account?
            <.link navigate="/auth/log-in" class="link link-primary">Log In</.link>
          </p>
        </div>
      </div>
    </div>
    """
  end
end