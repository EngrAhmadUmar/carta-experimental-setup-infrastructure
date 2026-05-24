# CARTA on ilifu: Kubernetes Infrastructure for Research

Infrastructure-as-code for deploying [CARTA](https://carta-astro.org/) (Collaborative Astronomy Data Analysis) on the **ilifu OpenStack** cloud. This repository supports reproducible research on Kubernetes ingress performance, load balancing, and scaling for scientific visualization workloads.

## What This Repository Contains

| Component | Purpose |
|-----------|---------|
| [`k8s-manifests/`](k8s-manifests/) | Kubernetes manifests for CARTA, LDAP/MongoDB foundation, monitoring, and deployment scripts |
| [`CartaCluster-Terraform/`](CartaCluster-Terraform/) | Terraform modules to provision a multi-node Kubernetes cluster on OpenStack (Kubespray-ready) |
| [`monitoring/`](monitoring/) | Helper scripts for Prometheus/Grafana experiment metrics collection |

## Architecture

CARTA uses a **controller + per-user backend** model. When a user logs in, the controller creates a dedicated backend pod that mounts shared astronomical datasets.

```mermaid
flowchart TB
    subgraph External
        Browser[Browser / ICD-RxJS test suite]
    end

    subgraph Ingress["Ingress layer (experiments)"]
        Traefik[Traefik - k3s default]
        Nginx[NGINX Ingress Controller]
    end

    subgraph carta-app["Namespace: carta-app"]
        Controller[CARTA Controller<br/>replicas: 3]
        MongoDB[(MongoDB)]
        Backend1[Backend Pod - User 1]
        Backend2[Backend Pod - User N]
        PVC[(Shared PVC<br/>30GB datasets)]
    end

    subgraph carta["Namespace: carta (foundation)"]
        LDAP[OpenLDAP]
    end

    Browser --> Traefik
    Browser --> Nginx
    Traefik --> Controller
    Nginx --> Controller
    Controller --> LDAP
    Controller --> MongoDB
    Controller -->|creates via K8s API| Backend1
    Controller -->|creates via K8s API| Backend2
    Backend1 --> PVC
    Backend2 --> PVC
```

### Request flow

```
Browser → Ingress (Traefik or NGINX) → CARTA Controller → Backend Pod (1 per session)
                                          ↓
                                    LDAP + MongoDB
```

- **HTTP (3003)** — dashboard and REST API  
- **WebSocket (3001)** — real-time visualization updates  
- **Shared storage** — hostPath PV backed by an OpenStack volume at `/data/carta-shared` on the node

## Repository Layout

```
idia-carta-k8s/
├── README.md                          # This file
├── verify-cluster.sh                  # Cluster health checks
├── k8s-manifests/
│   ├── carta-foundation/              # LDAP + MongoDB (optional base layer)
│   ├── carta-app/                     # CARTA controller, MongoDB, RBAC, ingress
│   ├── experiments/                   # Alternate ingress & scaling configs
│   ├── monitoring/                    # Prometheus, Grafana, dashboards
│   ├── scripts/                       # deploy-carta-*.sh
│   └── k3s-config.yaml.example        # Kubeconfig template (copy & fill locally)
├── CartaCluster-Terraform/            # OpenStack → VMs → Kubespray inventory
│   ├── modules/                       # network, compute, ips, loadbalancer
│   └── sample-inventory/              # Kubespray Ansible variables
└── monitoring/                        # Experiment metrics scripts
```

## Deployment Paths

Two approaches were used during this research project:

### Path A: k3s on a single VM (primary for CARTA experiments)

Lightweight k3s on one ilifu VM with Traefik built in. Best for fast iteration on CARTA ingress and load tests.

```mermaid
flowchart LR
    OS[ilifu OpenStack VM] --> K3s[k3s + Traefik]
    K3s --> Manifests[kubectl apply k8s-manifests/]
    Manifests --> CARTA[CARTA stack running]
```

**Prerequisites:** `kubectl`, kubeconfig for the cluster, SSH to the VM, 30GB volume mounted at `/data/carta-shared`.

```bash
# 1. Copy and configure kubeconfig (never commit the real file)
cp k8s-manifests/k3s-config.yaml.example k8s-manifests/k3s-config.yaml
# Edit server URL and credentials

# 2. Foundation (LDAP) — optional if using carta-app bundled MongoDB
kubectl apply -f k8s-manifests/carta-foundation/

# 3. CARTA application (automated)
cd k8s-manifests/scripts && ./deploy-carta-app.sh

# Or apply manifests manually in order: 01 → 02 → 04 → 05 → 06 → 07
```

### Path B: Multi-node cluster via Terraform + Kubespray

Full Kubernetes on multiple OpenStack nodes. Use when you need a production-like cluster topology.

```mermaid
flowchart LR
    TF[Terraform apply] --> VMs[OpenStack VMs]
    VMs --> KS[Kubespray Ansible]
    KS --> K8s[Multi-node Kubernetes]
    K8s --> App[Deploy k8s-manifests/]
```

See [`CartaCluster-Terraform/README.md`](CartaCluster-Terraform/README.md) for Terraform variables, `cluster.tfvars`, and Kubespray steps. Kubespray itself is **not** vendored in this repo — clone [kubernetes-sigs/kubespray](https://github.com/kubernetes-sigs/kubespray) separately.

## Accessing CARTA

Add a hosts entry (replace IP with your cluster floating IP):

```bash
echo "154.114.10.189 carta-traefik.local" | sudo tee -a /etc/hosts
```

| Mode | URL |
|------|-----|
| Via Traefik ingress | http://carta-traefik.local |
| Port-forward (dev) | `kubectl -n carta-app port-forward svc/carta-controller-service 3003:3003 3001:3001` then http://carta.local |

## Ingress Experiments

The default manifest uses **Traefik** (`07-carta-ingress.yaml`). Alternate configs for comparative research live in [`k8s-manifests/experiments/`](k8s-manifests/experiments/):

| File | Ingress controller | Notes |
|------|-------------------|-------|
| `08-carta-nginx-ingress.yaml` | NGINX | Long WebSocket timeouts, cookie affinity |
| `09-traefik-ingress-no-affinity.yaml` | Traefik | No sticky sessions (baseline comparison) |
| `experiment-1-hybrid-scaling.yaml` | — | Controller HPA / scaling experiment |

Apply an experiment manifest instead of (or in addition to) the default ingress when running A/B tests.

## Monitoring

Prometheus and Grafana manifests are under `k8s-manifests/monitoring/`. Helper scripts in `monitoring/`:

```bash
./monitoring/setup-monitoring.sh      # Verify Prometheus/Grafana
./monitoring/experiment-monitor.sh    # Live experiment dashboard
./monitoring/fetch-metrics.sh <name>  # Snapshot metrics to disk
./verify-cluster.sh                   # Full cluster verification
```

Import `k8s-manifests/monitoring/carta-complete-dashboard.json` into Grafana for CARTA-specific panels (Traefik rates, pod CPU, backend count).

## Key Design Decisions

| Decision | Rationale |
|----------|-----------|
| **k3s** for single-node work | Faster setup than full Kubespray; Traefik included |
| **hostPath + OpenStack volume** | Shared FITS/HDF5 datasets across all backend pods |
| **Privileged controller + cluster RBAC** | Controller must create/manage backend pods via the Kubernetes API |
| **3 controller replicas** | Ingress load balancing and HA during 45+ concurrent backend tests |
| **Separate experiment ingresses** | Isolate Traefik vs NGINX and affinity vs no-affinity comparisons |

## Research Goals

This baseline enables investigation of:

- Ingress controller impact on WebSocket-heavy visualization traffic  
- Load balancing and session affinity (sticky cookies vs round-robin)  
- Auto-scaling under concurrent users (ICD-RxJS load tests)  
- Infrastructure metrics correlation with user-perceived latency  

## Troubleshooting

| Symptom | Likely cause | Check |
|---------|--------------|-------|
| Backend pods not starting | PVC not bound | `kubectl -n carta-app get pvc` |
| Login fails | LDAP unreachable | `kubectl -n carta get pods` |
| Datasets missing | Volume not mounted on node | `ls /data/carta-shared` on VM |
| Ingress 404 / timeout | Wrong host or security group | Traefik/NGINX pods, floating IP rules |
| Controller 409 on scale-up | Stale backend records in MongoDB | See controller logs; clear orphaned session docs |

```bash
kubectl -n carta-app get pods
kubectl -n carta-app logs -l app=carta-controller --tail=100
kubectl -n carta-app get ingress
```

## Security Notes

**Do not commit:**

- `k8s-manifests/k3s-config.yaml` (use the `.example` template)  
- SSH private keys (`*.pem`, `ilifu-k8s-key`)  
- `terraform.tfvars` with cloud credentials  
- Terraform state files (`.tfstate`)

Default passwords in manifests are for **research only** — change before any production use.

## License & Attribution

- CARTA: [carta-astro.org](https://carta-astro.org/)  
- Kubespray / Terraform OpenStack modules: derived from [kubernetes-sigs/kubespray](https://github.com/kubernetes-sigs/kubespray)  
- ilifu cloud: [ilifu.ac.za](https://www.ilifu.ac.za/)
