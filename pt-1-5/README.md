# Práctica Pt-1-5 — VPC, EC2 y S3 con Terraform

Infraestructura básica en AWS: VPC, subredes públicas y privadas, Internet Gateway, Security Group, instancias EC2 y bucket S3 opcional.

## Estructura

```
pt-1-5/
├── main.tf
├── variables.tf
├── outputs.tf
├── provider.tf
└── README.md
```

## Recursos

Cada bloque de `main.tf` incluye un comentario explicando qué crea y su propósito.

- `aws_vpc.main`: VPC con `10.0.0.0/16`.
- `aws_subnet.public`: 2 subredes públicas (`10.0.0.0/24`, `10.0.1.0/24`).
- `aws_subnet.private`: 2 subredes privadas (`10.0.100.0/24`, `10.0.101.0/24`).
- `aws_internet_gateway.main`: Internet Gateway de la VPC.
- `aws_route_table.public`: ruta `0.0.0.0/0` hacia la IGW, asociada a las subredes públicas.
- `aws_security_group.main`: HTTP abierto, SSH restringido a `my_ip`, ICMP solo desde la VPC y egress total.
- `aws_instance.public`: instancias públicas con IP pública.
- `aws_instance.private`: instancias privadas sin IP pública.
- `aws_s3_bucket.this`: bucket creado solo si `create_s3_bucket = true`.

### Etiquetas

`provider.tf` aplica `Project = var.project_name` a todos los recursos mediante `default_tags`. Además, cada recurso que admite etiquetas declara un bloque `tags` explícito con `Project = var.project_name` y un `Name` descriptivo (por ejemplo, `<project_name>-vpc` o `<project_name>-public-1`).

### Dependencias

- `aws_route_table_association.public` depende de `aws_internet_gateway.main`.
- `aws_instance.public` depende de `aws_internet_gateway.main` y de `aws_route_table_association.public`.
- `aws_instance.private` depende de `aws_subnet.private` y de `aws_security_group.main`.

### Security Group

| Dirección | Protocolo | Puerto | Origen |
|---|---|---|---|
| Ingress | TCP | 80 | `0.0.0.0/0` |
| Ingress | TCP | 22 | `var.my_ip` |
| Ingress | ICMP | — | `var.vpc_cidr` |
| Egress | Todos | Todos | `0.0.0.0/0` |

## Variables

| Variable | Por defecto |
|---|---|
| `region` | `us-east-1` |
| `project_name` | `pt-1-5` |
| `instance_count` | `1` |
| `subnet_count` | `2` |
| `instance_type` | `t3.micro` |
| `instance_ami` | `ami-04b938437b69a2c9c` |
| `create_s3_bucket` | `true` |
| `vpc_cidr` | `10.0.0.0/16` |
| `my_ip` | `0.0.0.0/0` |

`my_ip` se puede restringir a una IP concreta, por ejemplo `203.0.113.4/32`.

## Outputs

- `public_instances`: lista con `id`, `public_ip` y `private_ip` de cada instancia pública.
- `private_instances`: lista con `id`, `public_ip` y `private_ip` de cada instancia privada.
- `s3_bucket_name`: nombre del bucket, o `null` si no se ha creado.

## Despliegue

```bash
cd practiquescloud/pt-1-5
terraform init
terraform plan
terraform apply
```

Prueba sin bucket:

```bash
terraform apply -var="create_s3_bucket=false"
```

## Limpieza

```bash
terraform destroy
```
