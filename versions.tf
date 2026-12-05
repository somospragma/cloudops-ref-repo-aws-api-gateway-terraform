############################################################################
# Requisitos de Versión de Terraform y Providers (PC-IAC-006)
############################################################################

terraform {
  required_version = ">= 1.5.0" # optional() con default y startswith()

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # >= 6.53.0: requerido por security_policy / endpoint_access_mode en aws_api_gateway_rest_api.
      version               = ">= 6.53.0"
      configuration_aliases = [aws.project] # Alias Consumidor Obligatorio (PC-IAC-005)
    }
  }
}
