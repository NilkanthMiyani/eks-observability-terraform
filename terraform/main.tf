# Root module - orchestrates all components

# Networking
module "networking" {
  source = "./networking"

  project_name = var.project_name
  environment  = var.environment
  vpc_cidr     = var.vpc_cidr
}

# EKS Cluster
module "eks" {
  source = "./eks"

  project_name        = var.project_name
  environment         = var.environment
  eks_cluster_version = var.eks_cluster_version
  vpc_id              = module.networking.vpc_id
  private_subnet_ids  = module.networking.private_subnet_ids
  public_subnet_ids   = module.networking.public_subnet_ids
  node_group_1_name   = var.node_group_1_name
  node_group_2_name   = var.node_group_2_name
  node_group_1_size   = var.node_group_1_size
  node_group_2_size   = var.node_group_2_size
  instance_type       = var.instance_type
  disk_size           = var.disk_size

  depends_on = [module.networking]
}

# Apps - Comment/uncomment as needed
module "apps" {
  source = "./apps"

  cluster_name      = module.eks.cluster_name
  cluster_endpoint  = module.eks.cluster_endpoint
  cluster_ca_cert   = module.eks.cluster_ca_cert
  oidc_provider_arn = module.eks.oidc_provider_arn
  app_replicas      = var.app_replicas
  environment       = var.environment
  project_name      = var.project_name

  depends_on = [module.eks]
}

# Monitoring - Comment/uncomment as needed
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

  depends_on = [module.eks, module.apps]
}
