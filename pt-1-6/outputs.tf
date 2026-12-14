output "bastion_public_ip" {
  description = "IP pública elástica del bastion"
  value       = aws_eip.bastion.public_ip
}

output "private_ips" {
  description = "IPs privadas de las instancias privadas"
  value       = aws_instance.private[*].private_ip
}
