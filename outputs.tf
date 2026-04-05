# outputs.tf
# Output values for tf-lab-core-platform
# Exposes VPC ID, CIDR, DC private IP, and ADFS NLB DNS name for consumption by tf-lab-dynamics-crm

output "vpc_id" {
  description = "ID of the core-platform VPC"
  value       = aws_vpc.core.id
}

output "vpc_cidr" {
  description = "CIDR block of the core-platform VPC"
  value       = aws_vpc.core.cidr_block
}

output "dc_private_ip" {
  description = "Private IP of the Domain Controller (use as DNS server in peer VPCs)"
  value       = aws_instance.dc.private_ip
}

output "adfs_nlb_dns_name" {
  description = "DNS name of the ADFS Network Load Balancer"
  value       = aws_lb.adfs.dns_name
}

output "vpc_peering_connection_id" {
  description = "VPC peering connection ID (needed by tf-lab-dynamics-crm to add its route)"
  value       = aws_vpc_peering_connection.dynamics_crm.id
}

output "route53_zone_id" {
  description = "Route 53 private hosted zone ID (for associating the peer VPC)"
  value       = aws_route53_zone.core.zone_id
}
