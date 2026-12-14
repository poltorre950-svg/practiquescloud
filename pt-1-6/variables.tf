variable "aws_region" {
  description = "Región de AWS donde se desplegará la infraestructura"
  type        = string
  default     = "us-east-1"
}

variable "private_instance_count" {
  description = "Número de instancias privadas a crear"
  type        = number
  default     = 2
}

variable "allowed_ip" {
  description = "IP permitida para conectarse por SSH al bastión (formato CIDR, ej. 1.2.3.4/32)"
  type        = string
  default     = "0.0.0.0/0"
}

variable "instance_type" {
  description = "Tipo de instancia EC2"
  type        = string
  default     = "t2.micro"
}
