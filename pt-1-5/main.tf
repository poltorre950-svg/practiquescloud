# VPC principal del proyecto, con el rango CIDR definido en var.vpc_cidr.
resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-vpc"
  }
}

# Subredes públicas: una por cada valor de var.subnet_count, con salida a Internet.
resource "aws_subnet" "public" {
  count      = var.subnet_count
  vpc_id     = aws_vpc.main.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index)

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-public-${count.index + 1}"
  }
}

# Subredes privadas: una por cada valor de var.subnet_count, sin IP pública.
resource "aws_subnet" "private" {
  count      = var.subnet_count
  vpc_id     = aws_vpc.main.id
  cidr_block = cidrsubnet(var.vpc_cidr, 8, count.index + 100)

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-private-${count.index + 1}"
  }
}

# Internet Gateway que da acceso a Internet a la VPC.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-igw"
  }
}

# Tabla de rutas pública: envía el tráfico 0.0.0.0/0 al Internet Gateway.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-public-rt"
  }
}

# Asocia cada subred pública con la tabla de rutas pública.
resource "aws_route_table_association" "public" {
  count          = var.subnet_count
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id

  depends_on = [aws_internet_gateway.main]
}

# Security Group común: HTTP abierto, SSH restringido, ICMP interno y egress total.
resource "aws_security_group" "main" {
  name_prefix = "${var.project_name}-"
  vpc_id      = aws_vpc.main.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  ingress {
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.vpc_cidr]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-sg"
  }
}

# Instancias EC2 públicas con IP pública, repartidas entre las subredes públicas.
resource "aws_instance" "public" {
  count                       = var.subnet_count * var.instance_count
  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public[count.index % var.subnet_count].id
  key_name                    = "vockey"
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = true

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-public-${count.index + 1}"
  }

  depends_on = [aws_internet_gateway.main, aws_route_table_association.public]
}

# Instancias EC2 privadas sin IP pública, repartidas entre las subredes privadas.
resource "aws_instance" "private" {
  count                  = var.subnet_count * var.instance_count
  ami                    = var.instance_ami
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.private[count.index % var.subnet_count].id
  key_name               = "vockey"
  vpc_security_group_ids = [aws_security_group.main.id]

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-private-${count.index + 1}"
  }

  depends_on = [aws_subnet.private, aws_security_group.main]
}

# Bucket S3 opcional, creado solo si var.create_s3_bucket es true.
resource "aws_s3_bucket" "this" {
  count         = var.create_s3_bucket ? 1 : 0
  bucket_prefix = "${lower(replace(var.project_name, "_", "-"))}-"

  tags = {
    Project = var.project_name
    Name    = "${var.project_name}-bucket"
  }
}
