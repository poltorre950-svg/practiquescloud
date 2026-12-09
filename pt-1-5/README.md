# Pràctica Pt-1-5 — VPC, EC2 i S3 amb Terraform

Infraestructura bàsica a AWS: VPC, subxarxes públiques i privades, Internet Gateway, Security Group, instàncies EC2 i bucket S3 opcional.

## Estructura

```
pt-1-5/
├── assets/
├── main.tf
├── variables.tf
├── outputs.tf
├── provider.tf
└── README.md
```

## Recursos

- `aws_vpc.main`: VPC amb `10.0.0.0/16`.
- `aws_subnet.public`: 2 subxarxes públiques (`10.0.0.0/24`, `10.0.1.0/24`).
- `aws_subnet.private`: 2 subxarxes privades (`10.0.100.0/24`, `10.0.101.0/24`).
- `aws_internet_gateway.main`: Internet Gateway de la VPC.
- `aws_route_table.public`: ruta `0.0.0.0/0` cap a l'IGW, associada a les subxarxes públiques.
- `aws_security_group.main`: HTTP obert, SSH restringit a `my_ip`, ICMP només des de la VPC i egress total.
- `aws_instance.public`: instàncies públiques amb IP pública.
- `aws_instance.private`: instàncies privades sense IP pública.
- `aws_s3_bucket.this`: bucket creat només si `create_s3_bucket = true`.

El nombre del projecte s'aplica a tots els recursos amb `default_tags`.

### Security Group

| Direcció | Protocol | Port | Origen |
|---|---|---|---|
| Ingress | TCP | 80 | `0.0.0.0/0` |
| Ingress | TCP | 22 | `var.my_ip` |
| Ingress | ICMP | — | `var.vpc_cidr` |
| Egress | Tots | Tots | `0.0.0.0/0` |

## Variables

| Variable | Per defecte |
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

`my_ip` es pot restringir a una IP concreta, per exemple `203.0.113.4/32`.

## Outputs

- `public_instances`: llista amb `id`, `public_ip` i `private_ip` de cada instància pública.
- `private_instances`: llista amb `id`, `public_ip` i `private_ip` de cada instància privada.
- `s3_bucket_name`: nom del bucket, o `null` si no s'ha creat.

## Desplegament

```bash
cd practiquescloud/pt-1-5
terraform init
terraform plan
terraform apply
```

Prova sense bucket:

```bash
terraform apply -var="create_s3_bucket=false"
```

## Neteja

```bash
terraform destroy
```
