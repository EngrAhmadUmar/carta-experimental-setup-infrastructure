#!/bin/bash
# Verification Script for Kubernetes CARTA Cluster Analysis
# This script helps verify the infrastructure setup and test assumptions

set -e

KUBECONFIG="${KUBECONFIG:-$(dirname "$0")/k8s-manifests/k3s-config.yaml}"
NAMESPACE="carta-app"
K8S_NAMESPACE_SYSTEM="kube-system"

echo "╔════════════════════════════════════════════════════════════════╗"
echo "║  CARTA Kubernetes Cluster Verification                         ║"
echo "║  Purpose: Fact-check infrastructure and test assumptions      ║"
echo "╚════════════════════════════════════════════════════════════════╝"
echo ""

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

function print_section() {
    echo ""
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
}

function check_pass() {
    echo -e "${GREEN}✓ $1${NC}"
}

function check_fail() {
    echo -e "${RED}✗ $1${NC}"
}

function check_warn() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# ============================================================================
# SECTION 1: Cluster Connectivity
# ============================================================================

print_section "1. CLUSTER CONNECTIVITY VERIFICATION"

if ! kubectl --kubeconfig=$KUBECONFIG cluster-info > /dev/null 2>&1; then
    check_fail "Cannot connect to cluster"
    exit 1
else
    check_pass "Cluster connectivity OK"
    kubectl --kubeconfig=$KUBECONFIG version --short
fi

echo ""
echo "Node Status:"
kubectl --kubeconfig=$KUBECONFIG get nodes -o wide

echo ""
echo "Node Resource Capacity:"
kubectl --kubeconfig=$KUBECONFIG describe nodes | grep -A 5 "Allocated resources"

# ============================================================================
# SECTION 2: CARTA Application Deployment Verification
# ============================================================================

print_section "2. CARTA APPLICATION DEPLOYMENT VERIFICATION"

echo "2.1 Controller Pods:"
kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get pods -l app=carta-controller -o wide

echo ""
echo "2.2 Ingress Controllers - Traefik (k3s built-in):"
kubectl --kubeconfig=$KUBECONFIG -n $K8S_NAMESPACE_SYSTEM get pods -l app.kubernetes.io/name=traefik -o wide

echo ""
echo "2.3 Ingress Controllers - NGINX (if deployed):"
kubectl --kubeconfig=$KUBECONFIG get ns nginx-ingress -o name 2>/dev/null && \
    kubectl --kubeconfig=$KUBECONFIG -n nginx-ingress get pods -l app.kubernetes.io/name=nginx-ingress -o wide || \
    check_warn "NGINX ingress namespace not found (expected, may not be deployed)"

echo ""
echo "2.4 Backend Pod Count (running test users):"
BACKEND_COUNT=$(kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get pods -l app=carta-backend --no-headers 2>/dev/null | wc -l)
if [ "$BACKEND_COUNT" -gt 0 ]; then
    check_pass "Found $BACKEND_COUNT backend pods (active test)"
else
    check_pass "No backend pods running (test not active)"
fi

# ============================================================================
# SECTION 3: CRITICAL SETUP VERIFICATION
# ============================================================================

print_section "3. CRITICAL SETUP VERIFICATION"

echo "3.1 Ingress Services and Endpoints:"
echo ""
echo "Available Ingress Rules:"
kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get ingress -o wide

echo ""
echo "3.2 Traefik Configuration:"
echo ""
echo "Traefik Service (default):"
kubectl --kubeconfig=$KUBECONFIG -n $K8S_NAMESPACE_SYSTEM get svc traefik -o wide 2>/dev/null || echo "Traefik service not found as expected (uses DaemonSet/pod directly)"

echo ""
echo "3.3 Port-forward Simulation Test:"
echo ""
echo "Testing ability to forward ports to services:"
# Just list the service, don't actually forward
kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get svc carta-controller-service -o jsonpath='{.spec.ports[*].{name:.name,port:.port,targetPort:.targetPort}}' | grep -q "3003" && \
    check_pass "Controller service exposes port 3003" || \
    check_fail "Controller service port 3003 not found"

# ============================================================================
# SECTION 4: RESOURCE UTILIZATION ANALYSIS
# ============================================================================

print_section "4. RESOURCE UTILIZATION ANALYSIS"

echo "4.1 Node Resource Limits:"
kubectl --kubeconfig=$KUBECONFIG describe node | grep -E "^Name:|cpu|memory" | head -20

echo ""
echo "4.2 Currently Running Pods Resource Usage:"
if command -v kubectl &> /dev/null && kubectl --kubeconfig=$KUBECONFIG top nodes &> /dev/null; then
    echo "Node metrics:"
    kubectl --kubeconfig=$KUBECONFIG top nodes
    
    echo ""
    echo "Pod metrics (carta-app namespace):"
    kubectl --kubeconfig=$KUBECONFIG top pods -n $NAMESPACE 2>/dev/null | head -15 || \
        check_warn "Metrics not available (Metrics Server may not be installed)"
else
    check_warn "Metrics Server not available - cannot measure resource usage"
fi

# ============================================================================
# SECTION 5: TEST ENDPOINT CONNECTIVITY
# ============================================================================

print_section "5. TEST ENDPOINT CONNECTIVITY VERIFICATION"

echo "5.1 Controller Service Endpoint:"
CONTROLLER_ENDPOINT=$(kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get svc carta-controller-service -o jsonpath='{.spec.clusterIP}')
echo "Internal endpoint: http://$CONTROLLER_ENDPOINT:3003"

echo ""
echo "5.2 Available Access Methods:"
echo ""
echo "   Method 1: Port-forward (for local testing)"
echo "   $ kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE port-forward svc/carta-controller-service 3003:3003"
echo "   Then access: http://localhost:3003"
echo ""

echo "   Method 2: Ingress (through Traefik)"
echo "   Requires hostname resolution:"
echo "   $ grep carta /etc/hosts"

# Check ingress ingress
TRAEFIK_INGRESS=$(kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get ingress -l controller=traefik -o jsonpath='{.items[0].spec.rules[0].host}' 2>/dev/null)
if [ -n "$TRAEFIK_INGRESS" ]; then
    check_pass "Traefik Ingress host: $TRAEFIK_INGRESS"
fi

# ============================================================================
# SECTION 6: FAILOVER TEST PREREQUISITES
# ============================================================================

print_section "6. FAILOVER TEST PREREQUISITES"

echo "6.1 Ingress Pod Information:"
echo ""
echo "Traefik pod(s):"
TRAEFIK_POD=$(kubectl --kubeconfig=$KUBECONFIG -n $K8S_NAMESPACE_SYSTEM get pods -l app.kubernetes.io/name=traefik -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ -n "$TRAEFIK_POD" ]; then
    check_pass "Traefik pod: $TRAEFIK_POD"
    echo "  To simulate failover: kubectl delete pod $TRAEFIK_POD -n $K8S_NAMESPACE_SYSTEM"
else
    check_fail "Traefik pod not found"
fi

echo ""
echo "NGINX pod(s) (if deployed):"
NGINX_POD=$(kubectl --kubeconfig=$KUBECONFIG -n nginx-ingress get pods -l app.kubernetes.io/name=nginx-ingress -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
if [ -n "$NGINX_POD" ]; then
    check_pass "NGINX pod: $NGINX_POD"
    echo "  To simulate failover: kubectl delete pod $NGINX_POD -n nginx-ingress"
else
    check_warn "NGINX pod not found (may not be deployed)"
fi

echo ""
echo "6.2 Pod Recovery Monitoring Command:"
echo "   Run in separate terminal to watch recovery:"
echo "   $ watch -n 1 'kubectl --kubeconfig=$KUBECONFIG -n kube-system get pods -l app.kubernetes.io/name=traefik'"

# ============================================================================
# SECTION 7: TEST CONFIGURATION VERIFICATION
# ============================================================================

print_section "7. TEST CONFIGURATION VERIFICATION"

echo "7.1 Test Configuration Parameters:"
echo "   Concurrent Users: 10-50 (configurable via CONCURRENT_USERS env var)"
echo "   Test Duration: 30 minutes"
echo "   Failover Trigger: 50% of test duration (15 minutes in)"
echo "   Dataset: HH211_IQU.hdf5"

echo ""
echo "7.2 Operation Timeouts (from test file):"
cat <<'EOF'
   SET_CURSOR:              No timeout (immediate)
   ADD_REQUIRED_TILES:      90 seconds
   REGION_STATS:            60 seconds (with retry)
   SPECTRAL_PROFILE:        120 seconds (2 minutes)
   CONTOUR_GENERATION:      90 seconds
   MOMENTS_GENERATION:      5 minutes
   IMAGE_FITTING:           3 minutes
   PV_GENERATION:           4 minutes
EOF

# ============================================================================
# SECTION 8: DATA LOCATION VERIFICATION
# ============================================================================

print_section "8. SHARED DATA LOCATION VERIFICATION"

echo "8.1 Checking dataset storage:"
kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get pvc -o wide

echo ""
echo "8.2 PersistentVolume Status:"
kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE get pv -o wide 2>/dev/null || \
    echo "No cluster-wide PVs (using local-path storage provisioner)"

# ============================================================================
# SECTION 9: SUMMARY AND RECOMMENDATIONS
# ============================================================================

print_section "9. SUMMARY AND NEXT STEPS"

echo "✓ Infrastructure verification complete"
echo ""
echo "NEXT STEPS:"
echo "1. Run the test and monitor ingress pod recovery:"
echo "   $ npm test 2>&1 | tee test-run-$(date +%s).log"
echo ""
echo "2. In parallel, monitor ingress recovery:"
echo "   $ watch -n 0.5 'kubectl --kubeconfig=$KUBECONFIG -n kube-system get pods -l app.kubernetes.io/name=traefik -o wide'"
echo ""
echo "3. Monitor resource usage:"
echo "   $ watch -n 2 'kubectl --kubeconfig=$KUBECONFIG top pods -n $NAMESPACE | head -20'"
echo ""
echo "4. Check application logs:"
echo "   $ kubectl --kubeconfig=$KUBECONFIG -n $NAMESPACE logs -f deploy/carta-controller"
echo ""
echo "5. For detailed test analysis, review:"
echo "   /Users/lostsk1/research/FACT_CHECK_ANALYSIS.md"
echo ""

