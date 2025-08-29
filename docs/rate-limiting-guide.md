# Kong Rate Limiting Guide

## 🎯 Rate Limiting Overview

Rate limiting controls the number of requests a client can make to your APIs within a specified time window, protecting your services from abuse and ensuring fair usage.

## 📊 Rate Limiting Strategies

| Strategy | Use Case | Granularity | Storage |
|----------|----------|-------------|---------|
| **Local** | Single instance | Per Kong node | Memory |
| **Cluster** | Multi-instance | Across cluster | Database |
| **Redis** | High performance | Distributed | Redis |
| **Sliding Window** | Precise control | Time-based | Memory/Redis |

## ⚡ Basic Rate Limiting

### Kong Gateway Setup
```bash
# Add rate limiting plugin to service
curl -X POST http://localhost:8001/services/user-service/plugins \
  --data "name=rate-limiting" \
  --data "config.minute=100" \
  --data "config.hour=1000" \
  --data "config.day=10000" \
  --data "config.policy=local" \
  --data "config.fault_tolerant=true" \
  --data "config.hide_client_headers=false"
```

### Kong Ingress Controller Setup
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: basic-rate-limit
  namespace: kong
plugin: rate-limiting
config:
  minute: 100
  hour: 1000
  day: 10000
  policy: local
  fault_tolerant: true
  hide_client_headers: false
```

### Apply to Ingress
```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: user-service
  annotations:
    konghq.com/plugins: basic-rate-limit
spec:
  rules:
  - http:
      paths:
      - path: /users
        backend:
          service:
            name: user-service
            port:
              number: 80
```

## 🔄 Advanced Rate Limiting Policies

### Redis-Based Rate Limiting
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: redis-rate-limit
plugin: rate-limiting
config:
  minute: 1000
  hour: 10000
  policy: redis
  redis_host: redis.kong.svc.cluster.local
  redis_port: 6379
  redis_password: ""
  redis_timeout: 2000
  redis_database: 0
  fault_tolerant: true
```

### Cluster-Based Rate Limiting
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: cluster-rate-limit
plugin: rate-limiting
config:
  minute: 500
  hour: 5000
  policy: cluster
  fault_tolerant: true
  hide_client_headers: false
```

### Sliding Window Rate Limiting
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: sliding-window-limit
plugin: rate-limiting-advanced
config:
  limit:
  - 100
  window_size:
  - 60
  identifier: consumer
  sync_rate: 10
  strategy: redis
  redis:
    host: redis.kong.svc.cluster.local
    port: 6379
    timeout: 2000
    password: ""
    database: 0
```

## 👤 Consumer-Based Rate Limiting

### Per-Consumer Limits
```yaml
# Different limits for different consumer tiers
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: premium-rate-limit
plugin: rate-limiting
config:
  minute: 1000
  hour: 10000
  policy: redis
  redis_host: redis.kong.svc.cluster.local
---
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: basic-rate-limit
plugin: rate-limiting
config:
  minute: 100
  hour: 1000
  policy: local
```

### Consumer-Specific Configuration
```bash
# Premium consumer
curl -X POST http://localhost:8001/consumers/ \
  --data "username=premium-user" \
  --data "custom_id=premium-001"

# Apply premium rate limit to specific consumer
curl -X POST http://localhost:8001/consumers/premium-user/plugins \
  --data "name=rate-limiting" \
  --data "config.minute=1000" \
  --data "config.hour=10000"
```

## 🎚️ Dynamic Rate Limiting

### Response Header-Based Limiting
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: header-based-limit
plugin: rate-limiting-advanced
config:
  limit:
  - 100
  window_size:
  - 60
  identifier: header
  header_name: "X-User-Tier"
  dictionary:
    premium: 1000
    standard: 100
    basic: 50
```

### Path-Based Rate Limiting
```yaml
# Different limits for different endpoints
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: api-endpoints
  annotations:
    konghq.com/plugins: path-rate-limits
spec:
  rules:
  - http:
      paths:
      - path: /api/heavy-operation
        backend:
          service:
            name: api-service
            port:
              number: 80
---
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: path-rate-limits
plugin: rate-limiting
config:
  minute: 10  # Strict limit for heavy operations
  hour: 100
  policy: redis
```

## 🌐 Global vs Service-Specific Limits

### Global Rate Limiting
```yaml
# Apply to all services
apiVersion: configuration.konghq.com/v1
kind: KongClusterPlugin
metadata:
  name: global-rate-limit
  labels:
    global: "true"
plugin: rate-limiting
config:
  minute: 10000
  hour: 100000
  policy: redis
  redis_host: redis.kong.svc.cluster.local
  fault_tolerant: true
```

### Service-Specific Overrides
```yaml
# Override global limits for specific service
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: payment-service-limit
plugin: rate-limiting
config:
  minute: 50   # Stricter limit for payment service
  hour: 500
  policy: redis
  redis_host: redis.kong.svc.cluster.local
```

## 📈 Burst Handling and Quotas

### Burst Rate Limiting
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: burst-rate-limit
plugin: rate-limiting-advanced
config:
  limit:
  - 100    # Normal rate
  - 200    # Burst allowance
  window_size:
  - 60     # 1 minute window
  - 1      # 1 second burst window
  identifier: consumer
  strategy: redis
```

### Quota Management
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: monthly-quota
plugin: rate-limiting-advanced
config:
  limit:
  - 1000000  # 1M requests per month
  window_size:
  - 2592000  # 30 days in seconds
  identifier: consumer
  strategy: redis
  sync_rate: 10
```

## 🔧 Rate Limiting Configuration Examples

### E-commerce API Limits
```yaml
# Product catalog - high read limits
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: catalog-rate-limit
plugin: rate-limiting
config:
  minute: 1000
  hour: 10000
  policy: redis
---
# Order processing - strict limits
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: order-rate-limit
plugin: rate-limiting
config:
  minute: 10
  hour: 100
  policy: redis
---
# Payment processing - very strict
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: payment-rate-limit
plugin: rate-limiting
config:
  minute: 5
  hour: 50
  policy: redis
```

### Multi-Tenant SaaS Limits
```yaml
# Tenant-based rate limiting
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: tenant-rate-limit
plugin: rate-limiting-advanced
config:
  limit:
  - 1000
  window_size:
  - 3600
  identifier: header
  header_name: "X-Tenant-ID"
  strategy: redis
  redis:
    host: redis.kong.svc.cluster.local
    port: 6379
```

## 🚨 Rate Limit Responses and Headers

### Custom Rate Limit Response
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: custom-rate-limit-response
plugin: rate-limiting
config:
  minute: 100
  hour: 1000
  policy: redis
  fault_tolerant: false
  hide_client_headers: false
  error_code: 429
  error_message: "API rate limit exceeded. Please try again later."
```

### Rate Limit Headers
When rate limiting is active, Kong adds these headers:
```
X-RateLimit-Limit-Minute: 100
X-RateLimit-Remaining-Minute: 99
X-RateLimit-Reset: 1640995200
```

### Custom Headers Configuration
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: custom-headers-rate-limit
plugin: response-transformer
config:
  add:
    headers:
    - "X-API-Quota-Remaining:$(headers.x-ratelimit-remaining-minute)"
    - "X-API-Reset-Time:$(headers.x-ratelimit-reset)"
```

## 📊 Monitoring Rate Limits

### Prometheus Metrics
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: rate-limit-metrics
plugin: prometheus
config:
  per_consumer: true
  status_code_metrics: true
  latency_metrics: true
  bandwidth_metrics: true
```

### Rate Limit Logging
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: rate-limit-logging
plugin: http-log
config:
  http_endpoint: "http://log-collector.monitoring.svc.cluster.local:8080/rate-limits"
  method: "POST"
  timeout: 10000
  keepalive: 60000
```

### Grafana Dashboard Queries
```promql
# Rate limit violations
rate(kong_http_status{code="429"}[5m])

# Rate limit utilization
kong_rate_limiting_remaining / kong_rate_limiting_limit

# Top consumers by rate limit hits
topk(10, sum(rate(kong_http_status{code="429"}[5m])) by (consumer))
```

## 🔄 Redis Setup for Rate Limiting

### Redis Deployment
```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: redis
  namespace: kong
spec:
  replicas: 1
  selector:
    matchLabels:
      app: redis
  template:
    metadata:
      labels:
        app: redis
    spec:
      containers:
      - name: redis
        image: redis:7-alpine
        ports:
        - containerPort: 6379
        command:
        - redis-server
        - --maxmemory
        - 256mb
        - --maxmemory-policy
        - allkeys-lru
        resources:
          requests:
            memory: "256Mi"
            cpu: "100m"
          limits:
            memory: "512Mi"
            cpu: "500m"
---
apiVersion: v1
kind: Service
metadata:
  name: redis
  namespace: kong
spec:
  selector:
    app: redis
  ports:
  - port: 6379
    targetPort: 6379
```

### Redis Cluster for High Availability
```yaml
apiVersion: apps/v1
kind: StatefulSet
metadata:
  name: redis-cluster
  namespace: kong
spec:
  serviceName: redis-cluster
  replicas: 6
  selector:
    matchLabels:
      app: redis-cluster
  template:
    metadata:
      labels:
        app: redis-cluster
    spec:
      containers:
      - name: redis
        image: redis:7-alpine
        ports:
        - containerPort: 6379
        - containerPort: 16379
        command:
        - redis-server
        - /etc/redis/redis.conf
        - --cluster-enabled
        - "yes"
        - --cluster-config-file
        - nodes.conf
        - --cluster-node-timeout
        - "5000"
        volumeMounts:
        - name: redis-data
          mountPath: /data
  volumeClaimTemplates:
  - metadata:
      name: redis-data
    spec:
      accessModes: ["ReadWriteOnce"]
      resources:
        requests:
          storage: 1Gi
```

## 🧪 Testing Rate Limits

### Basic Rate Limit Testing
```bash
# Test rate limiting
KONG_PROXY="http://kong-proxy"
API_KEY="mobile-app-key-123"

# Send requests to trigger rate limit
for i in {1..105}; do
  echo "Request $i:"
  curl -H "apikey: $API_KEY" \
       -w "Status: %{http_code}, Time: %{time_total}s\n" \
       -s -o /dev/null \
       "$KONG_PROXY/users"
  sleep 0.1
done
```

### Load Testing with Artillery
```yaml
# artillery-rate-limit-test.yml
config:
  target: 'http://kong-proxy'
  phases:
    - duration: 60
      arrivalRate: 10
  defaults:
    headers:
      apikey: 'mobile-app-key-123'

scenarios:
  - name: "Rate limit test"
    requests:
      - get:
          url: "/users"
          expect:
            - statusCode: [200, 429]
```

### Rate Limit Validation Script
```bash
#!/bin/bash
# validate-rate-limits.sh

KONG_PROXY="http://kong-proxy"
API_KEY="mobile-app-key-123"
ENDPOINT="/users"

echo "Testing rate limits..."

# Function to test rate limit
test_rate_limit() {
    local requests_per_minute=$1
    local expected_limit=$2
    
    echo "Testing $requests_per_minute requests (limit: $expected_limit)"
    
    success_count=0
    rate_limited_count=0
    
    for i in $(seq 1 $requests_per_minute); do
        response=$(curl -s -w "%{http_code}" -H "apikey: $API_KEY" "$KONG_PROXY$ENDPOINT")
        status_code="${response: -3}"
        
        if [ "$status_code" = "200" ]; then
            ((success_count++))
        elif [ "$status_code" = "429" ]; then
            ((rate_limited_count++))
        fi
    done
    
    echo "Success: $success_count, Rate Limited: $rate_limited_count"
    
    if [ $success_count -le $expected_limit ]; then
        echo "✅ Rate limit working correctly"
    else
        echo "❌ Rate limit not working as expected"
    fi
}

# Test with 105 requests (limit should be 100)
test_rate_limit 105 100
```

## 🚨 Troubleshooting Rate Limits

### Common Issues

#### Rate Limits Not Applied
```bash
# Check plugin configuration
kubectl get kongplugin -n kong
kubectl describe kongplugin basic-rate-limit -n kong

# Verify plugin is applied to service
curl http://localhost:8001/services/user-service/plugins
```

#### Redis Connection Issues
```bash
# Test Redis connectivity
kubectl exec -n kong deployment/kong -- redis-cli -h redis.kong.svc.cluster.local ping

# Check Redis logs
kubectl logs -n kong deployment/redis
```

#### Inconsistent Rate Limiting
```bash
# Check Kong node synchronization
curl http://localhost:8001/clustering/status

# Verify Redis cluster status
kubectl exec -n kong deployment/redis -- redis-cli cluster nodes
```

## 📋 Rate Limiting Best Practices

### 1. Choose Appropriate Limits
```yaml
# API tier-based limits
free_tier:
  minute: 100
  hour: 1000
  day: 10000

premium_tier:
  minute: 1000
  hour: 10000
  day: 100000

enterprise_tier:
  minute: 10000
  hour: 100000
  day: 1000000
```

### 2. Use Redis for Production
```yaml
# Always use Redis in production for consistency
config:
  policy: redis
  redis_host: redis-cluster.kong.svc.cluster.local
  redis_port: 6379
  fault_tolerant: true
```

### 3. Implement Graceful Degradation
```yaml
# Fallback to local policy if Redis fails
config:
  policy: redis
  fault_tolerant: true  # Falls back to local if Redis unavailable
```

### 4. Monitor and Alert
```yaml
# Set up alerts for rate limit violations
alert_rules:
  - alert: HighRateLimitViolations
    expr: rate(kong_http_status{code="429"}[5m]) > 10
    for: 2m
    annotations:
      summary: "High rate limit violations detected"
```

### 5. Provide Clear Error Messages
```yaml
config:
  error_code: 429
  error_message: "Rate limit exceeded. Limit: 100 requests per minute. Try again in {{ .reset_time }} seconds."
```