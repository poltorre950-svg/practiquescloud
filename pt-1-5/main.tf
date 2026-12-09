# =============================================================================
# Pràctica Pt-1-5: VPC, subxarxes, instàncies EC2 i bucket S3 amb Terraform
#
# Arquitectura:
#   - 1 VPC (10.0.0.0/16)
#   - subnet_count subxarxes públiques + subnet_count subxarxes privades
#   - 1 Internet Gateway i taules de rutes
#   - 1 Security Group (HTTP obert, SSH restringit, ICMP només intern)
#   - instance_count instàncies públiques i instance_count privades per subxarxa
#   - 1 bucket S3 opcional segons create_s3_bucket
# =============================================================================

# --- Zoness de disponibilitat -------------------------------------------------
# Consulta les zones de disponibilitat actives a la regió configurada per
# repartir-hi les subxarxes i no dependre de noms fixos com us-east-1a.
data "aws_availability_zones" "available" {
  state = "available"
}

# --- Valors calculats ---------------------------------------------------------
locals {
  # Subxarxes públiques: se'n creen tantes com indiqui subnet_count.
  # cidrsubnet(vpc_cidr, 8, n) divideix el /16 en blocs /24:
  #   10.0.0.0/24, 10.0.1.0/24, 10.0.2.0/24...
  public_subnets = {
    for i in range(var.subnet_count) : format("public-%d", i + 1) => {
      cidr_block        = cidrsubnet(var.vpc_cidr, 8, i)
      availability_zone = element(data.aws_availability_zones.available.names, i)
    }
  }

  # Subxarxes privades: se'n creen subnet_count i es comencen a numerar a la
  # posició 100 perquè no se solapin amb les públiques:
  #   10.0.100.0/24, 10.0.101.0/24, 10.0.102.0/24...
  private_subnets = {
    for i in range(var.subnet_count) : format("private-%d", i + 1) => {
      cidr_block        = cidrsubnet(var.vpc_cidr, 8, i + 100)
      availability_zone = element(data.aws_availability_zones.available.names, i)
    }
  }

  # Producte cartesià subxarxa x instància per a les instàncies públiques.
  # Cada instància rep una clau estable, per exemple "public-1-vm-1".
  public_instances = merge([
    for subnet_name, subnet in aws_subnet.public : {
      for i in range(var.instance_count) :
      "${subnet_name}-vm-${i + 1}" => {
        subnet_id   = subnet.id
        subnet_name = subnet_name
      }
    }
  ]...)

  # El mateix producte cartesià per a les instàncies privades:
  # "private-1-vm-1", "private-1-vm-2", etc.
  private_instances = merge([
    for subnet_name, subnet in aws_subnet.private : {
      for i in range(var.instance_count) :
      "${subnet_name}-vm-${i + 1}" => {
        subnet_id   = subnet.id
        subnet_name = subnet_name
      }
    }
  ]...)
}

# --- Xarxa principal ----------------------------------------------------------
# VPC amb el rang CIDR indicat a vpc_cidr (per defecte 10.0.0.0/16).
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

# --- Subxarxes públiques ------------------------------------------------------
# Subxarxes on s'assigna IP pública automàticament a les instàncies.
resource "aws_subnet" "public" {
  for_each = local.public_subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.project_name}-${each.key}"
    Type = "public"
  }
}

# --- Subxarxes privades -------------------------------------------------------
# Subxarxes sense IP pública automàtica; no tenen ruta directa a Internet.
resource "aws_subnet" "private" {
  for_each = local.private_subnets

  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value.cidr_block
  availability_zone       = each.value.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-${each.key}"
    Type = "private"
  }
}

# --- Internet Gateway ---------------------------------------------------------
# Porta d'enllaç entre la VPC i Internet. És el que permet que les subxarxes
# públiques tinguin sortida i que les instàncies públiques siguin accessibles.
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

# --- Taula de rutes pública ---------------------------------------------------
# Ruta per defecte (0.0.0.0/0) cap a l'Internet Gateway. S'associa a totes les
# subxarxes públiques.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

# Associació de la taula de rutes pública amb cada subxarxa pública.
# Sense aquesta associació l'IGW no s'utilitza i les instàncies no tindrien Internet.
resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# --- Taula de rutes privada ---------------------------------------------------
# Taula pròpia per a les subxarxes privades. No té ruta cap a Internet: només
# conserva la ruta local de la VPC, de manera que les instàncies privades
# queden aïllades d'Internet.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${var.project_name}-private-rt"
  }
}

# Associació de la taula de rutes privada amb cada subxarxa privada.
resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# --- Security Group -----------------------------------------------------------
# Regles d'entrada:
#   - HTTP (80/tcp) des de qualsevol IP.
#   - SSH (22/tcp) només des del rang my_ip (per defecte 0.0.0.0/0).
#   - ICMP només des del rang intern de la VPC; qualsevol ICMP extern es denega
#     perquè no hi ha cap altra regla d'entrada per a ICMP.
# Regla de sortida:
#   - Tot el tràfic cap a qualsevol IP.
resource "aws_security_group" "main" {
  name_prefix = "${var.project_name}-"
  description = "HTTP obert, SSH restringit a my_ip, ICMP nomes intern i egress total"
  vpc_id      = aws_vpc.main.id

  # HTTP des de qualsevol lloc (per poder servir una pàgina web).
  ingress {
    description = "HTTP des de qualsevol IP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # SSH només des de la xarxa indicada a my_ip.
  ingress {
    description = "SSH nomes des de my_ip"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  # ICMP (ping) només des de dins de la VPC. No s'obre a Internet.
  ingress {
    description = "ICMP nomes des de la xarxa interna de la VPC"
    from_port   = -1
    to_port     = -1
    protocol    = "icmp"
    cidr_blocks = [var.vpc_cidr]
  }

  # Tot el tràfic de sortida permès.
  egress {
    description = "Tot el trafic de sortida permes"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.project_name}-sg"
  }
}

# --- Instàncies EC2 públiques -------------------------------------------------
# Es crea una instància per cada combinació de subxarxa pública i número
# d'instància (subnet_count x instance_count). S'assigna IP pública i s'espera
# que l'IGW i les rutes estiguin llestos abans de llançar-les.
resource "aws_instance" "public" {
  for_each = local.public_instances

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = each.value.subnet_id
  key_name                    = "vockey" # Par de claus existent al compte AWS
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = true

  tags = {
    Name   = "${var.project_name}-${each.key}"
    Type   = "public"
    Subnet = each.value.subnet_name
  }

  # Les instàncies públiques necessiten l'IGW i les rutes associades per tenir
  # connectivitat; amb depends_on ens assegurem que es creen abans.
  depends_on = [
    aws_internet_gateway.main,
    aws_route_table_association.public,
    aws_security_group.main,
  ]
}

# --- Instàncies EC2 privades --------------------------------------------------
# Es crea una instància per cada combinació de subxarxa privada i número
# d'instància. No tenen IP pública ni ruta directa a Internet.
resource "aws_instance" "private" {
  for_each = local.private_instances

  ami                         = var.instance_ami
  instance_type               = var.instance_type
  subnet_id                   = each.value.subnet_id
  key_name                    = "vockey" # Par de claus existent al compte AWS
  vpc_security_group_ids      = [aws_security_group.main.id]
  associate_public_ip_address = false

  tags = {
    Name   = "${var.project_name}-${each.key}"
    Type   = "private"
    Subnet = each.value.subnet_name
  }

  # Les instàncies privades depenen de les associacions de rutes privades per
  # garantir que la xarxa està completament configurada.
  depends_on = [
    aws_route_table_association.private,
    aws_security_group.main,
  ]
}

# --- Bucket S3 condicional ----------------------------------------------------
# El bucket només es crea si create_s3_bucket és true. Amb count = 0 el recurs
# no existeix i no es genera cap cost ni cap recurs a AWS.
# bucket_prefix garanteix un nom únic afegint-hi un sufix generat per AWS.
resource "aws_s3_bucket" "this" {
  count = var.create_s3_bucket ? 1 : 0

  bucket_prefix = "${lower(replace(var.project_name, "_", "-"))}-"
  force_destroy = true # Permet esborrar el bucket amb contingut en fer destroy

  tags = {
    Name = "${var.project_name}-bucket"
  }
}
