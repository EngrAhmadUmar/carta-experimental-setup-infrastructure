#!/bin/bash

# Real-time experiment monitoring
NAMESPACE="carta-app"

echo "=== CARTA EXPERIMENT MONITORING ==="
echo "Timestamp: $(date)"
echo ""

# Controller status
echo "🎯 CONTROLLER STATUS:"
kubectl get pods -n $NAMESPACE -l app=carta-controller -o wide
echo ""

# Backend pods
echo "🔧 BACKEND PODS:"
kubectl get pods -n $NAMESPACE -l app=carta-backend --sort-by=.metadata.creationTimestamp
echo ""

# Resource usage
echo "📊 RESOURCE USAGE:"
kubectl top pods -n $NAMESPACE --sort-by=cpu
echo ""

# Service endpoints
echo "🌐 SERVICE ENDPOINTS:"
kubectl get endpoints -n $NAMESPACE
echo ""

# Ingress status
echo "🚪 INGRESS STATUS:"
kubectl get ingress -n $NAMESPACE -o wide
echo ""

# Load balancing check
echo "⚖️  LOAD BALANCING:"
INGRESS_STICKY=$(kubectl -n $NAMESPACE get ingress -o yaml | grep -c 'sticky.cookie.*true' || echo "0")
if [ "$INGRESS_STICKY" -gt 0 ]; then
    echo "   ❌ STICKY SESSIONS ENABLED - Load balancing disabled"
else
    echo "   ✅ STICKY SESSIONS DISABLED - True load balancing enabled"
fi
echo ""

# Connection capacity estimate
echo "📈 CAPACITY ESTIMATE:"
CONTROLLER_COUNT=$(kubectl get pods -n $NAMESPACE -l app=carta-controller --no-headers | wc -l)
BACKEND_COUNT=$(kubectl get pods -n $NAMESPACE -l app=carta-backend --no-headers | wc -l)
echo "   Controllers: $CONTROLLER_COUNT"
echo "   Backend Pods: $BACKEND_COUNT"
echo "   Estimated Capacity: $((BACKEND_COUNT * 50))-$(($BACKEND_COUNT * 100)) concurrent users"
echo ""
