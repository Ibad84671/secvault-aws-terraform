output "user_pool_arn" {
  description = "ARN of the dashboard Cognito user pool."
  value       = aws_cognito_user_pool.dashboard.arn
}

output "user_pool_id" {
  description = "ID of the dashboard Cognito user pool."
  value       = aws_cognito_user_pool.dashboard.id
}

output "user_pool_client_id" {
  description = "OAuth app client ID used by the ALB."
  value       = aws_cognito_user_pool_client.alb.id
}

output "user_pool_domain" {
  description = "Cognito hosted UI domain prefix used by the ALB."
  value       = aws_cognito_user_pool_domain.dashboard.domain
}

output "hosted_ui_url" {
  description = "Cognito hosted UI base URL."
  value       = "https://${aws_cognito_user_pool_domain.dashboard.domain}.auth.${data.aws_region.current.name}.amazoncognito.com"
}
