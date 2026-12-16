# Mapeo de headers en la integración y gateway responses, sin credenciales (provider simulado).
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
        create                = true
        subnet_ids            = ["subnet-0000000000000000a", "subnet-0000000000000000b"]
        security_group_ids    = ["sg-0000000000000000a"]
        create_security_group = false
      }
      routes = {
        "/api/{proxy+}" = {
          methods            = ["ANY"]
          integration_type   = "VPC_LINK"
          integration_target = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/ejemplo-alb/0123456789abcdef"
          backend_url        = "http://alb.interno.ejemplo.com:8081/api"
          http_method        = "ANY"
          authorization      = "AWS_IAM"
          integration_request_parameters = {
            "integration.request.header.X-User-Id" = "context.authorizer.userId"
          }
        }
        "/health" = {
          integration_type = "MOCK"
          authorization    = "AWS_IAM"
        }
      }
      gateway_responses = {
        UNAUTHORIZED = {
          status_code        = "401"
          response_templates = { "application/problem+json" = "{\"type\":\"GW-401-UNAUTHORIZED\"}" }
        }
      }
      logs = { enabled = false }
    }
  }
}
run "headers_y_gateway_responses" {
  command = apply
  assert {
    condition = aws_api_gateway_integration.this["main:-api-proxy+:ANY"].request_parameters["integration.request.header.X-User-Id"] == "context.authorizer.userId" && aws_api_gateway_integration.this["main:-api-proxy+:ANY"].request_parameters["integration.request.path.proxy"] == "method.request.path.proxy"
    error_message = "La integración combina el mapeo de {proxy+} con los headers definidos."
  }
  assert {
    condition     = length(aws_api_gateway_gateway_response.this) == 1 && aws_api_gateway_gateway_response.this["main:UNAUTHORIZED"].status_code == "401"
    error_message = "Se crea la gateway response UNAUTHORIZED con status 401."
  }
}
run "clave_de_header_invalida" {
  command = plan
  variables {
    api_config = {
      main = {
        routes = {
          "/x" = {
            integration_type               = "MOCK"
            integration_request_parameters = { "header.X" = "context.authorizer.userId" }
          }
        }
        logs = { enabled = false }
      }
    }
  }
  expect_failures = [var.api_config]
}
