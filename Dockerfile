# Dockerfile for Prismatic Storage Application
FROM elixir:1.18-alpine

# Install system dependencies
RUN apk add --no-cache \
    build-base \
    git \
    nodejs \
    npm \
    postgresql-client \
    curl

# Set environment
ENV MIX_ENV=dev

# Create app directory
WORKDIR /app

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy mix files
COPY mix.exs mix.lock ./
COPY config ./config
COPY apps/*/mix.exs apps/*/mix.lock ./apps/*/

# Install dependencies
RUN mix deps.get && mix deps.compile

# Copy source code
COPY . .

# Compile application
RUN mix compile

# Expose port
EXPOSE 4000

# Default command
CMD ["mix", "phx.server"]