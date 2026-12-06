# Cognito Dashboard Authentication

SecVault can protect its dashboard at the Application Load Balancer (ALB) using an Amazon Cognito user pool. Authentication happens before requests are forwarded to the private Flask application.

## Request flow

1. A user opens `https://<app_domain>`.
2. The ALB HTTPS listener checks its Cognito authentication action.
3. Unauthenticated users are redirected to the Cognito managed login page.
4. Cognito authenticates the user and requires TOTP-based MFA.
5. Cognito returns the OAuth authorization response to the ALB callback at `/oauth2/idpresponse`.
6. The ALB validates the response and forwards the request to the private application target group.

The application instances remain in private subnets. The target group's `/health` check continues to reach the targets directly and does not require an interactive user login.

## Security settings

- **No public self-registration:** users are created by an administrator in the Cognito user pool.
- **Email usernames:** the user's email address is the sign-in identifier.
- **MFA required:** the user pool requires software-token (TOTP) MFA.
- **Strong temporary credentials:** the pool enforces a 12-character minimum password with upper/lowercase letters, numbers, and symbols.
- **OAuth authorization code flow:** the ALB uses a Cognito app client with a generated client secret.
- **HTTPS only for authenticated access:** the HTTP listener redirects to HTTPS.
- **ALB-enforced authentication:** unauthenticated requests are not forwarded to Flask.

## Prerequisites

Before enabling the feature, prepare:

1. A DNS hostname you control, such as `dashboard.example.com`.
2. An ACM certificate in the **same AWS Region as the ALB**, with that hostname covered by the certificate and status `ISSUED`.
3. A DNS record for the hostname that will point to the ALB after deployment.
4. A Cognito hosted-domain prefix that is available in the selected AWS Region.

The Cognito hosted UI uses the AWS-provided `<prefix>.auth.<region>.amazoncognito.com` domain. The dashboard itself uses your own DNS hostname and ACM certificate.

## Terraform configuration

Set these values in the uncommitted `terraform.tfvars` file:

```hcl
enable_cognito_auth  = true
app_domain           = "dashboard.example.com"
cognito_domain_prefix = "secvault-your-unique-prefix"
alb_certificate_arn  = "arn:aws:acm:us-east-1:123456789012:certificate/replace-me"
```

The ACM certificate ARN must belong to the same Region selected by `aws_region`. The certificate must cover `app_domain`. Do not commit real account IDs or environment-specific values to the example file.

Then run:

```bash
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
```

After the ALB is created, create an A/ALIAS record (or the appropriate DNS record at your DNS provider) that maps `app_domain` to the ALB DNS name. Complete ACM DNS validation before applying the HTTPS listener.

## Create dashboard users

Because self-registration is disabled, an administrator must create users in **Amazon Cognito → User pools → SecVault dashboard user pool → Users**. Send the invitation to the user's email address. On first sign-in, the user completes the temporary-password flow and enrolls a TOTP authenticator.

The user pool ID is available with:

```bash
terraform output -raw cognito_user_pool_id
```

Do not share or publish the Cognito app client's secret. Terraform creates it for the ALB integration; the application does not need it.

## Verification checklist

- Opening the dashboard over HTTP redirects to HTTPS.
- Opening the dashboard without an authenticated session redirects to Cognito managed login.
- An unprovisioned user cannot sign in.
- A provisioned user must complete TOTP MFA.
- After successful authentication, the ALB forwards requests to the dashboard.
- The private EC2 instances are not directly reachable from the public internet.
- The ALB target group reports healthy targets using `/health`.

## Operational notes

- The Cognito domain prefix must be unique in the selected Region.
- If the ACM certificate expires or is removed, the HTTPS listener cannot serve the dashboard.
- Cognito user-pool usage may incur charges depending on the selected feature tier and monthly active users.
- The feature is opt-in to preserve the existing HTTP demo configuration. Do not expose a real dashboard publicly with authentication disabled.
