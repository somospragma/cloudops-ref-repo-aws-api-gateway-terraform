# Lo que el módulo garantiza, sin credenciales: solo plan, con el provider simulado.
mock_provider "aws" {
  alias = "project"

  mock_data "aws_region" {
    defaults = { name = "us-east-1", region = "us-east-1" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "123456789012" }
  }
  mock_resource "aws_apigatewayv2_vpc_link" {
    defaults = { id = "vl0001", arn = "arn:aws:apigateway:us-east-1::/vpclinks/vl0001" }
  }
}

variables {
  client      = "ejemplo"
  project     = "pedidos"
  environment = "dev"
  region      = "us-east-1"

  api_config = {
    main = {
      vpc_link_v2 = {
        create             = true
        subnet_ids         = ["subnet-0000000000000000a", "subnet-0000000000000000b"]
        vpc_id             = "vpc-0000000000000000a"
        egress_cidr_blocks = ["10.30.0.0/22"]
        egress_ports       = [80]
      }
      routes = {
        "/health" = {
          integration_type = "MOCK"
          authorization    = "AWS_IAM"
        }
        "/api/{proxy+}" = {
          methods            = ["ANY"]
          integration_type   = "VPC_LINK"
          integration_target = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/ejemplo-alb/0123456789abcdef"
          backend_url        = "http://api.interno.ejemplo.com/api"
          http_method        = "ANY"
          authorization      = "AWS_IAM"
        }
      }
      logs = { enabled = false }
    }
  }
}

# apply con el provider simulado: no toca AWS, pero resuelve los IDs (el del VPC link).
run "vpc_link_v2_integration" {
  command = apply

  assert {
    condition     = aws_apigatewayv2_vpc_link.this["main"].name == "ejemplo-pedidos-dev-vpclink-main"
    error_message = "El módulo crea el VPC link V2 de la API con la nomenclatura estándar."
  }
  assert {
    condition     = length(aws_security_group.vpc_link_v2) == 1 && length(aws_vpc_security_group_egress_rule.vpc_link_v2) == 1
    error_message = "Sin security_group_ids, el módulo crea un security group con una regla de salida por puerto y CIDR."
  }
  assert {
    condition     = aws_api_gateway_integration.this["main:-api-proxy+:ANY"].type == "HTTP_PROXY" && aws_api_gateway_integration.this["main:-api-proxy+:ANY"].connection_type == "VPC_LINK"
    error_message = "La ruta VPC_LINK es HTTP_PROXY con connection_type VPC_LINK."
  }
  assert {
    condition     = aws_api_gateway_integration.this["main:-api-proxy+:ANY"].connection_id == "vl0001"
    error_message = "La integración usa el VPC link V2 que crea la API."
  }
  assert {
    condition     = aws_api_gateway_integration.this["main:-api-proxy+:ANY"].integration_target == "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/ejemplo-alb/0123456789abcdef"
    error_message = "integration_target lleva el ARN del ALB."
  }
  assert {
    condition     = aws_api_gateway_integration.this["main:-api-proxy+:ANY"].uri == "http://api.interno.ejemplo.com/api/{proxy}"
    error_message = "Con {proxy+}, el uri reenvía el sub-path al backend (proxy passthrough)."
  }
  assert {
    condition     = aws_api_gateway_integration.this["main:-api-proxy+:ANY"].request_parameters["integration.request.path.proxy"] == "method.request.path.proxy"
    error_message = "Con {proxy+}, el path capturado se mapea a la integración."
  }
}

# Un VPC link V2 existente, sin crear uno nuevo.
run "existing_vpc_link_v2" {
  command = plan

  variables {
    api_config = {
      main = {
        routes = {
          "/api/{proxy+}" = {
            methods            = ["GET"]
            integration_type   = "VPC_LINK"
            integration_target = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/ejemplo-alb/0123456789abcdef"
            backend_url        = "http://api.interno.ejemplo.com/api"
            http_method        = "GET"
            vpc_link_id        = "vlexistente"
            authorization      = "AWS_IAM"
          }
        }
        logs = { enabled = false }
      }
    }
  }

  assert {
    condition     = length(aws_apigatewayv2_vpc_link.this) == 0 && aws_api_gateway_integration.this["main:-api-proxy+:GET"].connection_id == "vlexistente"
    error_message = "Con vpc_link_id en la ruta, el módulo no crea VPC link y usa el existente."
  }
}

run "rejects_vpc_link_route_without_target" {
  command = plan
  variables {
    api_config = { main = {
      vpc_link_v2 = { create = true, subnet_ids = ["subnet-0000000000000000a"], vpc_id = "vpc-0000000000000000a", egress_cidr_blocks = ["10.30.0.0/22"] }
      routes      = { "/api" = { integration_type = "VPC_LINK", backend_url = "http://api.interno.ejemplo.com" } }
    } }
  }
  expect_failures = [var.api_config]
}

run "rejects_vpc_link_route_without_vpc_link" {
  command = plan
  variables {
    api_config = { main = {
      routes = { "/api" = {
        integration_type   = "VPC_LINK"
        integration_target = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/ejemplo-alb/0123456789abcdef"
        backend_url        = "http://api.interno.ejemplo.com"
      } }
    } }
  }
  expect_failures = [var.api_config]
}

run "rejects_created_vpc_link_without_subnets" {
  command = plan
  variables {
    api_config = { main = {
      vpc_link_v2 = { create = true, vpc_id = "vpc-0000000000000000a", egress_cidr_blocks = ["10.30.0.0/22"] }
      routes      = { "/health" = { integration_type = "MOCK" } }
    } }
  }
  expect_failures = [var.api_config]
}

run "rejects_created_security_group_without_cidr" {
  command = plan
  variables {
    api_config = { main = {
      vpc_link_v2 = { create = true, subnet_ids = ["subnet-0000000000000000a"], vpc_id = "vpc-0000000000000000a" }
      routes      = { "/health" = { integration_type = "MOCK" } }
    } }
  }
  expect_failures = [var.api_config]
}
