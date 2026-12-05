# Retrocompatibilidad: configuracion que NO usa los campos nuevos.
# Las aserciones solo usan valores que ya produce la v1.0.0 (claves de for_each, nombres
# fisicos y atributos), por lo que este archivo pasa igual contra upstream/main.
# Sin credenciales ni acceso a AWS: terraform init -backend=false && terraform test

mock_provider "aws" {
  alias = "project"

  # El mock genera strings aleatorios; el provider valida que estos atributos sean ARN
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::123456789012:role/mock-role"
    }
  }

  mock_resource "aws_cloudwatch_log_group" {
    defaults = {
      arn = "arn:aws:logs:us-east-1:123456789012:log-group:mock-log-group"
    }
  }
}

variables {
  client      = "acme"
  project     = "demo"
  environment = "dev"
  region      = "us-east-1"
}

run "a_con_logs_crea_rol_politica_y_ajuste_de_cuenta" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        routes = {
          "/health" = { integration_type = "MOCK" }
        }
      }
    }
  }

  assert {
    condition     = length(aws_iam_role.api_gateway_cloudwatch) == 1 && length(aws_iam_role_policy.api_gateway_cloudwatch) == 1 && length(aws_api_gateway_account.this) == 1
    error_message = "Con logs habilitados (por defecto) deben existir el rol, su politica y el ajuste de cuenta"
  }
  assert {
    condition     = aws_iam_role.api_gateway_cloudwatch[0].name == "acme-demo-dev-role-apigateway-cloudwatch-hub"
    error_message = "Nombre fisico del rol distinto al de v1.0.0"
  }
  assert {
    condition     = aws_iam_role_policy.api_gateway_cloudwatch[0].name == "acme-demo-dev-policy-apigateway-cloudwatch-hub"
    error_message = "Nombre fisico de la politica distinto al de v1.0.0"
  }
  assert {
    condition     = aws_api_gateway_account.this[0].cloudwatch_role_arn == aws_iam_role.api_gateway_cloudwatch[0].arn
    error_message = "El ajuste de cuenta debe usar el rol creado por el modulo"
  }
  assert {
    condition     = aws_api_gateway_rest_api.this["hub"].name == "acme-demo-dev-api-hub" && aws_api_gateway_stage.this["hub"].stage_name == "v1"
    error_message = "Nombres del API y del stage distintos a los de v1.0.0"
  }
}

run "b_sin_logs_no_crea_rol_ni_ajuste_de_cuenta" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        logs       = { enabled = false }
        routes = {
          "/health" = { integration_type = "MOCK" }
        }
      }
    }
  }

  assert {
    condition     = length(aws_iam_role.api_gateway_cloudwatch) == 0 && length(aws_iam_role_policy.api_gateway_cloudwatch) == 0 && length(aws_api_gateway_account.this) == 0
    error_message = "Sin logs habilitados no debe crearse rol, politica ni ajuste de cuenta"
  }
}

run "c_nombre_del_rol_usa_la_primera_api_con_logs" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      alpha = {
        stage_name = "v1"
        logs       = { enabled = false }
        routes     = { "/health" = { integration_type = "MOCK" } }
      }
      beta = {
        stage_name = "v1"
        routes     = { "/health" = { integration_type = "MOCK" } }
      }
    }
  }

  assert {
    condition     = aws_iam_role.api_gateway_cloudwatch[0].name == "acme-demo-dev-role-apigateway-cloudwatch-beta"
    error_message = "El rol debe nombrarse con la primera API que tiene logs habilitados"
  }
}
