# variables.tf
# Input variables for tf-lab-core-platform
# Defines configurable parameters like CIDRs, instance types, domain details, and personal IP

variable "aws_region" {
  description = "AWS region to deploy resources into"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name used for tagging"
  type        = string
  default     = "lab"
}

# ── Networking ────────────────────────────────────────────────────────────────

variable "vpc_cidr" {
  description = "CIDR block for the core-platform VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public subnet (NLB)"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for the private subnet (DC, ADFS)"
  type        = string
  default     = "10.0.2.0/24"
}

variable "availability_zone" {
  description = "Availability zone to deploy subnets into"
  type        = string
  default     = "us-east-1a"
}

# ── Instance configuration ────────────────────────────────────────────────────

variable "dc_instance_type" {
  description = "EC2 instance type for the Domain Controller"
  type        = string
  default     = "t3.medium"
}

variable "adfs_instance_type" {
  description = "EC2 instance type for the ADFS server"
  type        = string
  default     = "t3.medium"
}

variable "key_pair_name" {
  description = "Name of the EC2 key pair for RDP/SSH access"
  type        = string
}

# ── Domain configuration ──────────────────────────────────────────────────────

variable "domain_name" {
  description = "Active Directory domain name (e.g. lab.internal)"
  type        = string
  default     = "lab.internal"
}

variable "domain_netbios_name" {
  description = "NetBIOS name for the AD domain (e.g. LAB)"
  type        = string
  default     = "LAB"
}

# ── Access control ────────────────────────────────────────────────────────────

variable "personal_ip_cidr" {
  description = "Your public IP in CIDR notation for security group ingress (e.g. 1.2.3.4/32)"
  type        = string
}

# ── VPC peering (dynamics-crm) ────────────────────────────────────────────────

variable "peer_vpc_id" {
  description = "VPC ID of the tf-lab-dynamics-crm VPC to peer with"
  type        = string
}

variable "peer_vpc_cidr" {
  description = "CIDR block of the tf-lab-dynamics-crm VPC"
  type        = string
}

# ── Static IPs ────────────────────────────────────────────────────────────────

variable "dc_private_ip" {
  description = "Static private IP for the Domain Controller (must be within private_subnet_cidr)"
  type        = string
  default     = "10.0.2.10"
}

# ── Scheduler ─────────────────────────────────────────────────────────────────

variable "scheduler_stop_cron" {
  description = "EventBridge cron expression for stopping instances (UTC). Default: 10 PM UTC Mon–Fri"
  type        = string
  default     = "cron(0 22 ? * MON-FRI *)"
}

variable "scheduler_start_cron" {
  description = "EventBridge cron expression for starting instances (UTC). Default: 8 AM UTC Mon–Fri"
  type        = string
  default     = "cron(0 8 ? * MON-FRI *)"
}
