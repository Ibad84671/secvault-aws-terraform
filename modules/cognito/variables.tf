variable "project_name" {
  description = "Project identifier used for Cognito resource names."
  type        = string
}

variable "app_domain" {
  description = "HTTPS application domain used by the ALB OAuth callback."
  type        = string
}

variable "cognito_domain_prefix" {
  description = "Region-unique Cognito hosted UI domain prefix."
  type        = string
}

variable "tags" {
  description = "Common resource tags."
  type        = map(string)
}
