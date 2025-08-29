# Kong Authentication & Authorization Guide

## 🔐 Authentication Methods Overview

Kong supports multiple authentication methods that can be used individually or combined for enhanced security.

| Method | Use Case | Complexity | Security Level |
|--------|----------|------------|----------------|
| **API Key** | Simple API access | Low | Medium |
| **JWT** | Stateless auth with claims | Medium | High |
| **OAuth2** | Third-party integrations | High | Very High |
| **Basic Auth** | Legacy systems | Low | Low |
| **LDAP** | Enterprise integration | Medium | High |

## 🔑 API Key Authentication

### Kong Gateway Setup
```bash
# Add key-auth plugin to service
curl -X POST http://localhost:8001/services/user-service/plugins \
  --data "name=key-auth" \
  --data "config.key_names[]=apikey" \
  --data "config.key_names[]=x-api-key" \
  --data "config.hide_credentials=true"

# Create consumer
curl -X POST http://localhost:8001/consumers/ \
  --data "username=mobile-app" \
  --data "custom_id=mobile-001"

# Generate API key
curl -X POST http://localhost:8001/consumers/mobile-app/key-auth \
  --data "key=mobile-app-key-123"
```

### Kong Ingress Controller Setup
```yaml
# KongPlugin for API Key
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: api-key-auth
  namespace: kong
plugin: key-auth
config:
  key_names: ["apikey", "x-api-key"]
  hide_credentials: true
  anonymous: ""
---
# KongConsumer
apiVersion: configuration.konghq.com/v1
kind: KongConsumer
metadata:
  name: mobile-app
  namespace: kong
username: mobile-app
custom_id: mobile-001
---
# API Key Secret
apiVersion: v1
kind: Secret
metadata:
  name: mobile-app-key
  namespace: kong
  labels:
    konghq.com/credential: key-auth
stringData:
  key: mobile-app-key-123
```

### Testing API Key
```bash
# Valid request
curl -H "apikey: mobile-app-key-123" \
  http://kong-proxy/users

# Invalid key (401 Unauthorized)
curl -H "apikey: invalid-key" \
  http://kong-proxy/users

# Missing key (401 Unauthorized)
curl http://kong-proxy/users
```

## 🎫 JWT Authentication

### JWT Plugin Configuration
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: jwt-auth
plugin: jwt
config:
  uri_param_names: ["jwt"]
  cookie_names: ["jwt"]
  header_names: ["authorization"]
  claims_to_verify: ["exp", "iat"]
  key_claim_name: "iss"
  secret_is_base64: false
  anonymous: ""
  run_on_preflight: true
```

### JWT Consumer and Credentials
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongConsumer
metadata:
  name: jwt-user
username: jwt-user
---
apiVersion: v1
kind: Secret
metadata:
  name: jwt-credential
  labels:
    konghq.com/credential: jwt
stringData:
  key: jwt-issuer-key
  secret: jwt-secret-key-minimum-32-characters-long
  algorithm: HS256
```

### JWT Token Generation (Python Example)
```python
import jwt
import datetime

# JWT payload
payload = {
    'iss': 'jwt-issuer-key',  # Must match the key in credential
    'exp': datetime.datetime.utcnow() + datetime.timedelta(hours=1),
    'iat': datetime.datetime.utcnow(),
    'sub': 'user123',
    'role': 'admin'
}

# Generate token
secret = 'jwt-secret-key-minimum-32-characters-long'
token = jwt.encode(payload, secret, algorithm='HS256')
print(f"JWT Token: {token}")
```

### JWT Testing
```bash
# Generate JWT token first, then test
JWT_TOKEN="eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9..."

# Test with Bearer token
curl -H "Authorization: Bearer $JWT_TOKEN" \
  http://kong-proxy/payments

# Test with query parameter
curl "http://kong-proxy/payments?jwt=$JWT_TOKEN"
```

## 🔒 OAuth2 Authentication

### OAuth2 Plugin Setup
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: oauth2-auth
plugin: oauth2
config:
  scopes:
  - read
  - write
  - admin
  mandatory_scope: true
  provision_key: provision123
  token_expiration: 3600
  enable_authorization_code: true
  enable_client_credentials: true
  enable_implicit_grant: true
  enable_password_grant: true
  hide_credentials: true
  accept_http_if_already_terminated: false
  anonymous: ""
  global_credentials: false
```

### OAuth2 Application Registration
```bash
# Create OAuth2 application
curl -X POST http://localhost:8001/consumers/mobile-app/oauth2 \
  --data "name=Mobile App" \
  --data "client_id=mobile-client-id" \
  --data "client_secret=mobile-client-secret" \
  --data "redirect_uris[]=https://app.example.com/callback"
```

### OAuth2 Flow Examples

#### Authorization Code Flow
```bash
# Step 1: Authorization URL
https://kong-proxy/oauth2/authorize?response_type=code&client_id=mobile-client-id&redirect_uri=https://app.example.com/callback&scope=read

# Step 2: Exchange code for token
curl -X POST https://kong-proxy/oauth2/token \
  --data "grant_type=authorization_code" \
  --data "client_id=mobile-client-id" \
  --data "client_secret=mobile-client-secret" \
  --data "code=AUTHORIZATION_CODE" \
  --data "redirect_uri=https://app.example.com/callback"
```

#### Client Credentials Flow
```bash
curl -X POST https://kong-proxy/oauth2/token \
  --data "grant_type=client_credentials" \
  --data "client_id=mobile-client-id" \
  --data "client_secret=mobile-client-secret" \
  --data "scope=read write"
```

## 🏢 LDAP Authentication

### LDAP Plugin Configuration
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: ldap-auth
plugin: ldap-auth
config:
  ldap_host: "ldap.company.com"
  ldap_port: 389
  start_tls: false
  ldaps: false
  base_dn: "dc=company,dc=com"
  verify_ldap_host: false
  attribute: "cn"
  cache_ttl: 60
  hide_credentials: true
  timeout: 10000
  keepalive: 60000
  anonymous: ""
  header_type: "ldap"
```

### LDAP Testing
```bash
# Test with LDAP credentials
curl -u "username:password" \
  http://kong-proxy/users
```

## 🔐 Multi-Factor Authentication

### Combining Authentication Methods
```yaml
# Multiple auth plugins on same service
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: secure-service
  annotations:
    konghq.com/plugins: api-key-auth,jwt-auth,rate-limiting
spec:
  rules:
  - http:
      paths:
      - path: /secure
        backend:
          service:
            name: secure-service
            port:
              number: 80
```

### Anonymous Access with Fallback
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: auth-with-anonymous
plugin: key-auth
config:
  anonymous: anonymous-user
  hide_credentials: true
---
# Anonymous consumer with limited access
apiVersion: configuration.konghq.com/v1
kind: KongConsumer
metadata:
  name: anonymous-user
username: anonymous
```

## 🎭 Role-Based Access Control (RBAC)

### ACL Plugin Setup
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: acl-plugin
plugin: acl
config:
  allow: ["admin", "user"]
  deny: ["blocked"]
  hide_groups_header: true
```

### Consumer Groups
```bash
# Assign consumer to group
curl -X POST http://localhost:8001/consumers/mobile-app/acls \
  --data "group=user"

curl -X POST http://localhost:8001/consumers/admin-user/acls \
  --data "group=admin"
```

### Route-Specific RBAC
```yaml
# Admin-only route
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: admin-api
  annotations:
    konghq.com/plugins: api-key-auth,admin-acl
spec:
  rules:
  - http:
      paths:
      - path: /admin
        backend:
          service:
            name: admin-service
            port:
              number: 80
---
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: admin-acl
plugin: acl
config:
  allow: ["admin"]
```

## 🔍 Authentication Monitoring

### Request Logging
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: auth-logging
plugin: http-log
config:
  http_endpoint: "http://log-service/auth-logs"
  method: "POST"
  timeout: 10000
  keepalive: 60000
  content_type: "application/json"
```

### Prometheus Metrics
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: auth-metrics
plugin: prometheus
config:
  per_consumer: true
  status_code_metrics: true
  latency_metrics: true
  bandwidth_metrics: true
```

## 🚨 Security Best Practices

### 1. API Key Security
```yaml
# Rotate keys regularly
apiVersion: v1
kind: Secret
metadata:
  name: mobile-app-key-v2
  labels:
    konghq.com/credential: key-auth
    version: "v2"
stringData:
  key: mobile-app-key-456-new
```

### 2. JWT Security
```python
# Use strong secrets (32+ characters)
import secrets
jwt_secret = secrets.token_urlsafe(32)

# Set appropriate expiration
payload = {
    'exp': datetime.datetime.utcnow() + datetime.timedelta(minutes=15),
    'iat': datetime.datetime.utcnow()
}
```

### 3. Rate Limiting per Consumer
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: consumer-rate-limit
plugin: rate-limiting
config:
  minute: 100
  hour: 1000
  policy: local
  fault_tolerant: true
  hide_client_headers: false
```

### 4. IP Whitelisting
```yaml
apiVersion: configuration.konghq.com/v1
kind: KongPlugin
metadata:
  name: ip-restriction
plugin: ip-restriction
config:
  allow:
  - "192.168.1.0/24"
  - "10.0.0.0/8"
```

## 🔧 Troubleshooting Authentication

### Common Issues

#### 401 Unauthorized
```bash
# Check plugin configuration
curl http://localhost:8001/services/user-service/plugins

# Verify consumer exists
curl http://localhost:8001/consumers/mobile-app

# Check credential association
curl http://localhost:8001/consumers/mobile-app/key-auth
```

#### JWT Validation Errors
```bash
# Verify JWT structure
echo "JWT_TOKEN" | cut -d. -f2 | base64 -d | jq

# Check issuer matches credential key
curl http://localhost:8001/consumers/jwt-user/jwt

# Validate expiration time
date -d @$(echo "JWT_TOKEN" | cut -d. -f2 | base64 -d | jq -r .exp)
```

#### OAuth2 Flow Issues
```bash
# Check OAuth2 application
curl http://localhost:8001/consumers/mobile-app/oauth2

# Verify redirect URI
curl http://localhost:8001/oauth2_applications/mobile-client-id

# Test token endpoint
curl -X POST https://kong-proxy/oauth2/token \
  --data "grant_type=client_credentials" \
  --data "client_id=mobile-client-id" \
  --data "client_secret=mobile-client-secret"
```

## 📊 Authentication Metrics

### Key Metrics to Monitor
- Authentication success/failure rates
- Token expiration events
- Consumer activity patterns
- Rate limit violations
- Failed authentication attempts

### Grafana Dashboard Queries
```promql
# Authentication success rate
rate(kong_http_status{code="200"}[5m]) / rate(kong_http_status[5m])

# Failed authentication attempts
rate(kong_http_status{code="401"}[5m])

# Consumer request distribution
sum(rate(kong_http_status[5m])) by (consumer)
```