ExUnit.start(capture_log: true, exclude: [:skip])

# Start GenServers required for tests
# These ensure necessary ETS tables and processes exist

# Phoenix.PubSub for realtime broadcast tests
unless Process.whereis(PrismaticApi.PubSub) do
  {:ok, _} = Phoenix.PubSub.Supervisor.start_link(name: PrismaticApi.PubSub)
end

# TypeCache for type caching tests
unless Process.whereis(PrismaticApi.Types.TypeCache) do
  {:ok, _} = PrismaticApi.Types.TypeCache.start_link([])
end

# CacheManager for cache tests
unless Process.whereis(PrismaticApi.Cache.CacheManager) do
  {:ok, _} = PrismaticApi.Cache.CacheManager.start_link([])
end

# ResponseCache for response cache tests
unless Process.whereis(PrismaticApi.Cache.ResponseCache) do
  {:ok, _} = PrismaticApi.Cache.ResponseCache.start_link([])
end

# WorkerPool for pool-dependent tests (MUST start before HealthChecker)
unless Process.whereis(PrismaticApi.Pools.WorkerPool) do
  {:ok, _} = PrismaticApi.Pools.WorkerPool.start_link([])
end

# ResourceMonitor for resource monitoring tests (MUST start before HealthChecker)
unless Process.whereis(PrismaticApi.Pools.ResourceMonitor) do
  {:ok, _} = PrismaticApi.Pools.ResourceMonitor.start_link([])
end

# HealthChecker for monitoring tests (depends on WorkerPool and ResourceMonitor)
unless Process.whereis(PrismaticApi.Monitoring.HealthChecker) do
  {:ok, _} = PrismaticApi.Monitoring.HealthChecker.start_link([])
end

# VersionRouter for versioning tests
unless Process.whereis(PrismaticApi.Versioning.VersionRouter) do
  {:ok, _} = PrismaticApi.Versioning.VersionRouter.start_link([])
end

# SubscriptionManager for realtime subscription tests
unless Process.whereis(PrismaticApi.Realtime.SubscriptionManager) do
  {:ok, _} = PrismaticApi.Realtime.SubscriptionManager.start_link([])
end

# EventBroadcaster for realtime broadcast tests
unless Process.whereis(PrismaticApi.Realtime.EventBroadcaster) do
  {:ok, _} = PrismaticApi.Realtime.EventBroadcaster.start_link([])
end
