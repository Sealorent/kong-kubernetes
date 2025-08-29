#!/bin/bash

# Kong Admin API endpoint
KONG_ADMIN_URL="http://localhost:8001"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo -e "${GREEN}Configuring Kong Gateway...${NC}"

# Function to check if Kong is ready
wait_for_kong() {
    echo "Waiting for Kong to be ready..."
    while ! curl -s $KONG_ADMIN_URL/status > /dev/null; do
        sleep 5
        echo "Still waiting for Kong..."
    done
    echo -e "${GREEN}Kong is ready!${NC}"
}

# Function to create service
create_service() {
    local service_name=$1
    local service_url=$2
    
    echo -e "${YELLOW}Creating service: $service_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/services/ \
        --data "name=$service_name" \
        --data "url=$service_url"
    echo ""
}

# Function to create route
create_route() {
    local service_name=$1
    local path=$2
    
    echo -e "${YELLOW}Creating route for service: $service_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/services/$service_name/routes \
        --data "paths[]=$path" \
        --data "strip_path=true"
    echo ""
}

# Function to add rate limiting plugin
add_rate_limiting() {
    local service_name=$1
    local minute_limit=${2:-100}
    local hour_limit=${3:-1000}
    
    echo -e "${YELLOW}Adding rate limiting to service: $service_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/services/$service_name/plugins \
        --data "name=rate-limiting" \
        --data "config.minute=$minute_limit" \
        --data "config.hour=$hour_limit" \
        --data "config.policy=local"
    echo ""
}

# Function to add key authentication
add_key_auth() {
    local service_name=$1
    
    echo -e "${YELLOW}Adding key authentication to service: $service_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/services/$service_name/plugins \
        --data "name=key-auth"
    echo ""
}

# Function to create consumer
create_consumer() {
    local consumer_name=$1
    
    echo -e "${YELLOW}Creating consumer: $consumer_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/consumers/ \
        --data "username=$consumer_name"
    echo ""
}

# Function to create API key for consumer
create_api_key() {
    local consumer_name=$1
    local api_key=$2
    
    echo -e "${YELLOW}Creating API key for consumer: $consumer_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/consumers/$consumer_name/key-auth \
        --data "key=$api_key"
    echo ""
}

# Function to add JWT authentication
add_jwt_auth() {
    local service_name=$1
    
    echo -e "${YELLOW}Adding JWT authentication to service: $service_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/services/$service_name/plugins \
        --data "name=jwt"
    echo ""
}

# Function to create JWT credential for consumer
create_jwt_credential() {
    local consumer_name=$1
    local key=$2
    local secret=$3
    
    echo -e "${YELLOW}Creating JWT credential for consumer: $consumer_name${NC}"
    curl -i -X POST $KONG_ADMIN_URL/consumers/$consumer_name/jwt \
        --data "key=$key" \
        --data "secret=$secret"
    echo ""
}

# Wait for Kong to be ready
wait_for_kong

# Create services
create_service "user-service" "http://user-service.kong.svc.cluster.local:80"
create_service "order-service" "http://order-service.kong.svc.cluster.local:80"
create_service "payment-service" "http://payment-service.kong.svc.cluster.local:80"

# Create routes
create_route "user-service" "/users"
create_route "order-service" "/orders"
create_route "payment-service" "/payments"

# Add rate limiting
add_rate_limiting "user-service" 50 500
add_rate_limiting "order-service" 30 300
add_rate_limiting "payment-service" 20 200

# Add authentication
add_key_auth "user-service"
add_key_auth "order-service"
add_jwt_auth "payment-service"

# Create consumers
create_consumer "mobile-app"
create_consumer "web-app"
create_consumer "admin-user"

# Create API keys
create_api_key "mobile-app" "mobile-app-key-123"
create_api_key "web-app" "web-app-key-456"
create_api_key "admin-user" "admin-key-789"

# Create JWT credentials for payment service
create_jwt_credential "mobile-app" "mobile-jwt-key" "mobile-jwt-secret-very-long-string"
create_jwt_credential "web-app" "web-jwt-key" "web-jwt-secret-very-long-string"

echo -e "${GREEN}Kong configuration completed!${NC}"
echo -e "${GREEN}Services configured with rate limiting and authentication${NC}"
echo ""
echo -e "${YELLOW}API Endpoints:${NC}"
echo "User Service: http://your-kong-proxy/users"
echo "Order Service: http://your-kong-proxy/orders"
echo "Payment Service: http://your-kong-proxy/payments"
echo ""
echo -e "${YELLOW}API Keys:${NC}"
echo "Mobile App: mobile-app-key-123"
echo "Web App: web-app-key-456"
echo "Admin: admin-key-789"
echo ""
echo -e "${YELLOW}Usage example:${NC}"
echo "curl -H 'apikey: mobile-app-key-123' http://your-kong-proxy/users"