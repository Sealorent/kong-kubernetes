# Kong Gateway Setup Guide

## 🎯 Purpose
Kong Gateway provides a traditional API Gateway deployment with full control over configuration via REST API. Ideal for complex routing, custom plugins, and migration from existing Kong deployments.

## 🏗️ Architecture
```
Client → LoadBalancer → Kong Gateway → Backend Services
                ↓
        Admin API ← → PostgreSQL Database
```

## 📋 Prerequisites
- Kubernetes cluster (1.19+)
- kubectl configured
- 4GB+ available memory
- StorageClass for PostgreSQL PVC

## 🚀 Quick Deployment

### 1. Deploy Infrastructure
```bash
# Create namespace and PostgreSQL
kubectl apply -f manifests/01-namespace.yaml
kubectl apply -f manifests/02-postgres.yaml

# Wait for PostgreSQL
kubectl wait --for=condition=ready pod -l app=postgres -n kong --timeout=300s
```

### 2. Run Database Migration
```bash
kubectl apply -f manifests/03-kong-migration.yaml
kubectl wait --for=condition=complete job/kong-migration -n kong --timeout=300s
```

### 3. Deploy Kong Gateway
```bash
kubectl apply -f manifests/04-kong-deployment.yaml
kubectl wait --for=condition=ready pod -l app=kong -n kong --timeout=300s
```

### 4. Deploy Sample Services
```bash
kubectl apply -f services/sample-services.yaml
```

### 5. Configure Kong
```bash
# Port forward Admin API
kubectl port-forward -n kong service/kong-admin 8001:8001 &

# Run configuration script
./scripts/configure-kong.sh
```

## 🔧 Configuration Details

### Services Registration
```bash
# Create service
curl -X POST http://localhost:8001/services/ \
  --data "name=user-service" \
  --data "url=http://user-service.kong.svc.cluster.local:80"

# Create route
curl -X POST http://localhost:8001/services/user-service/routes \
  --data "paths[]=/users" \
  --data "strip_path=true"
```

### Rate Limiting Setup
```bash
# Add rate limiting plugin
curl -X POST http://localhost:8001/services/user-service/plugins \
  --data "name=rate-limiting" \
  --data "config.minute=100" \
  --data "config.hour=1000" \
  --data "config.policy=local"
```

### Authentication Configuration

#### API Key Authentication
```bash
# Add key-auth plugin
curl -X POST http://localhost:8001/services/user-service/plugins \
  --data "name=key-auth"

# Create consumer
curl -X POST http://localhost:8001/consumers/ \
  --data "username=mobile-app"

# Create API key
curl -X POST http://localhost:8001/consumers/mobile-app/key-auth \
  --data "key=mobile-app-key-123"
```

#### JWT Authentication
```bash
# Add JWT plugin
curl -X POST http://localhost:8001/services/payment-service/plugins \
  --data "name=jwt"

# Create JWT credential
curl -X POST http://localhost:8001/consumers/mobile-app/jwt \
  --data "key=mobile-jwt-key" \
  --data "secret=mobile-jwt-secret-very-long-string"
```

## 🧪 Testing APIs

### With API Key
```bash
# Test user service
curl -H "apikey: mobile-app-key-123" \
  http://your-kong-proxy/users

# Test with invalid key (should get 401)
curl -H "apikey: invalid-key" \
  http://your-kong-proxy/users
```

### With JWT Token
```bash
# Generate JWT token (use online JWT generator or library)
# Header: {"alg":"HS256","typ":"JWT"}
# Payload: {"iss":"mobile-jwt-key","exp":1735689600}
# Secret: mobile-jwt-secret-very-long-string

curl -H "Authorization: Bearer <JWT_TOKEN>" \
  http://your-kong-proxy/payments
```

## 📊 Monitoring & Observability

### Health Checks
```bash
# Kong status
curl http://localhost:8001/status

# Service health
curl http://localhost:8001/services/user-service/health
```

### Metrics Collection
```bash
# Add Prometheus plugin
curl -X POST http://localhost:8001/plugins \
  --data "name=prometheus"

# Metrics endpoint
curl http://localhost:8001/metrics
```

## 🔒 Security Best Practices

### 1. Secure Admin API
```yaml
# Restrict Admin API access
env:
- name: KONG_ADMIN_LISTEN
  value: "127.0.0.1:8001"
```

### 2. Enable HTTPS
```bash
# Add SSL certificate
kubectl create secret tls kong-ssl \
  --cert=path/to/cert.pem \
  --key=path/to/key.pem \
  -n kong
```

### 3. IP Restriction
```bash
# Restrict by IP
curl -X POST http://localhost:8001/services/user-service/plugins \
  --data "name=ip-restriction" \
  --data "config.allow=192.168.1.0/24"
```

## 🚨 Troubleshooting

### Common Issues

#### Kong Not Starting
```bash
# Check logs
kubectl logs -n kong deployment/kong

# Check database connection
kubectl exec -n kong deployment/postgres -- psql -U kong -d kong -c "\dt"
```

#### Service Not Accessible
```bash
# Verify service registration
curl http://localhost:8001/services

# Check routes
curl http://localhost:8001/routes

# Test upstream connectivity
kubectl exec -n kong deployment/kong -- curl http://user-service.kong.svc.cluster.local:80
```

#### Rate Limiting Not Working
```bash
# Check plugin configuration
curl http://localhost:8001/services/user-service/plugins

# Verify plugin is active
curl -v http://your-kong-proxy/users
# Look for X-RateLimit-* headers
```

## 📈 Scaling & Performance

### Horizontal Scaling
```yaml
spec:
  replicas: 5  # Scale Kong instances
```

### Database Optimization
```yaml
# PostgreSQL tuning
env:
- name: POSTGRES_SHARED_BUFFERS
  value: "256MB"
- name: POSTGRES_EFFECTIVE_CACHE_SIZE
  value: "1GB"
```

### Kong Performance Tuning
```yaml
env:
- name: KONG_NGINX_WORKER_PROCESSES
  value: "auto"
- name: KONG_NGINX_WORKER_CONNECTIONS
  value: "4096"
```

## 🔄 Backup & Recovery

### Database Backup
```bash
# Create backup
kubectl exec -n kong deployment/postgres -- pg_dump -U kong kong > kong-backup.sql

# Restore backup
kubectl exec -i -n kong deployment/postgres -- psql -U kong kong < kong-backup.sql
```

### Configuration Export
```bash
# Export Kong configuration
curl http://localhost:8001/config > kong-config.json

# Import configuration (Kong Enterprise)
curl -X POST http://localhost:8001/config \
  --data @kong-config.json
```

## 📚 Advanced Features

### Custom Plugins
```lua
-- custom-plugin.lua
local CustomPlugin = {
  PRIORITY = 1000,
  VERSION = "1.0.0",
}

function CustomPlugin:access(conf)
  -- Plugin logic here
end

return CustomPlugin
```

### Load Balancing
```bash
# Add upstream
curl -X POST http://localhost:8001/upstreams \
  --data "name=user-service-upstream"

# Add targets
curl -X POST http://localhost:8001/upstreams/user-service-upstream/targets \
  --data "target=user-service-1:80" \
  --data "weight=100"
```

## 🎯 Use Cases

### API Versioning
```bash
# v1 route
curl -X POST http://localhost:8001/services/user-service-v1/routes \
  --data "paths[]=/v1/users"

# v2 route  
curl -X POST http://localhost:8001/services/user-service-v2/routes \
  --data "paths[]=/v2/users"
```

### Canary Deployments
```bash
# 90% to stable, 10% to canary
curl -X POST http://localhost:8001/upstreams/user-service/targets \
  --data "target=user-service-stable:80" \
  --data "weight=900"

curl -X POST http://localhost:8001/upstreams/user-service/targets \
  --data "target=user-service-canary:80" \
  --data "weight=100"
```