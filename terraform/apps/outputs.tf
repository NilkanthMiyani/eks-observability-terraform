output "namespace" {
  description = "Apps namespace"
  value       = kubernetes_namespace.apps.metadata[0].name
}

output "hello_world_service_url" {
  description = "Hello World App Service URL"
  value       = try(
    "http://${kubernetes_ingress_v1.hello_world.status[0].load_balancer[0].ingress[0].hostname}",
    "Waiting for load balancer assignment..."
  )
}

output "hello_world_service_name" {
  description = "Hello World App Service Name"
  value       = kubernetes_service.hello_world.metadata[0].name
}

output "hello_world_deployment_name" {
  description = "Hello World App Deployment Name"
  value       = kubernetes_deployment.hello_world.metadata[0].name
}
