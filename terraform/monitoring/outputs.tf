output "namespace" {
  description = "Monitoring namespace"
  value       = kubernetes_namespace.monitoring.metadata[0].name
}

output "prometheus_url" {
  description = "Prometheus URL (internal cluster service)"
  value       = "http://prometheus-kube-prometheus-prometheus.monitoring.svc.cluster.local:9090"
}

output "grafana_url" {
  description = "Grafana URL (external LoadBalancer or TLS Ingress)"
  value = var.enable_grafana_ingress_tls ? try(
    "https://${kubernetes_ingress_v1.grafana_tls[0].status[0].load_balancer[0].ingress[0].hostname}",
    "TLS ingress enabled, waiting for ALB hostname..."
  ) : try(
    "http://${data.kubernetes_service.grafana.status[0].load_balancer[0].ingress[0].hostname}",
    "LoadBalancer pending, checking status..."
  )
}

data "kubernetes_service" "grafana" {
  metadata {
    name      = "prometheus-grafana"
    namespace = kubernetes_namespace.monitoring.metadata[0].name
  }
  depends_on = [helm_release.prometheus]
}

output "loki_url" {
  description = "Loki URL (internal, via gateway)"
  value       = "http://loki-gateway.${kubernetes_namespace.monitoring.metadata[0].name}.svc.cluster.local"
}

output "grafana_username" {
  description = "Grafana username"
  value       = "admin"
}

output "grafana_password" {
  description = "Grafana password"
  value       = local.grafana_admin_password
  sensitive   = true
}
