# Funcionalidad nueva: method_settings por API.
# Sin credenciales ni acceso a AWS: terraform init -backend=false && terraform test

mock_provider "aws" {
  alias = "project"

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

run "a_sin_method_settings_no_crea_recursos" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        routes     = { "/health" = { integration_type = "MOCK" } }
      }
    }
  }

  assert {
    condition     = length(aws_api_gateway_method_settings.this) == 0
    error_message = "Sin method_settings no debe crearse ningun aws_api_gateway_method_settings"
  }
}

run "b_ajustes_global_y_por_metodo_en_dos_apis" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        routes     = { "/health" = { integration_type = "MOCK" } }
        method_settings = {
          all = {
            metrics_enabled        = true
            logging_level          = "ERROR"
            data_trace_enabled     = false
            throttling_rate_limit  = 100
            throttling_burst_limit = 50
          }
          write = {
            method_path            = "orders/POST"
            metrics_enabled        = true
            logging_level          = "ERROR"
            throttling_rate_limit  = 5
            throttling_burst_limit = 10
            data_trace_enabled     = true
          }
        }
      }
      other = {
        stage_name = "v2"
        routes     = { "/health" = { integration_type = "MOCK" } }
        method_settings = {
          all = {
            metrics_enabled = false
          }
        }
      }
    }
  }

  assert {
    condition     = toset(keys(aws_api_gateway_method_settings.this)) == toset(["hub:all", "hub:write", "other:all"])
    error_message = "Las claves de for_each deben ser {api}:{ajuste}"
  }
  assert {
    condition     = aws_api_gateway_method_settings.this["hub:all"].method_path == "*/*" && aws_api_gateway_method_settings.this["other:all"].method_path == "*/*"
    error_message = "method_path por defecto debe ser */*"
  }
  assert {
    condition     = aws_api_gateway_method_settings.this["hub:write"].method_path == "orders/POST"
    error_message = "method_path explicito no respetado"
  }
  assert {
    condition     = aws_api_gateway_method_settings.this["hub:all"].stage_name == "v1" && aws_api_gateway_method_settings.this["other:all"].stage_name == "v2"
    error_message = "Cada ajuste debe aplicarse al stage de su propia API"
  }
  assert {
    condition = (
      aws_api_gateway_method_settings.this["hub:all"].rest_api_id == aws_api_gateway_rest_api.this["hub"].id
      && aws_api_gateway_method_settings.this["other:all"].rest_api_id == aws_api_gateway_rest_api.this["other"].id
      && aws_api_gateway_rest_api.this["hub"].id != aws_api_gateway_rest_api.this["other"].id
    )
    error_message = "Cada ajuste debe aplicarse al REST API de su propia API"
  }
  assert {
    condition = (
      aws_api_gateway_method_settings.this["hub:all"].settings[0].metrics_enabled == true
      && aws_api_gateway_method_settings.this["hub:all"].settings[0].logging_level == "ERROR"
      && aws_api_gateway_method_settings.this["hub:all"].settings[0].data_trace_enabled == false
      && aws_api_gateway_method_settings.this["hub:all"].settings[0].throttling_rate_limit == 100
      && aws_api_gateway_method_settings.this["hub:all"].settings[0].throttling_burst_limit == 50
    )
    error_message = "Atributos del ajuste global no propagados"
  }
  assert {
    condition = (
      aws_api_gateway_method_settings.this["hub:write"].settings[0].throttling_rate_limit == 5
      && aws_api_gateway_method_settings.this["hub:write"].settings[0].throttling_burst_limit == 10
      && aws_api_gateway_method_settings.this["hub:write"].settings[0].data_trace_enabled == true
      && aws_api_gateway_method_settings.this["hub:write"].settings[0].logging_level == "ERROR"
      && aws_api_gateway_method_settings.this["other:all"].settings[0].metrics_enabled == false
    )
    error_message = "Atributos de los demas ajustes no propagados"
  }
}

run "c_method_path_duplicado_en_una_api_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        routes     = { "/health" = { integration_type = "MOCK" } }
        method_settings = {
          a = { method_path = "orders/GET", metrics_enabled = true }
          b = { method_path = "orders/GET", metrics_enabled = false }
        }
      }
    }
  }

  expect_failures = [var.api_config]
}

run "d_method_path_por_defecto_duplicado_se_rechaza" {
  providers = { aws.project = aws.project }
  command   = plan

  variables {
    api_config = {
      hub = {
        stage_name = "v1"
        routes     = { "/health" = { integration_type = "MOCK" } }
        method_settings = {
          a = { metrics_enabled = true }
          b = { method_path = "*/*", metrics_enabled = false }
        }
      }
    }
  }

  expect_failures = [var.api_config]
}

run "e_mismo_method_path_en_apis_distintas_es_valido" {
  providers = { aws.project = aws.project }

  variables {
    api_config = {
      hub = {
        stage_name      = "v1"
        routes          = { "/health" = { integration_type = "MOCK" } }
        method_settings = { all = { metrics_enabled = true } }
      }
      other = {
        stage_name      = "v2"
        routes          = { "/health" = { integration_type = "MOCK" } }
        method_settings = { all = { metrics_enabled = true } }
      }
    }
  }

  assert {
    condition     = length(aws_api_gateway_method_settings.this) == 2
    error_message = "El mismo method_path en APIs distintas no es un conflicto"
  }
}
