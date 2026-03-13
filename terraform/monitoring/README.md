# Monitoring Module README

This module provisions a production-oriented Kubernetes monitoring and logging stack on EKS using Terraform + Helm.

It installs:
- Metrics stack (Prometheus, Alertmanager, Grafana, exporters)
- Log aggregation stack (Loki + Promtail)
- Supporting AWS resources for Loki object storage (S3 + IAM role/policy)
- Optional ALB + TLS ingress for Grafana

## What This Module Creates

Infrastructure and Kubernetes resources created by this module:

- Kubernetes namespace: `monitoring` (default)
- Kubernetes StorageClass: `gp3` (EBS CSI)
- AWS S3 bucket for Loki logs (versioning, SSE, lifecycle, public access blocked)
- AWS IAM role and policy for Loki (IRSA)
- Helm release for kube-prometheus-stack
- Helm release for Loki
- Helm release for Promtail
- Optional AWS ALB Ingress for Grafana HTTPS

## Helm Charts Used

The following Helm charts are installed directly by this module:

1. kube-prometheus-stack
- Repository: https://prometheus-community.github.io/helm-charts
- Chart: kube-prometheus-stack
- Version: 65.2.0
- Purpose:
  - Prometheus server for metrics collection and storage
  - Alertmanager for alerting
  - Grafana for dashboards
  - Kubernetes exporters such as node-exporter and kube-state-metrics

2. Loki
- Repository: https://grafana.github.io/helm-charts
- Chart: loki
- Version: 5.47.2
- Purpose:
  - Centralized log storage and querying
  - Uses S3 object storage backend
  - Deployed in SimpleScalable mode with read/write/backend components

3. Promtail
- Repository: https://grafana.github.io/helm-charts
- Chart: promtail
- Version: 6.16.6
- Purpose:
  - DaemonSet log collector running on cluster nodes
  - Discovers pod logs and pushes them to Loki gateway

## How the Components Work Together

1. Prometheus scrapes metrics from Kubernetes components and exporters.
2. Grafana visualizes metrics from Prometheus and logs from Loki.
3. Promtail tails pod log files on nodes and sends them to Loki.
4. Loki stores index/chunks in S3 and serves queries back to Grafana.
5. Optional Grafana ingress exposes Grafana publicly via ALB + TLS.

## Prerequisites

Before using this module:

- EKS cluster must already exist
- EKS OIDC provider must be enabled
- AWS Load Balancer Controller should be installed if using ALB ingress
- EBS CSI driver should be installed (for `gp3` StorageClass PVCs)
- Terraform and AWS credentials configured

## Usage Through Root Terraform Module

This repository already wires the monitoring module in `terraform/main.tf`.

### 1. Copy tfvars template

From the `terraform` directory:

```powershell
# PowerShell
Copy-Item terraform.tfvars.example terraform.tfvars
```

```bash
# Linux/macOS
cp terraform.tfvars.example terraform.tfvars
```

### 2. Set monitoring-related variables

At minimum, ensure the following are set in `terraform.tfvars`:

```hcl
aws_region             = "us-east-1"
prometheus_retention   = "15d"
grafana_admin_password = "ChangeMeStrongPassword"

# Optional but recommended for secret management
# grafana_admin_password_secret_arn = "arn:aws:secretsmanager:...:secret:..."

# Optional TLS ingress for Grafana
# enable_grafana_ingress_tls = true
# grafana_acm_certificate_arn = "arn:aws:acm:..."
# grafana_domain_name         = "grafana.example.com"
# waf_web_acl_arn             = "arn:aws:wafv2:..."
```

### 3. Initialize and apply

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

## Optional: Use Module Standalone

If you want to consume this module from another Terraform stack:

```hcl
module "monitoring" {
  source = "./monitoring"

  cluster_name                      = module.eks.cluster_name
  cluster_endpoint                  = module.eks.cluster_endpoint
  cluster_ca_cert                   = module.eks.cluster_ca_cert
  oidc_provider_arn                 = module.eks.oidc_provider_arn
  oidc_provider_url                 = module.eks.oidc_provider_url
  aws_region                        = var.aws_region
  prometheus_retention              = var.prometheus_retention
  grafana_admin_password            = var.grafana_admin_password
  grafana_admin_password_secret_arn = var.grafana_admin_password_secret_arn
  enable_grafana_ingress_tls        = var.enable_grafana_ingress_tls
  grafana_acm_certificate_arn       = var.grafana_acm_certificate_arn
  grafana_domain_name               = var.grafana_domain_name
  waf_web_acl_arn                   = var.waf_web_acl_arn
  loki_logs_bucket_force_destroy    = var.loki_logs_bucket_force_destroy
  environment                       = var.environment
  project_name                      = var.project_name
}
```

## Important Configuration Defaults

### Prometheus / Grafana
- Prometheus retention defaults to `15d`
- Prometheus PVC: 50Gi using `gp3`
- Grafana PVC: 10Gi using `gp3`
- Grafana service type:
  - `LoadBalancer` when TLS ingress is disabled
  - `ClusterIP` when TLS ingress is enabled

### Loki
- Deployment mode: `SimpleScalable`
- Object store: S3
- Data retention in Loki limits: `30d`
- S3 lifecycle rule expires current and noncurrent objects at 30 days

### Promtail
- Runs as DaemonSet and scrapes Kubernetes pod logs
- Pushes to Loki gateway service inside the monitoring namespace

## Inputs You Will Most Commonly Tune

- `prometheus_retention`
- `grafana_admin_password` or `grafana_admin_password_secret_arn`
- `enable_grafana_ingress_tls`
- `grafana_acm_certificate_arn`
- `grafana_domain_name`
- `waf_web_acl_arn`
- `loki_logs_bucket_force_destroy`
- `namespace`

See all input variables in `variables.tf`.

## Outputs

This module exports:

- `namespace`
- `prometheus_url` (internal service URL)
- `grafana_url` (LoadBalancer URL or ALB hostname URL)
- `loki_url` (internal gateway URL)
- `grafana_username` (admin)
- `grafana_password` (sensitive)

## Verification Commands

After apply, verify resources:

```bash
kubectl get ns monitoring
kubectl get pods -n monitoring
helm list -n monitoring
```

Check services/ingress:

```bash
kubectl get svc -n monitoring
kubectl get ingress -n monitoring
```

## Security Notes

- Prefer `grafana_admin_password_secret_arn` over plaintext passwords in tfvars
- Loki S3 bucket has public access blocked and server-side encryption enabled
- Keep `loki_logs_bucket_force_destroy = false` for production safety
- Restrict public Grafana access with domain, TLS, and optional WAF

## Troubleshooting

1. Grafana URL shows pending
- For non-TLS mode, wait for LoadBalancer provisioning.
- For TLS mode, wait for ALB hostname in ingress status.

2. Promtail not shipping logs
- Check Promtail pods and logs in monitoring namespace.
- Confirm Loki gateway service is reachable from Promtail.

3. Loki S3 access errors
- Verify IRSA role annotation exists on Loki service account.
- Confirm OIDC provider URL/ARN and IAM policy attachment are correct.

## Files in This Module

- `main.tf`: resources, Helm releases, S3/IAM, optional ingress
- `variables.tf`: input variables
- `outputs.tf`: module outputs
- `prometheus-values.yaml`: kube-prometheus-stack values
- `loki-values.yaml`: Loki values
- `promtail-values.yaml`: Promtail values
