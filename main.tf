# main.tf
# Main Terraform configuration file for tf-lab-core-platform
# Defines the shared services infrastructure including VPC, subnets, EC2 instances, NLB, VPC peering, and Route 53

# ── Data sources ──────────────────────────────────────────────────────────────

data "aws_ami" "windows_2022" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["Windows_Server-2022-English-Full-Base-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ── VPC ───────────────────────────────────────────────────────────────────────

resource "aws_vpc" "core" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "core-platform-vpc" }
}

resource "aws_internet_gateway" "core" {
  vpc_id = aws_vpc.core.id

  tags = { Name = "core-platform-igw" }
}

# ── Subnets ───────────────────────────────────────────────────────────────────

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.core.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = true

  tags = { Name = "core-platform-public" }
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.core.id
  cidr_block        = var.private_subnet_cidr
  availability_zone = var.availability_zone

  tags = { Name = "core-platform-private" }
}

# ── Route tables ──────────────────────────────────────────────────────────────

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.core.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.core.id
  }

  tags = { Name = "core-platform-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.core.id

  tags = { Name = "core-platform-private-rt" }
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

# Route private subnet traffic destined for dynamics-crm through the peering connection
resource "aws_route" "private_to_peer" {
  route_table_id            = aws_route_table.private.id
  destination_cidr_block    = var.peer_vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.dynamics_crm.id
}

# ── Security groups ───────────────────────────────────────────────────────────

resource "aws_security_group" "dc" {
  name        = "core-platform-dc-sg"
  description = "Domain Controller - AD, DNS, Kerberos, LDAP from VPC and peer; RDP from personal IP"
  vpc_id      = aws_vpc.core.id

  ingress {
    description = "RDP from personal IP"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.personal_ip_cidr]
  }

  ingress {
    description = "DNS (UDP)"
    from_port   = 53
    to_port     = 53
    protocol    = "udp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  ingress {
    description = "DNS (TCP)"
    from_port   = 53
    to_port     = 53
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  ingress {
    description = "Kerberos"
    from_port   = 88
    to_port     = 88
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  ingress {
    description = "LDAP"
    from_port   = 389
    to_port     = 389
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  ingress {
    description = "LDAPS"
    from_port   = 636
    to_port     = 636
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  ingress {
    description = "SMB"
    from_port   = 445
    to_port     = 445
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  ingress {
    description = "Global Catalog / LDAPS GC"
    from_port   = 3268
    to_port     = 3269
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "core-platform-dc-sg" }
}

resource "aws_security_group" "adfs" {
  name        = "core-platform-adfs-sg"
  description = "ADFS server - HTTPS from VPC, peer, and public subnet; RDP from personal IP"
  vpc_id      = aws_vpc.core.id

  ingress {
    description = "HTTPS from VPC, peer VPC, and NLB subnet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = [var.vpc_cidr, var.peer_vpc_cidr, var.public_subnet_cidr]
  }

  ingress {
    description = "RDP from personal IP"
    from_port   = 3389
    to_port     = 3389
    protocol    = "tcp"
    cidr_blocks = [var.personal_ip_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "core-platform-adfs-sg" }
}

# ── EC2 instances ─────────────────────────────────────────────────────────────

resource "aws_instance" "dc" {
  ami                    = data.aws_ami.windows_2022.id
  instance_type          = var.dc_instance_type
  subnet_id              = aws_subnet.private.id
  private_ip             = var.dc_private_ip
  key_name               = var.key_pair_name
  vpc_security_group_ids = [aws_security_group.dc.id]
  get_password_data      = true

  root_block_device {
    volume_size           = 60
    volume_type           = "gp3"
    delete_on_termination = true
    encrypted             = true
  }

  tags = { Name = "core-platform-dc" }
}

resource "aws_instance" "adfs" {
  ami                    = data.aws_ami.windows_2022.id
  instance_type          = var.adfs_instance_type
  subnet_id              = aws_subnet.private.id
  key_name               = var.key_pair_name
  vpc_security_group_ids = [aws_security_group.adfs.id]
  get_password_data      = true

  root_block_device {
    volume_size           = 60
    volume_type           = "gp3"
    delete_on_termination = true
    encrypted             = true
  }

  tags = { Name = "core-platform-adfs" }
}

# ── Network Load Balancer (ADFS) ──────────────────────────────────────────────

resource "aws_lb" "adfs" {
  name               = "core-platform-adfs-nlb"
  load_balancer_type = "network"
  subnets            = [aws_subnet.public.id]
  internal           = false

  tags = { Name = "core-platform-adfs-nlb" }
}

resource "aws_lb_target_group" "adfs" {
  name        = "core-platform-adfs-tg"
  port        = 443
  protocol    = "TCP"
  vpc_id      = aws_vpc.core.id
  target_type = "instance"

  health_check {
    protocol            = "TCP"
    port                = "traffic-port"
    healthy_threshold   = 3
    unhealthy_threshold = 3
    interval            = 30
  }
}

resource "aws_lb_target_group_attachment" "adfs" {
  target_group_arn = aws_lb_target_group.adfs.arn
  target_id        = aws_instance.adfs.id
  port             = 443
}

resource "aws_lb_listener" "adfs_https" {
  load_balancer_arn = aws_lb.adfs.arn
  port              = 443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.adfs.arn
  }
}

# ── VPC Peering ───────────────────────────────────────────────────────────────

resource "aws_vpc_peering_connection" "dynamics_crm" {
  vpc_id      = aws_vpc.core.id
  peer_vpc_id = var.peer_vpc_id
  auto_accept = true

  tags = { Name = "core-platform-to-dynamics-crm" }
}

# ── Route 53 ──────────────────────────────────────────────────────────────────

resource "aws_route53_zone" "core" {
  name    = var.domain_name
  comment = "Private hosted zone for ${var.domain_name}"

  vpc {
    vpc_id = aws_vpc.core.id
  }
}

resource "aws_route53_record" "dc" {
  zone_id = aws_route53_zone.core.zone_id
  name    = "dc.${var.domain_name}"
  type    = "A"
  ttl     = 300
  records = [aws_instance.dc.private_ip]
}

resource "aws_route53_record" "adfs" {
  zone_id = aws_route53_zone.core.zone_id
  name    = "adfs.${var.domain_name}"
  type    = "A"
  ttl     = 300
  records = [aws_instance.adfs.private_ip]
}
