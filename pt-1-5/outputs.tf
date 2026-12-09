output "public_instances" {
  value = [for i in aws_instance.public : {
    id         = i.id
    public_ip  = i.public_ip
    private_ip = i.private_ip
  }]
}

output "private_instances" {
  value = [for i in aws_instance.private : {
    id         = i.id
    public_ip  = i.public_ip
    private_ip = i.private_ip
  }]
}

output "s3_bucket_name" {
  value = var.create_s3_bucket ? aws_s3_bucket.this[0].bucket : null
}
