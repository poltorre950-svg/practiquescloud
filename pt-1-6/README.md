# Pt 1.6 - Infraestructura AWS con Terraform

## Descripción

Este proyecto despliega una arquitectura de red segura en AWS usando Terraform. La infraestructura incluye una VPC con subredes públicas y privadas, un bastion host para acceso seguro y N instancias privadas escalables.

## Arquitectura

- **VPC**: `10.0.0.0/16` con DNS habilitado.
- **Subred pública**: `10.0.1.0/24` con Internet Gateway para el bastion.
- **Subredes privadas**: N subredes (según `private_instance_count`) con CIDR calculado automáticamente con `cidrsubnet` (`10.0.2.0/24`, `10.0.3.0/24`, ...), distribuidas en distintas zonas de disponibilidad.
- **NAT Gateway**: permite la salida a Internet de las instancias privadas.
- **Bastion Host**: instancia EC2 en la subred pública con IP elástica.
- **Instancias privadas**: N instancias EC2, una por subred privada, sin IP pública.
- **Security Groups**:
  - Bastion: permite SSH (22) solo desde `allowed_ip` y salida SSH (22) hacia las instancias privadas.
  - Privadas: permiten SSH (22) solo desde el SG del bastion y desde sí mismas.
- **Claves SSH**: se generan 1 + N pares de claves con Terraform; las claves privadas se descargan en local y las públicas se suben a un bucket S3 privado.
- **Acceso**: conexión mediante `ProxyJump` desde la máquina local, sin almacenar las claves privadas de los servidores en el bastion.

```mermaid
flowchart TB
    User[Usuario local]

    subgraph AWS[VPC 10.0.0.0/16]
        IGW[Internet Gateway]
        NAT[NAT Gateway]

        subgraph Public[Subred pública 10.0.1.0/24]
            Bastion[Bastion Host + EIP]
        end

        subgraph Private[Subredes privadas]
            P1[private-1]
            P2[private-2]
            PN[private-N]
        end
    end

    S3[(S3 privado\nclaves públicas .pub)]

    User -->|SSH bastion.pem| Bastion
    User -->|SSH ProxyJump private-N.pem| P1
    User -->|SSH ProxyJump private-N.pem| P2
    User -->|SSH ProxyJump private-N.pem| PN
    Bastion -->|SSH 22| P1
    Bastion -->|SSH 22| P2
    Bastion -->|SSH 22| PN
    Public --> IGW
    Private --> NAT --> IGW
    AWS -. backup .pub .-> S3
```

## Estructura del proyecto

```text
pt-1-6/
├── assets/
├── README.md
├── main.tf
├── variables.tf
├── outputs.tf
├── provider.tf
├── ssh_config.tpl
└── setup_ssh.sh
```

## Requisitos

- Terraform instalado.
- AWS CLI configurado con credenciales válidas.
- Una IP pública propia para la variable `allowed_ip`.

## Despliegue

1. Inicializar Terraform:

```bash
terraform init
```

2. Revisar y aplicar la infraestructura:

```bash
terraform apply
```

Por defecto se crean 2 instancias privadas (`private_instance_count = 2`). Para cambiar el número de instancias privadas:

```bash
terraform apply -var="private_instance_count=3"
```

También se puede indicar la IP permitida para SSH al bastion:

```bash
terraform apply -var="allowed_ip=1.2.3.4/32" -var="private_instance_count=3"
```

## Configuración SSH local

Después del `terraform apply`, se generan en el directorio del proyecto:

- `bastion.pem`
- `private-1.pem`, `private-2.pem`, ... `private-N.pem`
- `ssh_config_per_connectar.txt`

Ejecutar el script para configurar el acceso SSH local:

```bash
chmod +x setup_ssh.sh
./setup_ssh.sh
```

El script:

- Mueve todas las claves `.pem` a `~/.ssh/`.
- Aplica permisos `400` a las claves.
- Añade la configuración de `ssh_config_per_connectar.txt` a `~/.ssh/config` sin duplicarla si ya existe.

## Conexión

Una vez ejecutado el script:

```bash
# Conectar al bastion
ssh bastion

# Conectar a la instancia privada 1
ssh private-1

# Conectar a la instancia privada 2
ssh private-2

# Conectar a la instancia privada N
ssh private-N
```

## Verificación

Comprobaciones recomendadas tras el despliegue:

- `terraform output` muestra la IP elástica del bastion y las IPs privadas.
- `ssh bastion` conecta correctamente desde la IP permitida.
- `ssh private-1` conecta a la instancia privada a través de `ProxyJump`.
- Las instancias privadas no tienen IP pública.
- Las claves públicas `.pub` están almacenadas en el bucket S3.

## Limpieza

Para destruir toda la infraestructura (usar las mismas variables que en el apply):

```bash
terraform destroy -var="private_instance_count=3"
```
