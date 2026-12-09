# =============================================================================
# Configuració del proveïdor AWS
# =============================================================================

terraform {
  # Versió mínima de Terraform necessària per interpretar aquesta configuració.
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Proveïdor AWS. La regió es defineix amb la variable region per no haver-la
# d'escriure a cada recurs.
provider "aws" {
  region = var.region

  # Tags comuns aplicats automàticament a tots els recursos que ho permeten.
  # Així queda garantit que tots porten el nom del projecte.
  default_tags {
    tags = {
      Project   = var.project_name
      ManagedBy = "Terraform"
    }
  }
}
