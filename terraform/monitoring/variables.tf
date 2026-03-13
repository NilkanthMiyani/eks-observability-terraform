variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
}

variable "namespace" {
  description = "Namespace for monitoring components"
  type        = string
  default     = "monitoring"
}

variable "cluster_endpoint" {
  description = "EKS cluster endpoint"
  type        = string
}

variable "cluster_ca_cert" {
  description = "EKS cluster CA certificate"
  type        = string
  sensitive   = true
}

variable "oidc_provider_arn" {
  description = "OIDC provider ARN"
  type        = string
}

variable "oidc_provider_url" {
  description = "OIDC provider URL"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "prometheus_retention" {
  description = "Prometheus retention period"
  type        = string
  default     = "15d"
}

variable "grafana_admin_password" {
  description = "Grafana admin password"
  type        = string
  sensitive   = true
}

variable "grafana_admin_password_secret_arn" {
  description = "Optional Secrets Manager secret ARN for Grafana admin password"
  type        = string
  default     = null
}

variable "enable_grafana_ingress_tls" {
  description = "Enable ALB ingress with TLS termination for Grafana"
  type        = bool
  default     = false
}

variable "grafana_acm_certificate_arn" {
  description = "ACM certificate ARN for Grafana TLS ingress"
  type        = string
  default     = null
}

variable "grafana_domain_name" {
  description = "Optional host for Grafana ingress"
  type        = string
  default     = null
}

variable "waf_web_acl_arn" {
  description = "Optional WAFv2 Web ACL ARN to attach to Grafana ALB ingress"
  type        = string
  default     = null
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "loki_logs_bucket_force_destroy" {
  description = "Whether Loki S3 bucket objects can be force-destroyed"
  type        = bool
  default     = false
}
