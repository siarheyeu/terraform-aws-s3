# Terraform AWS S3 — Learning Project

[![Terraform CI/CD](https://github.com/siarheyeu/terraform-aws-s3-learning/actions/workflows/terraform.yml/badge.svg)](https://github.com/siarheyeu/terraform-aws-s3-learning/actions/workflows/terraform.yml)

A hands-on, production-flavoured Terraform project that provisions an **Amazon S3 bucket**
through a reusable module, using **remote state**, **GitHub Actions CI/CD**, and
**OIDC authentication** (no long-lived AWS keys).

---

## Table of Contents

- [What's inside](#whats-inside)
- [Architecture](#architecture)
- [Repository layout](#repository-layout)
- [Prerequisites](#prerequisites)
- [Quick start](#quick-start)
- [CI/CD pipeline](#cicd-pipeline)
- [What you will learn](#what-you-will-learn)

---

## What's inside

| Component | Purpose |
|---|---|
| `modules/s3-bucket` | Reusable module: versioning, AES256 encryption, public access block |
| `environments/dev` | Root module that consumes `modules/s3-bucket` |
| `backend/bootstrap` | One-time creation of the S3 state bucket + DynamoDB lock table |
| `.github/workflows/terraform.yml` | `plan` on PR, `apply` on `main` via OIDC |
| `backend.tf` | S3 remote backend configuration |

---

## Architecture

### High-level flow

```mermaid
flowchart LR
    Dev["👨‍💻 Developer"] -->|git push / PR| GH["GitHub Repo"]
    GH -->|OIDC token| AWS["AWS IAM Role"]
    GH -->|GitHub Actions| TF["Terraform Runner"]
    AWS -->|sts:AssumeRoleWithWebIdentity| TF
    TF -->|terraform apply| S3B["S3 Bucket (managed resource)"]
    TF -->|terraform init| STATE["S3 State Bucket"]
    TF -->|state locking| DDB["DynamoDB Lock Table"]
    TF -->|state read/write| STATE

    style Dev fill:#e8f4fd,stroke:#0366d6
    style GH fill:#f6f8fa,stroke:#24292e
    style AWS fill:#fff4e6,stroke:#ff9900
    style TF fill:#f3e8ff,stroke:#8957e5
    style S3B fill:#e6ffed,stroke:#2ea44f
    style STATE fill:#e6ffed,stroke:#2ea44f
    style DDB fill:#e6ffed,stroke:#2ea44f
```

<details>
<summary>ASCII fallback (for viewers without Mermaid support)</summary>

```text
  Developer ──push/PR──►  GitHub Repo
                              │
                              ▼
                       GitHub Actions ──OIDC──►  AWS IAM Role
                              │                      │
                              │  AssumeRole          │
                              ▼                      ▼
                        Terraform Runner ◄──────────┘
                              │
              ┌───────────────┼───────────────────┐
              ▼               ▼                   ▼
        S3 State Bucket   DynamoDB Lock     S3 Bucket
        (remote state)       Table         (managed)
```

</details>

### Terraform dependency graph

```mermaid
flowchart TD
    subgraph bootstrap["backend/bootstrap (run once)"]
        B1["aws_s3_bucket.state"]
        B2["aws_s3_bucket_versioning.state"]
        B3["aws_s3_bucket_server_side_encryption_configuration.state"]
        B4["aws_s3_bucket_public_access_block.state"]
        B5["aws_dynamodb_table.locks"]

        B1 --> B2
        B1 --> B3
        B1 --> B4
    end

    subgraph env["environments/dev"]
        M1["module.s3_bucket"]

        subgraph mod["modules/s3-bucket"]
            M2["aws_s3_bucket.this"]
            M3["aws_s3_bucket_versioning.this"]
            M4["aws_s3_bucket_server_side_encryption_configuration.this"]
            M5["aws_s3_bucket_public_access_block.this"]

            M2 --> M3
            M2 --> M4
            M2 --> M5
        end
    end

    bootstrap -.->|"stores state"| env
```

### Request lifecycle

```mermaid
sequenceDiagram
    autonumber
    actor Dev as Developer
    participant GH as GitHub
    participant GA as GitHub Actions
    participant IAM as AWS IAM (OIDC)
    participant TF as Terraform
    participant S3S as S3 State Bucket
    participant DDB as DynamoDB Lock
    participant S3 as Target S3 Bucket

    Dev->>GH: Push commit / open PR
    GH->>GA: Trigger workflow
    GA->>GH: Request OIDC token
    GH-->>GA: JWT token
    GA->>IAM: AssumeRoleWithWebIdentity
    IAM-->>GA: Temporary credentials

    GA->>TF: terraform init
    TF->>S3S: Fetch state
    TF->>DDB: Acquire lock
    TF->>S3: Read current resources
    TF-->>GA: Plan output
    GA->>TF: terraform apply (main only)
    TF->>S3: Create/update bucket
    TF->>S3S: Write new state
    TF->>DDB: Release lock
```

---

## Repository layout

```text
terraform-aws-s3-learning/
├── .github/
│   └── workflows/
│       └── terraform.yml
├── backend/
│   └── bootstrap/          # One-time setup: state bucket + lock table
│       ├── main.tf
│       └── outputs.tf
├── environments/
│   └── dev/
│       ├── backend.tf
│       ├── main.tf
│       ├── variables.tf
│       ├── outputs.tf
│       └── terraform.tfvars.example
├── modules/
│   └── s3-bucket/
│       ├── main.tf
│       ├── variables.tf
│       └── outputs.tf
├── .gitignore
└── README.md
```

---

## Prerequisites

- Terraform >= 1.5.0
- AWS CLI configured with credentials (for local runs only)
- An AWS account with permissions to create S3, DynamoDB, and IAM resources
- GitHub repository with **OIDC provider** configured in IAM (for CI/CD)

---

## Quick start

### 1. Bootstrap the remote backend (once)

```bash
cd backend/bootstrap
terraform init
terraform apply
```

Note the outputs — you'll need them in the next step:

```text
state_bucket_name   = "terraform-state-ab12cd34"
dynamodb_table_name = "terraform-state-locks"
```

### 2. Configure the dev environment

```bash
cd ../../environments/dev
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars — set a globally unique bucket_name

terraform init \
  -backend-config="bucket=terraform-state-ab12cd34" \
  -backend-config="key=dev/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=terraform-state-locks" \
  -backend-config="encrypt=true"

terraform plan
terraform apply
```

### 3. Configure GitHub Actions

Add the following secrets in **Settings → Secrets and variables → Actions**:

| Secret | Description |
|---|---|
| `AWS_ROLE_ARN` | ARN of the IAM role trusted by GitHub OIDC |
| `TF_STATE_BUCKET` | Name of the state bucket from step 1 |
| `TF_LOCK_TABLE` | Name of the DynamoDB lock table from step 1 |

The IAM role trust policy must restrict the `sub` claim to your repository:

```json
{
  "Version": "2012-10-17",
  "Statement": [{
    "Effect": "Allow",
    "Principal": { "Federated": "arn:aws:iam::ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com" },
    "Action": "sts:AssumeRoleWithWebIdentity",
    "Condition": {
      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" },
      "StringLike":   { "token.actions.githubusercontent.com:sub": "repo:YOUR_USERNAME/terraform-aws-s3-learning:*" }
    }
  }]
}
```

### 4. Push to `main`

The workflow runs `plan` on pull requests and `apply` on pushes to `main`.

---

## CI/CD pipeline

```mermaid
flowchart LR
    A["PR opened / updated"] --> B["terraform init"]
    B --> C["terraform validate"]
    C --> D["terraform plan"]
    D --> E{"Branch = main?"}
    E -->|No| F["✅ Plan posted to PR"]
    E -->|Yes| G["terraform apply"]
    G --> H["✅ Resources updated"]

    style A fill:#f6f8fa,stroke:#24292e
    style F fill:#e6ffed,stroke:#2ea44f
    style H fill:#e6ffed,stroke:#2ea44f
    style G fill:#fff4e6,stroke:#ff9900
```

---

## What you will learn

| Practice | Where it appears |
|---|---|
| **Modularity** | `modules/s3-bucket` with a clean variables/outputs interface |
| **Remote state** | S3 + DynamoDB, isolated in `backend/bootstrap` |
| **Security** | OIDC instead of static keys, public-access block, AES256 encryption |
| **CI/CD** | GitHub Actions: `plan` on PR, `apply` on `main` |
| **Validation** | Variable validation rules inside the module |
| **Tagging** | `Environment`, `ManagedBy`, plus custom tags passed in |
| **State locking** | DynamoDB lock table prevents concurrent applies |

---

## Possible extensions

- Add CloudFront distribution in front of the bucket
- Introduce `staging` and `prod` environments with separate state keys
- Publish `modules/s3-bucket` to the Terraform Registry
- Add `tflint`, `checkov`, and `terraform-docs` to the CI pipeline
