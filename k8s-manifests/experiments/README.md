# Ingress & Scaling Experiments

Alternate Kubernetes manifests for comparative research. Apply **one** ingress variant at a time alongside the base CARTA stack from `carta-app/`.

| Manifest | Purpose |
|----------|---------|
| `08-carta-nginx-ingress.yaml` | NGINX ingress with WebSocket timeouts and cookie affinity |
| `09-traefik-ingress-no-affinity.yaml` | Traefik without sticky sessions (round-robin baseline) |
| `experiment-1-hybrid-scaling.yaml` | Controller horizontal scaling experiment |

```bash
# Example: switch to NGINX ingress for an experiment run
kubectl delete ingress carta-traefik-ingress -n carta-app --ignore-not-found
kubectl apply -f 08-carta-nginx-ingress.yaml
echo "154.114.10.189 carta-nginx.local" | sudo tee -a /etc/hosts
```

See the [main README](../../README.md) for full experiment workflow and monitoring scripts.
