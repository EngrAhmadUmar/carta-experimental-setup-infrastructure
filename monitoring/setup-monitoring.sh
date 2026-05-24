#!/bin/bash

# CARTA Experiment Monitoring Setup
# Works with existing Prometheus + Grafana installation

set -e

NAMESPACE="monitoring"
CARTA_NAMESPACE="carta-app"

echo "=== CARTA EXPERIMENT MONITORING SETUP ==="
echo ""

# Check if monitoring namespace exists
if ! kubectl get namespace $NAMESPACE >/dev/null 2>&1; then
    echo "❌ Monitoring namespace not found. Please install Prometheus first."
    exit 1
fi

echo "✅ Monitoring namespace exists"

# Check Prometheus status
echo ""
echo "=== CHECKING PROMETHEUS STATUS ==="
PROMETHEUS_POD=$(kubectl get pods -n $NAMESPACE | grep prometheus | grep Running | awk '{print $1}' | head -1)
if [ -z "$PROMETHEUS_POD" ]; then
    echo "❌ Prometheus not running"
    exit 1
fi
echo "✅ Prometheus running: $PROMETHEUS_POD"

# Check Grafana status
echo ""
echo "=== CHECKING GRAFANA STATUS ==="
GRAFANA_POD=$(kubectl get pods -n $NAMESPACE | grep grafana | grep Running | awk '{print $1}' | head -1)
if [ -z "$GRAFANA_POD" ]; then
    echo "❌ Grafana not running"
    exit 1
fi
echo "✅ Grafana running: $GRAFANA_POD"

# Enable Traefik metrics
echo ""
echo "=== ENABLING TRAEFIK METRICS ==="
kubectl patch configmap chart-content-traefik -n kube-system --type merge -p '{
  "data": {
    "traefik.yaml": "api:\n  dashboard: true\n  debug: true\nmetrics:\n  prometheus:\n    addEntryPointsLabels: true\n    addServicesLabels: true\n    addRoutersLabels: true\n"
  }
}' || echo "⚠️  Could not patch Traefik config"

# Restart Traefik to apply metrics
echo "Restarting Traefik to enable metrics..."
kubectl rollout restart deployment traefik -n kube-system
kubectl rollout status deployment traefik -n kube-system --timeout=60s

# Create ServiceMonitor for CARTA
echo ""
echo "=== CREATING CARTA SERVICEMONITOR ==="
cat <<EOF | kubectl apply -f -
apiVersion: monitoring.coreos.com/v1
kind: ServiceMonitor
metadata:
  name: carta-controller-monitor
  namespace: $NAMESPACE
  labels:
    app: carta-controller
spec:
  selector:
    matchLabels:
      app: carta-controller
  endpoints:
  - port: http
    interval: 30s
    path: /metrics
EOF

# Create monitoring access script
echo ""
echo "=== CREATING MONITORING ACCESS SCRIPT ==="
cat <<'EOF' > monitoring/access-monitoring.sh
#!/bin/bash

echo "=== CARTA EXPERIMENT MONITORING ACCESS ==="
echo ""

# Get pod names
PROMETHEUS_POD=$(kubectl get pods -n monitoring | grep prometheus | grep Running | awk '{print $1}' | head -1)
GRAFANA_POD=$(kubectl get pods -n monitoring | grep grafana | grep Running | awk '{print $1}' | head -1)

echo "📊 PROMETHEUS ACCESS:"
echo "   kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090"
echo "   Then open: http://localhost:9090"
echo ""

echo "📈 GRAFANA ACCESS:"
echo "   kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80"
echo "   Then open: http://localhost:3000"
echo "   Username: admin"
echo "   Password: prom-operator"
echo ""

echo "🔍 KEY METRICS TO MONITOR:"
echo "   - Controller CPU: rate(container_cpu_usage_seconds_total{pod=~\"carta-controller-.*\"}[5m])"
echo "   - Controller Memory: container_memory_working_set_bytes{pod=~\"carta-controller-.*\"}"
echo "   - Backend Pod Count: count(kube_pod_info{pod=~\"carta-backend-.*\"})"
echo "   - Traefik Requests: rate(traefik_http_requests_total[5m])"
echo ""

echo "🚀 STARTING PORT FORWARDS..."
echo "Press Ctrl+C to stop"
echo ""

# Start port forwards in background
kubectl port-forward -n monitoring svc/monitoring-kube-prometheus-prometheus 9090:9090 &
PROMETHEUS_PID=$!

kubectl port-forward -n monitoring svc/monitoring-grafana 3000:80 &
GRAFANA_PID=$!

# Wait for user to stop
trap "kill $PROMETHEUS_PID $GRAFANA_PID; exit" INT
wait
EOF

chmod +x monitoring/access-monitoring.sh

# Create experiment monitoring script
echo ""
echo "=== CREATING EXPERIMENT MONITORING SCRIPT ==="
cat <<'EOF' > monitoring/experiment-monitor.sh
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
EOF

chmod +x monitoring/experiment-monitor.sh

echo "✅ Monitoring setup complete!"
echo ""
echo "📋 NEXT STEPS:"
echo "1. Access monitoring: ./monitoring/access-monitoring.sh"
echo "2. Monitor experiments: ./monitoring/experiment-monitor.sh"
echo "3. Check Traefik metrics: http://localhost:9090/targets"
echo ""
echo "🎯 READY FOR EXPERIMENTS!"
