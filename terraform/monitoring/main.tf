resource "kubernetes_namespace" "monitoring" {
  metadata {
    name = var.namespace

    labels = {
      name        = var.namespace
      environment = var.environment
    }
  }
}

# gp3 StorageClass for all monitoring PVCs
resource "kubernetes_storage_class" "gp3" {
  metadata {
    name = "gp3"
  }

  storage_provisioner = "ebs.csi.aws.com"
  reclaim_policy      = "Delete"
  volume_binding_mode = "WaitForFirstConsumer"

  parameters = {
    type   = "gp3"
    fsType = "ext4"
  }

  allow_volume_expansion = true
}

data "aws_caller_identity" "current" {}

# Loki log storage bucket (production hardened defaults)
resource "aws_s3_bucket" "loki_logs" {
  bucket        = "${var.project_name}-${var.environment}-${data.aws_caller_identity.current.account_id}-loki-logs"
  force_destroy = var.loki_logs_bucket_force_destroy
}

resource "aws_s3_bucket_versioning" "loki_logs" {
  bucket = aws_s3_bucket.loki_logs.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "loki_logs" {
  bucket = aws_s3_bucket.loki_logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "loki_logs" {
  bucket = aws_s3_bucket.loki_logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "loki_logs" {
  bucket = aws_s3_bucket.loki_logs.id

  rule {
    id     = "expire-old-logs"
    status = "Enabled"

    # An empty filter means the rule applies to the entire bucket
    filter {}

    expiration {
      days = 30
    }

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

data "aws_iam_policy_document" "loki_irsa_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:${var.namespace}:loki"]
    }
  }
}

resource "aws_iam_role" "loki_irsa" {
  name               = "${var.project_name}-${var.environment}-loki-irsa"
  assume_role_policy = data.aws_iam_policy_document.loki_irsa_assume.json
}

data "aws_iam_policy_document" "loki_s3_access" {
  statement {
    effect = "Allow"
    actions = [
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.loki_logs.arn
    ]
  }

  statement {
    effect = "Allow"
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject"
    ]
    resources = [
      "${aws_s3_bucket.loki_logs.arn}/*"
    ]
  }
}

resource "aws_iam_policy" "loki_s3_access" {
  name   = "${var.project_name}-${var.environment}-loki-s3-access"
  policy = data.aws_iam_policy_document.loki_s3_access.json
}

resource "aws_iam_role_policy_attachment" "loki_s3_access" {
  role       = aws_iam_role.loki_irsa.name
  policy_arn = aws_iam_policy.loki_s3_access.arn
}

data "aws_secretsmanager_secret_version" "grafana_admin" {
  count     = var.grafana_admin_password_secret_arn != null ? 1 : 0
  secret_id = var.grafana_admin_password_secret_arn
}

locals {
  grafana_admin_password = var.grafana_admin_password_secret_arn != null ? try(
    jsondecode(data.aws_secretsmanager_secret_version.grafana_admin[0].secret_string)["password"],
    data.aws_secretsmanager_secret_version.grafana_admin[0].secret_string
  ) : var.grafana_admin_password
}

# Prometheus Stack
resource "helm_release" "prometheus" {
  name             = "prometheus"
  namespace        = kubernetes_namespace.monitoring.metadata[0].name
  repository       = "https://prometheus-community.github.io/helm-charts"
  chart            = "kube-prometheus-stack"
  version          = "65.2.0"
  create_namespace = false
  wait             = false

  values = [
    templatefile("${path.module}/prometheus-values.yaml", {
      retention           = var.prometheus_retention
      admin_password      = local.grafana_admin_password
      service_type        = var.enable_grafana_ingress_tls ? "ClusterIP" : "LoadBalancer"
      service_port        = 80
      service_target_port = 3000
    })
  ]

  depends_on = [
    kubernetes_namespace.monitoring
  ]
}

# Loki (standalone chart - scalable deployment)
resource "helm_release" "loki" {
  name             = "loki"
  namespace        = kubernetes_namespace.monitoring.metadata[0].name
  repository       = "https://grafana.github.io/helm-charts"
  chart            = "loki"
  version          = "5.47.2"
  create_namespace = false
  wait             = false

  values = [
    templatefile("${path.module}/loki-values.yaml", {
      loki_s3_bucket       = aws_s3_bucket.loki_logs.bucket
      aws_region           = var.aws_region
      loki_service_account = "loki"
      loki_role_arn        = aws_iam_role.loki_irsa.arn
    })
  ]

  depends_on = [
    kubernetes_namespace.monitoring,
    aws_iam_role_policy_attachment.loki_s3_access
  ]
}

# Promtail (separate chart - DaemonSet log collector)
resource "helm_release" "promtail" {
  name             = "promtail"
  namespace        = kubernetes_namespace.monitoring.metadata[0].name
  repository       = "https://grafana.github.io/helm-charts"
  chart            = "promtail"
  version          = "6.16.6"
  create_namespace = false
  wait             = false

  values = [
    templatefile("${path.module}/promtail-values.yaml", {
      namespace = kubernetes_namespace.monitoring.metadata[0].name
    })
  ]

  depends_on = [
    kubernetes_namespace.monitoring,
    helm_release.loki
  ]
}

resource "kubernetes_ingress_v1" "grafana_tls" {
  count = var.enable_grafana_ingress_tls ? 1 : 0

  metadata {
    name      = "grafana"
    namespace = kubernetes_namespace.monitoring.metadata[0].name

    annotations = merge({
      "kubernetes.io/ingress.class"                    = "alb"
      "alb.ingress.kubernetes.io/scheme"               = "internet-facing"
      "alb.ingress.kubernetes.io/target-type"          = "ip"
      "alb.ingress.kubernetes.io/listen-ports"         = "[{\"HTTP\": 80}, {\"HTTPS\": 443}]"
      "alb.ingress.kubernetes.io/ssl-redirect"         = "443"
      "alb.ingress.kubernetes.io/certificate-arn"      = var.grafana_acm_certificate_arn
      "alb.ingress.kubernetes.io/backend-protocol"     = "HTTP"
      "alb.ingress.kubernetes.io/healthcheck-path"     = "/api/health"
      "alb.ingress.kubernetes.io/load-balancer-attributes" = "routing.http.drop_invalid_header_fields.enabled=true"
    }, var.waf_web_acl_arn != null ? {
      "alb.ingress.kubernetes.io/wafv2-acl-arn" = var.waf_web_acl_arn
    } : {})
  }

  spec {
    dynamic "rule" {
      for_each = var.grafana_domain_name != null ? [var.grafana_domain_name] : [""]
      content {
        host = rule.value != "" ? rule.value : null
        http {
          path {
            path      = "/"
            path_type = "Prefix"

            backend {
              service {
                name = "prometheus-grafana"
                port {
                  number = 80
                }
              }
            }
          }
        }
      }
    }
  }

  depends_on = [helm_release.prometheus]
}
