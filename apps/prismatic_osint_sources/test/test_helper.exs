ExUnit.start()

# Start RateLimiter for tests
{:ok, _} = PrismaticOsintCore.Infrastructure.RateLimiter.start_link([])
