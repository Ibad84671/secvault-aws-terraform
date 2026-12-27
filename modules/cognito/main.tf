data "aws_region" "current" {}

resource "aws_cognito_user_pool" "dashboard" {
  name                     = "${var.project_name}-dashboard-users"
  username_attributes      = ["email"]
  auto_verified_attributes = ["email"]

  mfa_configuration = "ON"

  software_token_mfa_configuration {
    enabled = true
  }

  password_policy {
    minimum_length                   = 12
    require_lowercase                = true
    require_numbers                  = true
    require_symbols                  = true
    require_uppercase                = true
    temporary_password_validity_days = 7
  }

  admin_create_user_config {
    allow_admin_create_user_only = true
  }

  account_recovery_setting {
    recovery_mechanism {
      name     = "verified_email"
      priority = 1
    }
  }

  deletion_protection = "INACTIVE"

  tags = var.tags
}

resource "aws_cognito_user_pool_domain" "dashboard" {
  domain       = var.cognito_domain_prefix
  user_pool_id = aws_cognito_user_pool.dashboard.id
}

resource "aws_cognito_user_pool_client" "alb" {
  name         = "${var.project_name}-alb-auth"
  user_pool_id = aws_cognito_user_pool.dashboard.id

  generate_secret = true

  allowed_oauth_flows_user_pool_client = true
  allowed_oauth_flows                  = ["code"]
  allowed_oauth_scopes                 = ["openid", "email", "profile"]
  supported_identity_providers         = ["COGNITO"]

  callback_urls = [
    "https://${var.app_domain}/oauth2/idpresponse"
  ]

  logout_urls = [
    "https://${var.app_domain}/"
  ]

  prevent_user_existence_errors = "ENABLED"
  enable_token_revocation       = true

  access_token_validity  = 60
  id_token_validity      = 60
  refresh_token_validity = 1

  token_validity_units {
    access_token  = "minutes"
    id_token      = "minutes"
    refresh_token = "days"
  }
}
