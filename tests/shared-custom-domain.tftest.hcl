# Dominio propio: por defecto el módulo crea dominio y mapeo; con create_custom_domain = false crea solo el mapeo.
mock_provider "aws" {
  alias = "project"
  mock_data "aws_region" {
    defaults = { name = "us-east-1", region = "us-east-1" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
}
variables {
  client      = "ejemplo"
  project     = "pedidos"
  environment = "dev"
  region      = "us-east-1"
}
run "domain_and_mapping_by_default" {
  command = plan
  variables {
    api_config = {
      main = {
        custom_domain_name = "api.ejemplo.com"
        certificate_arn    = "arn:aws:acm:us-east-1:123456789012:certificate/11111111-2222-3333-4444-555555555555"
        base_path          = "orders"
        routes             = { "/health" = { integration_type = "MOCK", authorization = "AWS_IAM" } }
        logs               = { enabled = false }
      }
    }
  }
  assert {
    condition     = length(aws_api_gateway_domain_name.this) == 1 && length(aws_api_gateway_base_path_mapping.this) == 1
    error_message = "Sin create_custom_domain el módulo crea el dominio y el mapeo, como antes."
  }
}
run "mapping_only_on_existing_domain" {
  command = plan
  variables {
    api_config = {
      main = {
        custom_domain_name   = "api.ejemplo.com"
        create_custom_domain = false
        base_path            = "orders"
        routes               = { "/health" = { integration_type = "MOCK", authorization = "AWS_IAM" } }
        logs                 = { enabled = false }
      }
    }
  }
  assert {
    condition     = length(aws_api_gateway_domain_name.this) == 0 && length(aws_api_gateway_base_path_mapping.this) == 1
    error_message = "Con create_custom_domain = false se crea solo el mapeo."
  }
  assert {
    condition     = aws_api_gateway_base_path_mapping.this["main"].domain_name == "api.ejemplo.com" && aws_api_gateway_base_path_mapping.this["main"].base_path == "orders"
    error_message = "El mapeo usa el dominio indicado y el base_path."
  }
}
run "no_domain_when_not_requested" {
  command = plan
  variables {
    api_config = {
      main = {
        routes = { "/health" = { integration_type = "MOCK", authorization = "AWS_IAM" } }
        logs   = { enabled = false }
      }
    }
  }
  assert {
    condition     = length(aws_api_gateway_domain_name.this) == 0 && length(aws_api_gateway_base_path_mapping.this) == 0
    error_message = "Sin custom_domain_name no se crea nada de dominio."
  }
}
