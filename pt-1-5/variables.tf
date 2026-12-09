variable "region" {
  type    = string
  default = "us-east-1"
}

variable "project_name" {
  type    = string
  default = "pt-1-5"
}

variable "instance_count" {
  type    = number
  default = 1
}

variable "subnet_count" {
  type    = number
  default = 2
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "instance_ami" {
  type    = string
  default = "ami-04b938437b69a2c9c"
}

variable "create_s3_bucket" {
  type    = bool
  default = true
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "my_ip" {
  type    = string
  default = "0.0.0.0/0"
}
