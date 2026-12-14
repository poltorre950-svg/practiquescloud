# Datos de las zonas de disponibilidad
data "aws_availability_zones" "available" {
  state = "available"
}

# AMI de Amazon Linux 2023
data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

# VPC
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "pt1-6-vpc"
  }
}

# Internet Gateway
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "pt1-6-igw"
  }
}

# Subred pública
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "pt1-6-public-subnet"
  }
}

# Tabla de rutas pública
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name = "pt1-6-public-rt"
  }
}

# Asociación de la tabla de rutas pública
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# EIP para el NAT Gateway
resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "pt1-6-nat-eip"
  }
}

# NAT Gateway
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public.id

  tags = {
    Name = "pt1-6-nat-gw"
  }

  depends_on = [aws_internet_gateway.igw]
}

# Subredes privadas
resource "aws_subnet" "private" {
  count             = var.private_instance_count
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet("10.0.0.0/16", 8, count.index + 2)
  availability_zone = data.aws_availability_zones.available.names[count.index % length(data.aws_availability_zones.available.names)]

  tags = {
    Name = "pt1-6-private-subnet-${count.index + 1}"
  }
}

# Tabla de rutas privada
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name = "pt1-6-private-rt"
  }
}

# Asociación de las tablas de rutas privadas
resource "aws_route_table_association" "private" {
  count          = var.private_instance_count
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

# Security Group del bastion
resource "aws_security_group" "bastion" {
  name        = "bastion-sg"
  description = "SG para el bastion host"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH desde IP permitida"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ip]
  }

  tags = {
    Name = "bastion-sg"
  }
}

# Regla de salida del bastion hacia las instancias privadas
resource "aws_security_group_rule" "bastion_egress_ssh_private" {
  type                     = "egress"
  description              = "SSH hacia subredes privadas"
  from_port                = 22
  to_port                  = 22
  protocol                 = "tcp"
  security_group_id        = aws_security_group.bastion.id
  source_security_group_id = aws_security_group.private.id
}

# Security Group de las instancias privadas
resource "aws_security_group" "private" {
  name        = "private-sg"
  description = "SG para las instancias privadas"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "SSH desde el bastion"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion.id]
  }

  ingress {
    description = "SSH entre instancias privadas"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    self        = true
  }

  egress {
    description = "Salida a internet por NAT"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "private-sg"
  }
}

# Clave SSH para el bastion
resource "tls_private_key" "bastion" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "bastion" {
  key_name   = "bastion-key"
  public_key = tls_private_key.bastion.public_key_openssh
}

resource "local_file" "bastion_pem" {
  content         = tls_private_key.bastion.private_key_pem
  filename        = "${path.module}/bastion.pem"
  file_permission = "0400"
}

# Claves SSH para las instancias privadas
resource "tls_private_key" "private" {
  count     = var.private_instance_count
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "private" {
  count      = var.private_instance_count
  key_name   = "private-key-${count.index + 1}"
  public_key = tls_private_key.private[count.index].public_key_openssh
}

resource "local_file" "private_pem" {
  count           = var.private_instance_count
  content         = tls_private_key.private[count.index].private_key_pem
  filename        = "${path.module}/private-${count.index + 1}.pem"
  file_permission = "0400"
}

# Bucket S3 para almacenar las claves publicas
resource "aws_s3_bucket" "keys" {
  bucket_prefix = "pt1-6-ssh-keys-"

  tags = {
    Name = "pt1-6-ssh-keys"
  }
}

resource "aws_s3_bucket_public_access_block" "keys" {
  bucket = aws_s3_bucket.keys.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "keys" {
  bucket = aws_s3_bucket.keys.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_object" "bastion_pub" {
  bucket  = aws_s3_bucket.keys.id
  key     = "bastion.pub"
  content = tls_private_key.bastion.public_key_openssh
}

resource "aws_s3_object" "private_pub" {
  count   = var.private_instance_count
  bucket  = aws_s3_bucket.keys.id
  key     = "private-${count.index + 1}.pub"
  content = tls_private_key.private[count.index].public_key_openssh
}

# Instancia bastion
resource "aws_instance" "bastion" {
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.bastion.id]
  key_name               = aws_key_pair.bastion.key_name

  tags = {
    Name = "bastion"
  }
}

# IP elastica para el bastion
resource "aws_eip" "bastion" {
  domain = "vpc"

  tags = {
    Name = "bastion-eip"
  }
}

resource "aws_eip_association" "bastion" {
  instance_id   = aws_instance.bastion.id
  allocation_id = aws_eip.bastion.id
}

# Instancias privadas
resource "aws_instance" "private" {
  count                  = var.private_instance_count
  ami                    = data.aws_ami.amazon_linux.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private[count.index].id
  vpc_security_group_ids = [aws_security_group.private.id]
  key_name               = aws_key_pair.private[count.index].key_name

  tags = {
    Name = "private-${count.index + 1}"
  }
}

# Generacion del fichero de configuracion SSH
resource "local_file" "ssh_config" {
  content = templatefile("${path.module}/ssh_config.tpl", {
    bastion_ip  = aws_eip.bastion.public_ip
    private_ips = aws_instance.private[*].private_ip
  })
  filename = "${path.module}/ssh_config_per_connectar.txt"
}
