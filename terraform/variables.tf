variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "k8s-monitoring"
}

variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "eks_cluster_version" {
  description = "EKS cluster version"
  type        = string
  default     = "1.29"
}

variable "node_group_1_name" {
  description = "Node group 1 name"
  type        = string
  default     = "monitoring-group"
}

variable "node_group_2_name" {
  description = "Node group 2 name"
  type        = string
  default     = "apps-group"
}

variable "node_group_1_size" {
  description = "Node group 1 desired size"
  type        = number
  default     = 2
}

variable "node_group_2_size" {
  description = "Node group 2 desired size"
  type        = number
  default     = 1
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.medium"
}

variable "disk_size" {
  description = "EBS disk size in GB"
  type        = number
  default     = 50
}

variable "app_replicas" {
  description = "Number of replicas for hello world app"
  type        = number
  default     = 3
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
  default     = null
}

variable "grafana_admin_password_secret_arn" {
  description = "Optional Secrets Manager ARN containing Grafana admin password"
  type        = string
  default     = null
}

variable "enable_grafana_ingress_tls" {
  description = "Enable ALB ingress with TLS for Grafana"
  type        = bool
  default     = false
}

variable "grafana_acm_certificate_arn" {
  description = "ACM certificate ARN for Grafana ingress TLS"
  type        = string
  default     = null
}

variable "grafana_domain_name" {
  description = "Optional DNS host for Grafana ingress"
  type        = string
  default     = null
}

variable "waf_web_acl_arn" {
  description = "Optional WAFv2 Web ACL ARN to attach to Grafana ingress"
  type        = string
  default     = null
}

variable "loki_logs_bucket_force_destroy" {
  description = "Allow force destroy for Loki logs bucket"
  type        = bool
  default     = false
}
