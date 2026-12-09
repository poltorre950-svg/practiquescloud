# Pràctica Pt-1-5 — VPC, EC2 i S3 amb Terraform

Infraestructura a AWS desplegada amb Terraform: una VPC amb subxarxes públiques i privades, Internet Gateway, taules de rutes, un Security Group, instàncies EC2 i un bucket S3 opcional.

## Estructura

```
practiquescloud/
└── pt-1-5/
    ├── assets/       # Imatges opcionals (diagrama, captures de pantalla)
    ├── main.tf       # Recursos: VPC, subxarxes, IGW, rutes, SG, EC2 i S3
    ├── variables.tf  # Variables de configuració
    ├── outputs.tf    # IDs, IPs i nom del bucket
    ├── provider.tf   # Proveïdor AWS i tags comuns
    └── README.md     # Aquest document
```

## Arquitectura

```
                         Internet
                            │
                    ┌───────┴────────┐
                    │ Internet GW    │
                    └───────┬────────┘
                            │
        ┌───────────────────┴───────────────────┐
        │                 VPC                   │
        │              10.0.0.0/16              │
        │                                       │
        │  Públiques            Privades        │
        │  10.0.0.0/24          10.0.100.0/24   │
        │  10.0.1.0/24          10.0.101.0/24   │
        │      │                     │          │
        │  EC2 + IP pública      EC2 sense IP   │
        │  (HTTP/SSH)            pública        │
        └───────────────────────────────────────┘
```

- Les subxarxes públiques tenen ruta `0.0.0.0/0` cap a l'Internet Gateway.
- Les subxarxes privades només tenen la ruta local de la VPC: no tenen sortida directa a Internet.
- Les instàncies públiques reben IP pública; les privades només tenen IP privada.

## Variables (`variables.tf`)

| Variable | Tipus | Per defecte | Descripció |
|---|---|---|---|
| `region` | string | `us-east-1` | Regió d'AWS. |
| `project_name` | string | `pt-1-5` | Nom del projecte; s'aplica com a tag a tots els recursos. |
| `instance_count` | number | `1` | Nombre d'instàncies per cada subxarxa. |
| `subnet_count` | number | `2` | Nombre de subxarxes públiques i, per separat, privades. |
| `instance_type` | string | `t3.micro` | Tipus d'instància EC2. |
| `instance_ami` | string | `ami-04b938437b69a2c9c` | AMI d'Amazon Linux 2023 a `us-east-1`. |
| `create_s3_bucket` | bool | `true` | Crea el bucket S3 només si és `true`. |
| `vpc_cidr` | string | `10.0.0.0/16` | Rang CIDR de la VPC. |
| `my_ip` | string | `0.0.0.0/0` | Rang CIDR permès per SSH. |

> `my_ip` per defecte permet SSH des de qualsevol IP per facilitar les proves. Per a un entorn real s'ha de restringir a la IP de casa o de l'institut, per exemple `203.0.113.4/32`.

Es pot sobreescriure qualsevol valor amb un fitxer `terraform.tfvars` (no versionat) o amb `-var`:

```hcl
# terraform.tfvars
my_ip            = "203.0.113.4/32"
create_s3_bucket = false
subnet_count     = 2
instance_count   = 1
```

## Recursos (`main.tf`)

| Recurs | Descripció |
|---|---|
| `aws_vpc.main` | VPC amb el CIDR de `vpc_cidr`. |
| `aws_subnet.public` | `subnet_count` subxarxes públiques creades amb `for_each` i `cidrsubnet`. |
| `aws_subnet.private` | `subnet_count` subxarxes privades creades amb `for_each` i `cidrsubnet`. |
| `aws_internet_gateway.main` | Internet Gateway associat a la VPC. |
| `aws_route_table.public` | Ruta `0.0.0.0/0` cap a l'IGW. |
| `aws_route_table_association.public` | Associació de l'IGW (via taula de rutes) amb cada subxarxa pública. |
| `aws_route_table.private` | Taula de rutes de les subxarxes privades, sense accés a Internet. |
| `aws_route_table_association.private` | Associació de la taula privada amb cada subxarxa privada. |
| `aws_security_group.main` | HTTP obert, SSH restringit, ICMP només intern i egress total. |
| `aws_instance.public` | `subnet_count × instance_count` instàncies públiques amb IP pública. |
| `aws_instance.private` | `subnet_count × instance_count` instàncies privades sense IP pública. |
| `aws_s3_bucket.this` | Bucket S3 creat només si `create_s3_bucket = true`. |

### Security Group

| Direcció | Protocol | Port | Origen/destí |
|---|---|---|---|
| Ingress | TCP | 80 | `0.0.0.0/0` (qualsevol IP) |
| Ingress | TCP | 22 | `var.my_ip` |
| Ingress | ICMP | — | `var.vpc_cidr` (només xarxa interna) |
| Egress | Tots | Tots | `0.0.0.0/0` |

No hi ha cap regla d'entrada ICMP per a xarxes externes, per tant l'ICMP des de fora de la VPC queda denegat.

### Tags

El proveïdor AWS defineix `default_tags` amb `Project = var.project_name` i `ManagedBy = Terraform`, de manera que tots els recursos que admeten tags els incorporen automàticament. A més, cada recurs té un tag `Name` descriptiu.

### Condicional S3

```hcl
resource "aws_s3_bucket" "this" {
  count = var.create_s3_bucket ? 1 : 0

  bucket_prefix = "${lower(replace(var.project_name, "_", "-"))}-"
  force_destroy = true

  tags = {
    Name = "${var.project_name}-bucket"
  }
}
```

Amb `create_s3_bucket = false`, `count` val `0` i el bucket no es crea. L'output `s3_bucket_name` retorna `null`.

## Outputs (`outputs.tf`)

| Output | Contingut |
|---|---|
| `public_instance_ids` | ID de cada instància pública. |
| `public_instance_public_ips` | IP pública de cada instància pública. |
| `public_instance_private_ips` | IP privada de cada instància pública. |
| `private_instance_ids` | ID de cada instància privada. |
| `private_instance_public_ips` | IP pública de cada instància privada (buida). |
| `private_instance_private_ips` | IP privada de cada instància privada. |
| `s3_bucket_name` | Nom del bucket S3, o `null` si no s'ha creat. |

## Desplegament

Requisits previs:

- Terraform >= 1.5 instal·lat.
- Credencials d'AWS configurades (`aws configure` o variables d'entorn).
- Par de claus `vockey` existent a la regió (és el que fan servir les pràctiques del laboratori).

```bash
cd practiquescloud/pt-1-5

terraform init      # Descarrega el proveïdor AWS
terraform fmt       # Formata els fitxers
terraform validate  # Valida la sintaxi i la configuració
terraform plan      # Mostra els recursos que es crearan
terraform apply     # Crea la infraestructura (cal confirmar amb "yes")
```

Per veure els resultats:

```bash
terraform output
terraform output public_instance_public_ips
```

Prova del condicional S3:

```bash
# Sense bucket: no s'ha de crear cap recurs aws_s3_bucket
terraform apply -var="create_s3_bucket=false"
```

## Neteja

```bash
terraform destroy
```

`force_destroy = true` permet eliminar el bucket encara que contingui objectes. Cal confirmar la destrucció amb `yes`.

## Captures de pantalla (opcional)

Es poden afegir a `assets/`:

1. `terraform-init.png`
2. `terraform-plan.png`
3. `terraform-apply.png`
4. `vpc.png`
5. `subnets.png`
6. `routes.png`
7. `security-group.png`
8. `ec2-instances.png`
9. `s3-bucket.png`
