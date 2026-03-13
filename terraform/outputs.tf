output "eks_cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "EKS cluster endpoint"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_version" {
  description = "EKS cluster version"
  value       = module.eks.cluster_version
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.networking.vpc_id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = module.networking.vpc_cidr
}

output "grafana_url" {
  description = "Grafana access URL"
  value       = module.monitoring.grafana_url
}

output "prometheus_url" {
  description = "Prometheus access URL"
  value       = module.monitoring.prometheus_url
}

output "hello_world_service_url" {
  description = "Hello World App URL"
  value       = module.apps.hello_world_service_url
}

output "configure_kubectl_command" {
  description = "Command to configure kubectl"
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${module.eks.cluster_name}"
}

output "monitoring_namespace" {
  description = "Monitoring namespace"
  value       = module.monitoring.namespace
}

output "apps_namespace" {
  description = "Apps namespace"
  value       = module.apps.namespace
}
