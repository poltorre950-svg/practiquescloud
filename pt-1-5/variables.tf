# =============================================================================
# Variables de la pràctica Pt-1-5
# Totes les variables tenen un valor per defecte per poder executar la
# pràctica sense crear cap fitxer terraform.tfvars addicional.
# =============================================================================

# Regió d'AWS on es desplegarà tota la infraestructura.
variable "region" {
  description = "Regió d'AWS on es despleguen els recursos."
  type        = string
  default     = "us-east-1"
}

# Nom del projecte: s'utilitza per etiquetar tots els recursos i per als noms.
variable "project_name" {
  description = "Nom del projecte que s'afegeix com a tag a tots els recursos."
  type        = string
  default     = "pt-1-5"

  validation {
    condition     = length(trimspace(var.project_name)) > 0
    error_message = "El nom del projecte no pot estar buit."
  }
}

# Nombre d'instàncies EC2 que es crearan dins de cada subxarxa.
variable "instance_count" {
  description = "Nombre d'instàncies EC2 per cada subxarxa (pública i privada)."
  type        = number
  default     = 1

  validation {
    condition     = var.instance_count >= 1 && floor(var.instance_count) == var.instance_count
    error_message = "instance_count ha de ser un nombre enter més gran o igual que 1."
  }
}

# Nombre de subxarxes de cada tipus. Amb el valor 2 es creen 2 públiques i 2 privades.
variable "subnet_count" {
  description = "Nombre de subxarxes públiques i, per separat, de subxarxes privades."
  type        = number
  default     = 2

  validation {
    condition     = var.subnet_count >= 1 && var.subnet_count <= 100 && floor(var.subnet_count) == var.subnet_count
    error_message = "subnet_count ha de ser un nombre enter entre 1 i 100."
  }
}

# Tipus d'instància EC2 (t3.micro és elegible per a la capa gratuïta en molts comptes).
variable "instance_type" {
  description = "Tipus d'instància EC2."
  type        = string
  default     = "t3.micro"
}

# AMI d'AWS que s'utilitzarà per crear les instàncies.
# Per defecte: Amazon Linux 2023 a us-east-1. Si es canvia de regió cal canviar l'AMI.
variable "instance_ami" {
  description = "ID de la imatge (AMI) d'AWS per a les instàncies EC2."
  type        = string
  default     = "ami-04b938437b69a2c9c" # Amazon Linux 2023 (us-east-1)
}

# Interruptor per crear o no el bucket S3. El bucket només existeix si és true.
variable "create_s3_bucket" {
  description = "Si és true, es crea un bucket S3; si és false, no se'n crea cap."
  type        = bool
  default     = true
}

# Xarxa de la VPC en notació CIDR: 10.0.0.0 amb màscara 255.255.0.0 = /16.
variable "vpc_cidr" {
  description = "Rang CIDR de la VPC."
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr ha de ser un rang CIDR vàlid, per exemple 10.0.0.0/16."
  }
}

# Xarxa des de la qual es permet la connexió SSH al port 22.
# Per defecte s'obre a qualsevol xarxa (0.0.0.0/0). En producció s'ha de
# restringir, per exemple, a la IP pública de casa o de l'institut: "203.0.113.4/32".
variable "my_ip" {
  description = "Rang CIDR autoritzat a connectar-se per SSH (port 22)."
  type        = string
  default     = "0.0.0.0/0"

  validation {
    condition     = can(cidrhost(var.my_ip, 0))
    error_message = "my_ip ha de ser un rang CIDR vàlid, per exemple 0.0.0.0/0 o 203.0.113.4/32."
  }
}
