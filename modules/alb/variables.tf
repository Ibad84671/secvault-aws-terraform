variable "project_name" {
  description = "Project identifier."
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the target group."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs for the internet-facing ALB."
  type        = list(string)
}

variable "alb_sg_id" {
  description = "ALB security group ID."
  type        = string
}

variable "access_log_bucket" {
  description = "S3 bucket receiving ALB access logs."
  type        = string
}

variable "certificate_arn" {
  description = "ACM certificate ARN used to enable HTTPS and redirect HTTP to HTTPS."
  type        = string
  default     = null
}

variable "enable_deletion_protection" {
  description = "Protect the ALB from accidental deletion."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
}

variable "enable_cognito_auth" {
  description = "Require Cognito authentication before forwarding HTTPS requests."
  type        = bool
  default     = false

  validation {
    condition     = !var.enable_cognito_auth || (
      var.cognito_user_pool_arn != null &&
      var.cognito_user_pool_client_id != null &&
      var.cognito_user_pool_domain != null &&
      var.certificate_arn != null
    )
    error_message = "Cognito authentication requires a certificate, user pool ARN, app client ID, and user pool domain."
  }
}

variable "cognito_user_pool_arn" {
  description = "Cognito user pool ARN used by the ALB authentication action."
  type        = string
  default     = null
}

variable "cognito_user_pool_client_id" {
  description = "Cognito app client ID used by the ALB authentication action."
  type        = string
  default     = null
}

variable "cognito_user_pool_domain" {
  description = "Cognito hosted UI domain prefix used by the ALB authentication action."
  type        = string
  default     = null
}
