TF AWS Infra — Assignment 4 (VPC + Subnets + Routes)-1

Infrastructure-as-Code for the networking baseline required by the assignment:

1 VPC

3 public subnets (one per AZ)

3 private subnets (one per AZ)

Internet Gateway

Public route table with 0.0.0.0/0 → IGW

Private route table

No hard-coded values; fully parameterized for multiple VPCs in the same account/region.

🧰 Prerequisites

Terraform ≥ 1.6

AWS CLI v2 (configured with profiles; no default profile)

Git

Access to your DEV and DEMO AWS member accounts

Confirm installs:

terraform -version
aws --version
git --version

🔐 AWS CLI Profiles

Configure once on your machine:

aws configure --profile dev
aws configure --profile demo

# Verify:
aws sts get-caller-identity --profile dev
aws sts get-caller-identity --profile demo


Always select a profile before running Terraform:

# PowerShell (Windows)
$env:AWS_PROFILE = "dev"   # or "demo"

# macOS/Linux
export AWS_PROFILE=dev     # or demo

📁 Repository Layout
.
├─ .github/workflows/terraform-ci.yml   # CI: fmt + validate on PRs/pushes
├─ .gitignore
├─ README.md
├─ main.tf
├─ providers.tf
├─ variables.tf
└─ outputs.tf

⚙️ Variables (no hard-coding)

Key inputs:

Variable	Type	Default	Notes
region	string	"us-east-1"	Deployment region
name_prefix	string	—	Required; keeps names unique (e.g., net-a4-dev)
vpc_cidr	string	"10.10.0.0/16"	Must be non-overlapping if you create multiple VPCs
az_count	number	3	Assignment requires 3 AZs
az_names	list(string)	[]	Optional explicit AZs; otherwise first 3 available are used
subnet_newbits	number	4	How subnets are carved from the VPC
map_public_ip_on_launch	bool	true	Public subnet behavior
public_route_cidr	string	"0.0.0.0/0"	Default route in public RT
tags	map(string)	{}	Common tags (Owner, Course, Env, etc.)
🧪 Provide Values (four easy options)

Option A — *.auto.tfvars (recommended)
Create dev.auto.tfvars (auto-loaded):

region      = "us-east-1"
name_prefix = "net-a4-dev"
vpc_cidr    = "10.10.0.0/16"

tags = {
  Owner  = "YourName"
  Course = "CSYE6225"
  Env    = "dev"
}


Create a second file (e.g., dev2.auto.tfvars) for a second VPC:

region      = "us-east-1"
name_prefix = "net-a4-dev2"
vpc_cidr    = "10.20.0.0/16"


Option B — terraform.tfvars (auto-loaded, single stack)
Option C — Environment variables (TF_VAR_*)
Option D — CLI flags -var "name=value"

▶️ Run (fmt → validate → init → plan → apply)

With AWS_PROFILE set:

terraform fmt -recursive
terraform validate
terraform init

# Using auto tfvars
terraform plan
terraform apply -auto-approve


Create a 2nd VPC in the same account/region (non-overlapping CIDR + different prefix):

# If using a second tfvars file:
terraform plan -var-file="dev2.auto.tfvars"
terraform apply -auto-approve -var-file="dev2.auto.tfvars"


Destroy a stack:

terraform destroy -auto-approve
# or
terraform destroy -auto-approve -var-file="dev2.auto.tfvars"

✅ What This Creates (per apply)

VPC name_prefix-<rand>-vpc

3 public subnets (one per AZ)

3 private subnets (one per AZ)

IGW attached to the VPC

Public RT with route 0.0.0.0/0 → IGW

Private RT, both RTs associated to the right subnets

Outputs:

vpc_id

public_subnet_ids

private_subnet_ids

🤖 CI: GitHub Actions

/.github/workflows/terraform-ci.yml runs on PRs & pushes to main:

terraform fmt -check -recursive

terraform init -backend=false

terraform validate -no-color

Branch Protection (Repo → Settings → Branches):

Require a pull request before merging

Dismiss stale approvals

Require status checks to pass

Require branches to be up to date

Add required check: Terraform CI / validate

If you don’t see the check to select, run the workflow once (Actions → Terraform CI → Run workflow).

🧭 Demo Flow (as required)

Clone from GitHub main on a clean machine.

Set AWS_PROFILE (dev or demo).

terraform init && terraform validate

terraform plan && terraform apply -auto-approve
Show VPC, subnets, IGW, route tables in console.

Create a second VPC in same region/account with a different name_prefix and non-overlapping vpc_cidr.

terraform destroy -auto-approve to clean up.

🛠️ Troubleshooting

“No event triggers defined in on” in Actions
Add push and workflow_dispatch to the workflow on: block.

Credentials/profile issues
Ensure AWS_PROFILE is set and aws sts get-caller-identity works.

CIDR conflicts
Pick non-overlapping VPC CIDRs (10.10.0.0/16, 10.20.0.0/16, etc.).

Git error: “dubious ownership” on Windows
Mark the path safe or re-clone as your user:

git config --global --add safe.directory C:/path/to/repo

📄 Notes

This repo covers networking for Assignment 4.

The Ubuntu 24.04 setup script for the web app should live in your web-app repo (not here).

📚 License

Private, coursework use only.
