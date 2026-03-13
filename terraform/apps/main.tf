# Namespace for applications
resource "kubernetes_namespace" "apps" {
  metadata {
    name = "apps"

    labels = {
      name        = "apps"
      environment = var.environment
    }
  }
}

# Hello World Deployment
resource "kubernetes_deployment" "hello_world" {
  metadata {
    name      = "hello-world"
    namespace = kubernetes_namespace.apps.metadata[0].name

    labels = {
      app = "hello-world"
    }
  }

  spec {
    replicas = var.app_replicas

    selector {
      match_labels = {
        app = "hello-world"
      }
    }

    template {
      metadata {
        labels = {
          app = "hello-world"
        }
      }

      spec {
        container {
          image = "paulbouwer/hello-kubernetes:1.10"
          name  = "hello-world"

          port {
            container_port = 8080
          }
        }
      }
    }
  }

  depends_on = [kubernetes_namespace.apps]
}

# Hello World Service
resource "kubernetes_service" "hello_world" {
  metadata {
    name      = "hello-world"
    namespace = kubernetes_namespace.apps.metadata[0].name

    labels = {
      app = "hello-world"
    }
  }

  spec {
    selector = {
      app = "hello-world"
    }

    port {
      name        = "http"
      port        = 80
      target_port = 8080
      protocol    = "TCP"
    }

    type = "ClusterIP"
  }

  depends_on = [kubernetes_deployment.hello_world]
}

# Hello World Ingress with AWS Load Balancer Controller
resource "kubernetes_ingress_v1" "hello_world" {
  metadata {
    name      = "hello-world"
    namespace = kubernetes_namespace.apps.metadata[0].name

    annotations = {
      "kubernetes.io/ingress.class"           = "alb"
      "alb.ingress.kubernetes.io/scheme"      = "internet-facing"
      "alb.ingress.kubernetes.io/target-type" = "ip"
    }
  }

  spec {
    rule {
      http {
        path {
          path      = "/"
          path_type = "Prefix"

          backend {
            service {
              name = kubernetes_service.hello_world.metadata[0].name
              port {
                number = 80
              }
            }
          }
        }
      }
    }
  }

  depends_on = [kubernetes_service.hello_world]
}
