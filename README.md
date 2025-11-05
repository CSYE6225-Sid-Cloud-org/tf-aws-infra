# 🏗️ Terraform AWS Infrastructure - Assignment 7

Complete infrastructure-as-code for cloud-native web application with CloudWatch monitoring and Route53 DNS.

---

## 📋 **What This Creates**

- **VPC** with 3 public + 3 private subnets across 3 AZs
- **Internet Gateway** with public routing
- **Security Groups** for application and database
- **RDS PostgreSQL 16** in private subnets
- **S3 Bucket** (private, encrypted, lifecycle policy)
- **EC2 Instance** from custom AMI with IAM role
- **CloudWatch** log group for application logs
- **Route53** A record pointing domain to EC2
- **IAM Role** with S3 and CloudWatch permissions

---

## 🧰 **Prerequisites**

```bash
terraform >= 1.6.0
aws-cli >= 2.x

# Verify
terraform --version
aws --version
```

### **AWS CLI Profiles:**

```bash
# Configure DEV profile
aws configure --profile dev

# Configure DEMO profile
aws configure --profile demo

# Verify
aws sts get-caller-identity --profile dev
aws sts get-caller-identity --profile demo
```

---

## 🚀 **Deployment**

### **Deploy to DEV:**

```bash
# Set AWS profile
export AWS_PROFILE=dev

# Initialize
terraform init

# Format and validate
terraform fmt -recursive
terraform validate

# Plan
terraform plan

# Apply
terraform apply

# Type 'yes'
```

### **Deploy to DEMO:**

```bash
# Switch profile
export AWS_PROFILE=demo

# Deploy
terraform apply
```

### **Destroy:**

```bash
terraform destroy
```

---

## ⚙️ **Configuration**

### **Environment Files:**

The repository uses automatic environment switching via `.auto.tfvars` files:

**`dev.auto.tfvars`** (Development):
- VPC CIDR: `10.0.0.0/16`
- Domain: `dev.siddhanth-pai.me`
- AWS Profile: `dev`

**`demo.auto.tfvars`** (Demo/Production):
- VPC CIDR: `10.10.0.0/16`
- Domain: `siddhanth-pai.me`
- AWS Profile: `demo`

### **Switching Environments:**

```bash
# For DEV
export AWS_PROFILE=dev
terraform apply
# Automatically uses dev.auto.tfvars

# For DEMO
export AWS_PROFILE=demo
terraform apply
# Automatically uses demo.auto.tfvars
```

---

## 📂 **Repository Structure**

```
tf-aws-infra/
├── .github/workflows/
│   └── terraform-ci.yml       # CI workflow
├── main.tf                     # Core infrastructure
├── variables.tf                # Variable definitions
├── outputs.tf                  # Output values
├── providers.tf                # Provider config
├── iam.tf                      # IAM roles/policies
├── cloudwatch.tf              # Log groups
├── route53.tf                 # DNS config
├── user-data.sh               # EC2 init script
├── dev.auto.tfvars            # DEV environment
├── demo.auto.tfvars           # DEMO environment
├── .gitignore
└── README.md
```

---

## 🎯 **Common Commands**

### **Terraform:**

```bash
# Initialize
terraform init

# Format code
terraform fmt -recursive

# Validate
terraform validate

# Plan changes
terraform plan

# Apply changes
terraform apply

# Show current state
terraform show

# List resources
terraform state list

# Get specific output
terraform output instance_public_ip
terraform output -raw db_password

# Destroy all resources
terraform destroy
```

### **AWS CLI:**

```bash
# View CloudWatch logs
aws logs tail /aws/ec2/csye6225 --follow --profile dev

# List CloudWatch metrics
aws cloudwatch list-metrics --namespace CSYE6225/WebApp --profile dev

# Get AMI from SSM
aws ssm get-parameter --name /images/webapp/latest-ami-id --profile dev

# List EC2 instances
aws ec2 describe-instances --profile dev

# List RDS instances
aws rds describe-db-instances --profile dev

# List S3 buckets
aws s3 ls --profile dev
```

---

## 🔍 **Key Variables**

| Variable | Default | Description |
|----------|---------|-------------|
| `region` | `us-east-1` | AWS region |
| `aws_profile` | `""` | AWS CLI profile |
| `name_prefix` | `csye6225` | Resource prefix |
| `vpc_cidr` | `10.0.0.0/16` | VPC CIDR |
| `az_count` | `3` | Number of AZs |
| `instance_type` | `t3.micro` | EC2 type |
| `app_port` | `8080` | App port |
| `domain_name` | `siddhanth-pai.me` | Domain |
| `subdomain` | `""` | Subdomain |

---

## 🐛 **Troubleshooting**

### **AMI Not Found:**
```bash
# Check SSM parameter
aws ssm get-parameter \
  --name /images/webapp/latest-ami-id \
  --profile dev

# If missing, trigger AMI build via GitHub Actions
```

### **VPC CIDR Conflict:**
```bash
# Ensure different CIDRs
# DEV:  10.0.0.0/16
# DEMO: 10.10.0.0/16
```

### **Route53 Zone Not Found:**
```bash
# List hosted zones
aws route53 list-hosted-zones --profile dev

# Create if missing
aws route53 create-hosted-zone \
  --name siddhanth-pai.me \
  --caller-reference $(date +%s) \
  --profile dev
```

### **Health Check Returns 503:**
```bash
# SSH to instance
ssh -i ~/.ssh/csye6225-key.pem ec2-user@<IP>

# Check webapp service
sudo systemctl status webapp

# View logs
sudo journalctl -u webapp -f
sudo tail -f /var/log/webapp/csye6225.log

# Check RDS connection
nc -zv <RDS_ENDPOINT> 5432

# Verify .env file
sudo cat /opt/csye6225/webapp/.env
```

---

## 📊 **Outputs After Apply**

After running `terraform apply`, you'll see:

```
Outputs:

deployment_summary = <<-EOT
  ========================================
  DEPLOYMENT COMPLETE
  ========================================
  
  URL (IP):     http://54.123.45.67:8080/healthz
  URL (Domain): http://dev.siddhanth-pai.me:8080/healthz
  
  Database:     csye6225.xxxxx.us-east-1.rds.amazonaws.com:5432
  S3 Bucket:    abc123-uuid-bucket-name
  
  CloudWatch:   /aws/ec2/csye6225
  Metrics:      CSYE6225/WebApp
  ========================================
EOT

instance_public_ip = "54.123.45.67"
webapp_domain_url = "http://dev.siddhanth-pai.me:8080/healthz"
```

---

## 🎓 **Assignment 7 Requirements**

### **✅ Completed:**
- [x] Route53 DNS configuration
- [x] CloudWatch log group creation
- [x] CloudWatch agent in AMI
- [x] IAM role with CloudWatch permissions
- [x] User-data configures CloudWatch agent
- [x] Application logs to file
- [x] Metrics sent to CloudWatch
- [x] No hardcoded values
- [x] Environment switching (dev/demo)

---

## 🔐 **Security**

- **RDS** in private subnets (no internet access)
- **S3** private bucket with encryption
- **IAM roles** instead of access keys
- **Security groups** with least privilege
- **Random passwords** for RDS

---

## 📞 **Support**

**Issues:** [GitHub Issues](https://github.com/CSYE6225-Sid-Cloud-org/tf-aws-infra/issues)

**CloudWatch Console:**
- Logs: `/aws/ec2/csye6225`
- Metrics: `CSYE6225/WebApp`

---

## 👨‍💻 **Author**

**Siddhanth Pai**  
CSYE6225 - Cloud Computing  
Northeastern University

---

## 📝 **License**

Educational project for CSYE6225 course.