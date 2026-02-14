+++
title = "Nginx"
weight = 53
[extra]
category = "infrastructure"
description = "High-performance reverse proxy, load balancer, and HTTP cache for production traffic management"
url = "https://nginx.org"
version = "1.25+"
icon = "nginx"
color = "green"
+++

## Overview

Nginx serves as the reverse proxy and load balancer in the Prismatic Platform's production infrastructure. It handles [TLS](@/glossary/tls.md) termination, HTTP/2 multiplexing, [WebSocket](@/glossary/websocket.md) upgrade, static asset serving, and request routing to the platform's [Phoenix](@/technologies/phoenix.md) application servers running behind it.

The Prismatic Platform uses Nginx for its ability to handle tens of thousands of concurrent connections with minimal resource usage. Nginx efficiently serves static assets (CSS, JavaScript, images) directly while proxying dynamic requests to the Phoenix application, reducing load on the [BEAM VM](@/technologies/beam.md) for non-application traffic. In production on [Fly.io](@/technologies/flyio.md), Nginx sits at the edge and distributes requests across multiple application instances.

Nginx's WebSocket proxy support is critical for the platform's [LiveView](@/technologies/phoenix-liveview.md) and [Channel](@/glossary/channel.md) connections, which require long-lived bidirectional connections between the browser and server. Without proper WebSocket upgrade handling, real-time dashboards and agent coordination would fail silently.

## Key Features

- **Reverse Proxy**: Route requests to upstream application servers with health checking
- **[Load Balancing](@/glossary/load-balancing.md)**: Round-robin, least-connections, and IP-hash strategies for multi-instance deployments
- **TLS Termination**: [SSL/TLS](@/technologies/ssl-tls.md) handling with HTTP/2 support, offloading encryption from the application
- **WebSocket Proxy**: Bidirectional WebSocket connection forwarding with proper upgrade headers
- **Static File Serving**: Efficient direct serving with cache headers, gzip, and brotli compression
- **[Rate Limiting](@/glossary/rate-limiting.md)**: Request rate limiting and connection throttling to protect the application from abuse
- **Caching**: Response caching for API endpoints that change infrequently

## Platform Integration

Nginx proxies traffic to the Phoenix application servers with separate handling for standard HTTP, WebSocket connections, and the [API gateway](@/glossary/api-gateway.md).

```nginx
upstream prismatic_web {
    least_conn;
    server 127.0.0.1:4000;
    server 127.0.0.1:4001;
    keepalive 32;
}

upstream prismatic_api {
    server 127.0.0.1:4004;
    keepalive 16;
}

server {
    listen 443 ssl http2;
    server_name prismatic.fly.dev;

    ssl_certificate /etc/ssl/certs/prismatic.pem;
    ssl_certificate_key /etc/ssl/private/prismatic.key;
    ssl_protocols TLSv1.3;

    # Static assets with aggressive caching
    location /assets/ {
        root /app/priv/static;
        expires 1y;
        add_header Cache-Control "public, immutable";
        gzip_static on;
    }

    # LiveView WebSocket connections
    location /live {
        proxy_pass http://prismatic_web;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_read_timeout 86400s;
    }

    # API gateway
    location /api/ {
        proxy_pass http://prismatic_api;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_cache api_cache;
        proxy_cache_valid 200 5m;
    }

    # Default application proxy
    location / {
        proxy_pass http://prismatic_web;
        proxy_set_header Host $host;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header X-Request-Id $request_id;
    }
}
```

## Configuration

Performance tuning is critical for handling the platform's concurrent WebSocket connections alongside standard HTTP traffic.

```nginx
# /etc/nginx/nginx.conf - performance tuning
worker_processes auto;
worker_rlimit_nofile 65535;

events {
    worker_connections 4096;
    multi_accept on;
    use epoll;
}

http {
    keepalive_timeout 65;
    client_max_body_size 10m;

    gzip on;
    gzip_types text/plain text/css application/json application/javascript;
    gzip_min_length 1000;

    # Rate limiting zone
    limit_req_zone $binary_remote_addr zone=api:10m rate=100r/s;

    # Cache zone for API responses
    proxy_cache_path /var/cache/nginx/api levels=1:2 keys_zone=api_cache:10m max_size=1g;
}
```

## Best Practices

- **Use `least_conn` for upstream balancing** -- distributes load more evenly than round-robin when request processing times vary
- **Set long `proxy_read_timeout` for WebSockets** -- LiveView connections are long-lived and should not be terminated by default timeouts
- **Enable `gzip_static`** -- serve pre-compressed assets from the Phoenix digest pipeline without CPU overhead
- **Configure proper `X-Forwarded` headers** -- Phoenix needs these to generate correct URLs and enforce HTTPS redirects
- **Rate limit API endpoints** -- protect the [Prismatic API](@/apps/prismatic-api.md) from abuse with `limit_req`

## Related Technologies

- [Phoenix Framework](@/technologies/phoenix.md) - Application server behind Nginx
- [SSL/TLS](@/technologies/ssl-tls.md) - TLS termination at the Nginx layer
- [WebSockets](@/technologies/websockets.md) - WebSocket proxy support for LiveView
- [Fly.io](@/technologies/flyio.md) - Deployment platform hosting the Nginx instances
- [Docker](@/technologies/docker.md) - Nginx container in the production stack

## Related Apps

- Infrastructure layer serving all [Prismatic web](@/glossary/prismatic-web.md) applications
- [prismatic_web](@/apps/prismatic-web.md) - Primary upstream application
- [prismatic_api](@/apps/prismatic-api.md) - API gateway upstream
