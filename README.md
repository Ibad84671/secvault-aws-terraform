# SecVault: Secure Three-Tier AWS Infrastructure with Terraform

A Terraform project that provisions a three-tier AWS environment with a focus on network isolation, IAM, encryption, audit logging, and security monitoring.

The stack includes a VPC, public and private subnets across Availability Zones, an Application Load Balancer, an EC2 Auto Scaling group, and a private RDS MySQL database. It also configures CloudTrail, GuardDuty, VPC Flow Logs, EventBridge alerts, and supporting security controls.

This is a portfolio and learning project. Review the deployment and cost notes before creating resources in an AWS account.

[![Terraform CI](https://github.com/Ibad84671/secvault-aws-terraform/actions/workflows/terraform-ci.yml/badge.svg)](https://github.com/Ibad84671/secvault-aws-terraform/actions/workflows/terraform-ci.yml)
[![Terraform](https://img.shields.io/badge/Terraform-1.11%2B-623CE4?logo=terraform)](https://www.terraform.io/)
[![AWS](https://img.shields.io/badge/AWS-Security-orange?logo=amazon-aws)](https://aws.amazon.com/security/)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

---

## Why SecVault?

SecVault is intentionally more than a collection of AWS resources. It is an auditable security engineering exercise that connects controls to threats:

- **Identity:** EC2 uses IAM roles and SSM instead of SSH keys; an optional Cognito user pool protects the dashboard at the ALB.
- **Network:** public ALB → private application tier → private RDS tier.
- **Subnet isolation:** application subnets use the NAT route; database subnets have a separate route table with no internet default route.
- **Secrets:** RDS manages the master password in Secrets Manager; the password is never committed or templated into Terraform/user data.
- **Encryption:** RDS and its managed secret use a customer-managed KMS key; audit logs use SSE-S3.
- **Audit:** multi-region CloudTrail with log-file validation and protected S3 retention.
- **Detection:** GuardDuty findings are routed through EventBridge.
- **Monitoring:** VPC Flow Logs and RDS/EC2 CloudWatch metrics provide investigation signals.
- **Alerting:** targeted IAM-change and security-finding events are delivered to an encrypted SNS topic.
- **IaC security:** Terraform validation, Checkov, and Trivy run in GitHub Actions.

## 🏗️ Architecture

```mermaid
flowchart TB
    Internet((Internet))

    subgraph AWS["AWS Account / Deployment Region"]
        subgraph VPC["SecVault VPC"]
            IGW[Internet Gateway]
            ALB[Public ALB\nHTTPS + Cognito authentication]
            NAT[NAT Gateway\n1 by default / 1 per AZ optional]

            subgraph APP["Private Application Subnets"]
                ASG[EC2 Auto Scaling Group\nAL2023 + SSM + IMDSv2]
            end

            subgraph DB["Private Database Subnets"]
                RDS[(RDS MySQL\nEncrypted + private)]
            end

            Flow[VPC Flow Logs]
        end

        CT[CloudTrail\nMulti-region + validation]
        Audit[(Private S3 Audit Bucket\nVersioned + retention)]
        GD[GuardDuty]
        SH[Security Hub\nOptional]
        EB[EventBridge]
        SNS[SNS Security Alerts]
        CW[CloudWatch Logs / Metrics]
        KMS[KMS Customer Key]
        SM[Secrets Manager\nRDS-managed secret]
        Cognito[Cognito User Pool\nHosted UI + required TOTP MFA]
    end

    Internet --> IGW --> ALB
    ALB -. unauthenticated browser redirect .-> Cognito
    Cognito -. OAuth authorization code callback .-> ALB
    ALB --> ASG
    ASG --> RDS
    ASG --> NAT --> IGW
    ASG -. SSM .-> CW
    Flow --> CW
    CT --> Audit
    CT --> EB
    GD --> EB
    SH -. optional .-> EB
    EB --> SNS
    RDS --> SM
    KMS --> RDS
    KMS --> SM
```

### Security event flow

```mermaid
sequenceDiagram
    participant AWS as AWS service
    participant CT as CloudTrail
    participant EB as EventBridge
    participant SNS as SNS
    participant Sec as Security Engineer

    AWS->>CT: Management/security event
    CT->>EB: Event available on default event bus
    EB->>SNS: Match targeted security rule
    SNS->>Sec: Email notification (when subscribed)
```

### Traffic boundaries

| Flow | Allowed path | Security boundary |
|---|---|---|
| Internet → application | ALB :80 demo or :80→443; Cognito auth on HTTPS when enabled | ALB security group |
| ALB → application | ALB SG → App SG :5000 | SG reference, no public app ingress |
| Application → database | App SG → DB SG :3306 | SG reference |
| Application → AWS/internet | Private subnet → NAT :443 | No public IP on app instances |
| Administration | SSM Session Manager | No SSH ingress |

## 🛡️ Implemented Security Controls

| Area | Control | Evidence / purpose |
|---|---|---|
| Identity | EC2 IAM role | Short-lived instance credentials instead of static keys |
| Identity | Cognito + ALB authentication (optional) | Admin-created email users, required TOTP MFA, OAuth authorization-code flow |
| Administration | SSM Managed Instance Core | Removes SSH exposure and key distribution |
| Network | Private app + DB subnets | Reduces direct attack surface |
| Network | SG chaining | ALB → app → DB trust boundaries |
| Compute | IMDSv2 required | Reduces credential theft through metadata SSRF paths |
| Data | RDS private + encrypted | Protects database at rest and from public exposure |
| Secrets | RDS-managed Secrets Manager secret | Removes plaintext DB password from code and user data |
| Keys | Customer-managed KMS key | Encryption control and rotation for RDS/secret |
| Audit | Multi-region CloudTrail | Captures management events, including global IAM activity |
| Log protection | Private versioned S3 bucket | Audit evidence retention and transport protection |
| Network telemetry | VPC Flow Logs | Investigates network behavior |
| Threat detection | GuardDuty | Detects supported AWS threat signals |
| Security posture | Security Hub (optional) | Optional CSPM/findings aggregation |
| Alerting | EventBridge + SNS | Targeted notification path for high-value events |
| IaC security | Checkov + Trivy | Detects Terraform/IaC regressions before merge |

## 🔑 IAM Philosophy

SecVault avoids application-level static AWS credentials. The EC2 role receives only:

- AWS managed SSM instance-management permissions required for Session Manager.
- `secretsmanager:GetSecretValue` on the single RDS-managed secret.
- `kms:Decrypt` on the single database KMS key, constrained through the Secrets Manager service.

The audit/flow-log service roles are similarly scoped to the exact resources they write to. Wildcards that are intrinsic to AWS service policies are kept narrow and documented rather than blindly removed.

## 🧱 Terraform Structure

```text
secvault-aws-terraform/
├── .github/workflows/terraform-ci.yml
├── app/
│   ├── app.py
│   ├── requirements.txt
│   ├── schema.sql
│   └── templates/index.html
├── docs/
│   ├── architecture.md
│   ├── security-control-matrix.md
│   └── threat-model.md
├── modules/
│   ├── alb/
│   ├── cognito/
│   ├── asg/
│   ├── observability/
│   ├── rds/
│   ├── security/
│   └── vpc/
├── main.tf
├── variables.tf
├── outputs.tf
├── terraform.tfvars.example
├── SECURITY.md
├── CONTRIBUTING.md
├── CHANGELOG.md
└── README.md
```

## 🚀 Deployment

### Prerequisites

- AWS CLI with permissions to provision the resources in this repository.
- Terraform 1.11+.
- An AWS account where GuardDuty is allowed to be enabled in the target region.
- For Cognito authentication: a DNS hostname you control and an issued ACM certificate in the same Region as the ALB.

### 1. Configure variables

```bash
cp terraform.tfvars.example terraform.tfvars
```

The database password is intentionally **not** a variable. RDS generates and manages it in Secrets Manager.

### 2. Initialize and validate

```bash
terraform init
terraform fmt -check -recursive
terraform validate
```

### 3. Review the plan

```bash
terraform plan
```

For production, use a protected remote state backend (for example, encrypted S3 with the current Terraform state-locking approach) rather than local state.

### 4. Apply

```bash
terraform apply
```

If `security_alert_email` is configured, confirm the SNS subscription email after apply.

### 5. Inspect outputs

```bash
terraform output alb_dns_name
terraform output cloudtrail_bucket_name
terraform output security_alert_topic_arn
terraform output dashboard_url
terraform output cognito_user_pool_id
```

### HTTPS and Cognito dashboard authentication

Set `alb_certificate_arn` to an issued ACM certificate in the same Region as the ALB. SecVault then creates an HTTPS listener and redirects HTTP to HTTPS.

To require sign-in, also set `enable_cognito_auth = true`, `app_domain`, and a Region-unique `cognito_domain_prefix`. The Cognito module provisions an admin-managed user pool with required TOTP MFA and an OAuth authorization-code app client. The ALB authenticates users before forwarding requests to Flask. See [Cognito Dashboard Authentication](docs/cognito-authentication.md) for DNS, ACM, user provisioning, and verification steps.

Cognito authentication is opt-in so existing demo deployments remain compatible. When it is disabled and no certificate is configured, the original HTTP demo listener remains available.

## 🧪 Validation & Security Scanning

Local checks:

```bash
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
```

Security scanners:

```bash
checkov -d . --framework terraform
trivy config .
```

GitHub Actions runs formatting, validation, Checkov, Trivy, and an optional Terraform plan when an AWS OIDC plan role is configured as the repository variable `AWS_PLAN_ROLE_ARN`.

Checkov and Trivy run in advisory mode in CI. Their findings are printed in the workflow logs and must be reviewed; scanner findings do not silently block Terraform formatting or validation.

## 🔄 Drift Detection

The weekly workflow execution provides a recurring validation point. For full remote-state drift detection, configure `AWS_PLAN_ROLE_ARN` with a read-only planning role and a protected remote state backend. A scheduled `terraform plan` can then compare declared infrastructure with the AWS account without automatically applying changes.

## 💰 Cost Awareness

SecVault is not a free infrastructure stack by definition. Typical cost drivers include:

- NAT Gateway data processing and hourly charges.
- Application Load Balancer hourly/L7 processing charges.
- RDS instance/storage/backups.
- GuardDuty and optional Security Hub usage.
- CloudTrail management/data-event logging and S3 storage.
- CloudWatch Logs and VPC Flow Logs.
- KMS requests and customer-managed key lifecycle.

The default single NAT Gateway is a deliberate development cost optimization. Set `single_nat_gateway = false` for a more resilient multi-AZ NAT design.

## 🧹 Cleanup

For a development environment:

```bash
terraform destroy
```

The audit bucket defaults to `force_destroy = false` so Terraform does not silently erase collected audit evidence. Empty the bucket deliberately or enable the module's `force_destroy_log_bucket` option only when destroying a disposable environment.

## ⚠️ Important Limitations

SecVault is **production-minded**, not a guarantee of production security.

- A single AWS account and region deployment is not an organization-wide security boundary.
- GuardDuty and Security Hub are region/account-aware; organization-level administration is outside this stack.
- The application bootstrap uses the RDS master secret to initialize the demo schema. A larger production system should use a dedicated migration identity and a separate least-privilege runtime database user.
- Cognito authentication is opt-in (`enable_cognito_auth = false` by default) for compatibility with the original demo deployment. Enable it only with a DNS hostname and an issued ACM certificate.
- When Cognito authentication is enabled, the HTTPS listener is required and HTTP redirects to HTTPS; the authenticated path is never served over plaintext HTTP.
- Terraform state can contain sensitive infrastructure metadata; protect the backend and state access accordingly.
- Security controls reduce risk; they do not make an AWS environment “fully secure” or “unhackable.”

## 📚 Security Documentation

- [Threat Model](docs/threat-model.md)
- [Security Control Matrix](docs/security-control-matrix.md)
- [Architecture Notes](docs/architecture.md)
- [Cognito Dashboard Authentication](docs/cognito-authentication.md)
- [Security Policy](SECURITY.md)
- [Contribution Guide](CONTRIBUTING.md)

## 🗺️ Roadmap

- [ ] Dedicated least-privilege application DB user and automated migrations
- [ ] Organization-level security baseline for multi-account AWS
- [ ] Optional private VPC endpoints for AWS APIs
- [ ] Centralized cross-account security log archive
- [ ] Automated policy regression tests for IAM and network boundaries
- [ ] Production remote-state bootstrap module

## License

MIT — see [LICENSE](LICENSE).
