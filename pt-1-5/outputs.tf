# =============================================================================
# Outputs de la pràctica Pt-1-5
# Retornen els identificadors i les IPs de les instàncies, i el nom del
# bucket S3 quan s'ha creat.
# =============================================================================

# ID de cada instància pública, indexat pel nom donat a la instància.
output "public_instance_ids" {
  description = "ID de cada instància EC2 pública."
  value       = { for name, instance in aws_instance.public : name => instance.id }
}

# IP pública de cada instància pública (per poder-hi accedir per SSH o HTTP).
output "public_instance_public_ips" {
  description = "IP pública de cada instància EC2 pública."
  value       = { for name, instance in aws_instance.public : name => instance.public_ip }
}

# IP privada de cada instància pública (dins de la VPC).
output "public_instance_private_ips" {
  description = "IP privada de cada instància EC2 pública."
  value       = { for name, instance in aws_instance.public : name => instance.private_ip }
}

# ID de cada instància privada.
output "private_instance_ids" {
  description = "ID de cada instància EC2 privada."
  value       = { for name, instance in aws_instance.private : name => instance.id }
}

# IP pública de cada instància privada. Normalment serà una cadena buida,
# perquè les instàncies privades no tenen IP pública assignada.
output "private_instance_public_ips" {
  description = "IP pública de cada instància EC2 privada (buida si no en té)."
  value       = { for name, instance in aws_instance.private : name => instance.public_ip }
}

# IP privada de cada instància privada, que és com s'hi accedeix des de dins la VPC.
output "private_instance_private_ips" {
  description = "IP privada de cada instància EC2 privada."
  value       = { for name, instance in aws_instance.private : name => instance.private_ip }
}

# Nom del bucket S3. Si create_s3_bucket és false, el bucket no existeix i
# l'output val null.
output "s3_bucket_name" {
  description = "Nom del bucket S3 creat, o null si create_s3_bucket és false."
  value       = var.create_s3_bucket ? aws_s3_bucket.this[0].bucket : null
}
