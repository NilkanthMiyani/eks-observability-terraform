variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "eks_cluster_version" {
  description = "EKS cluster version"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs"
  type        = list(string)
}

variable "public_subnet_ids" {
  description = "Public subnet IDs"
  type        = list(string)
}

variable "node_group_1_name" {
  description = "Node group 1 name"
  type        = string
}

variable "node_group_2_name" {
  description = "Node group 2 name"
  type        = string
}

variable "node_group_1_size" {
  description = "Node group 1 desired size"
  type        = number
}

variable "node_group_2_size" {
  description = "Node group 2 desired size"
  type        = number
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "disk_size" {
  description = "EBS disk size in GB"
  type        = number
}
