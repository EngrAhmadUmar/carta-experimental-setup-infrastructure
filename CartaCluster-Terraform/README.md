# CartaCluster — OpenStack Kubernetes Provisioning

Terraform configuration to provision a **multi-node Kubernetes cluster** on ilifu OpenStack, integrated with [Kubespray](https://github.com/kubernetes-sigs/kubespray) for cluster installation.

## Quick Start

### Prerequisites

- [Terraform](https://www.terraform.io/) ≥ 0.14  
- [Ansible](https://docs.ansible.com/)  
- OpenStack credentials (`clouds.yaml` or `openrc`)  
- SSH key pair registered in Glance  
- Floating IP pool available  

### 1. Configure cluster variables

```bash
cd CartaCluster-Terraform
cp sample-inventory/cluster.tfvars cluster.tfvars   # gitignored — edit for your cloud
```

Edit `cluster.tfvars` with your ilifu flavor IDs, image, network, and node counts.

### 2. Initialize and apply Terraform

```bash
terraform init
terraform apply -var-file=cluster.tfvars
```

This creates network, security groups, VMs, and floating IPs. The `hosts` script generates a Kubespray dynamic inventory from `.tfstate`.

### 3. Install Kubernetes with Kubespray

Clone Kubespray separately (not included in this repo):

```bash
git clone https://github.com/kubernetes-sigs/kubespray.git
cd kubespray
# Link or copy inventory from CartaCluster-Terraform after apply
ansible-playbook -i inventory/<cluster>/hosts cluster.yml
```

Copy `group_vars/` from this directory's `sample-inventory/` or `group_vars/all/` into your Kubespray inventory and set `cloud_provider: openstack`.

### 4. Deploy CARTA

Once `kubectl` works against the new cluster, follow the main [README](../README.md) to apply `k8s-manifests/`.

## Module Layout

| Module | Responsibility |
|--------|----------------|
| `modules/network` | Private subnet, router, security groups |
| `modules/ips` | Floating IP allocation |
| `modules/compute` | VM instances, cloud-init, bastion |
| `modules/loadbalancer` | Optional Octavia LB for API server |

## Files Not Committed

Per `.gitignore`:

- `*.tfstate`, `*.tfstate.backup`  
- `*.tfvars` (except `sample-inventory/cluster.tfvars`)  
- `.terraform/`  

## Upstream Reference

This layout follows the [Kubespray OpenStack Terraform](https://github.com/kubernetes-sigs/kubespray/tree/master/contrib/terraform/openstack) pattern. See the upstream README for full variable documentation.
