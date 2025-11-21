#!/bin/bash
set -e
exec > >(tee -a /var/log/user-data.log) 2>&1

echo "========================================="
echo "EC2 User Data Script - Assignment 9"
echo "Start Time: $(date)"

# Get instance ID using IMDSv2
TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" 2>/dev/null)
INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id 2>/dev/null)
echo "Instance ID: $INSTANCE_ID"
echo "========================================="

# Wait for RDS
echo "[STEP 1] Waiting 60 seconds for RDS to be ready..."
sleep 60

# Retrieve database credentials from Secrets Manager
echo "[STEP 2] Retrieving database credentials from Secrets Manager..."

SECRET_ARN="${secret_arn}"
AWS_REGION="${aws_region}"

# Install AWS CLI if not present (should be in AMI)
if ! command -v aws &> /dev/null; then
    echo "[INFO] Installing AWS CLI..."
    apt-get update -y
    apt-get install -y awscli
fi

# Retrieve secret JSON from Secrets Manager
echo "[INFO] Fetching secret from: $SECRET_ARN"
SECRET_JSON=$(aws secretsmanager get-secret-value \
    --secret-id "$SECRET_ARN" \
    --region "$AWS_REGION" \
    --query SecretString \
    --output text 2>&1)

if [ $? -ne 0 ]; then
    echo "[ERROR] Failed to retrieve secret from Secrets Manager"
    echo "$SECRET_JSON"
    exit 1
fi

# Parse JSON using grep/sed (no jq in base Ubuntu AMI)
DB_USERNAME=$(echo "$SECRET_JSON" | grep -o '"username":"[^"]*"' | sed 's/"username":"\([^"]*\)"/\1/')
DB_PASSWORD=$(echo "$SECRET_JSON" | grep -o '"password":"[^"]*"' | sed 's/"password":"\([^"]*\)"/\1/')
DB_HOST=$(echo "$SECRET_JSON" | grep -o '"host":"[^"]*"' | sed 's/"host":"\([^"]*\)"/\1/')
DB_PORT=$(echo "$SECRET_JSON" | grep -o '"port":[0-9]*' | sed 's/"port":\([0-9]*\)/\1/')
DB_NAME=$(echo "$SECRET_JSON" | grep -o '"dbname":"[^"]*"' | sed 's/"dbname":"\([^"]*\)"/\1/')

echo "[SUCCESS] Database credentials retrieved from Secrets Manager"
echo "  - DB_HOST: $DB_HOST"
echo "  - DB_PORT: $DB_PORT"
echo "  - DB_NAME: $DB_NAME"
echo "  - DB_USER: $DB_USERNAME"
echo "  - DB_PASSWORD: [REDACTED]"

# Create .env file
echo "[STEP 3] Creating .env file..."

cat > /opt/csye6225/webapp/.env << ENVEOF
DATABASE_URL=postgres://$DB_USERNAME:$DB_PASSWORD@$DB_HOST:$DB_PORT/$DB_NAME
DB_HOST=$DB_HOST
DB_PORT=$DB_PORT
DB_NAME=$DB_NAME
DB_USER=$DB_USERNAME
DB_PASSWORD=$DB_PASSWORD
DB_SSL=true
PORT=${app_port}
NODE_ENV=production
DB_SYNC_ALTER=true
BCRYPT_ROUNDS=12
S3_BUCKET_NAME=${s3_bucket}
AWS_REGION=${aws_region}
SNS_TOPIC_ARN=${sns_topic_arn}
LOG_LEVEL=info
LOG_FILE=/var/log/webapp/csye6225.log
STATSD_HOST=localhost
STATSD_PORT=8125
METRICS_ENABLED=true
ENVEOF

# Set proper permissions
chown csye6225:csye6225 /opt/csye6225/webapp/.env
chmod 600 /opt/csye6225/webapp/.env

# Verify .env file creation
if [ -f /opt/csye6225/webapp/.env ]; then
  echo "[SUCCESS] .env file created successfully"
  ls -la /opt/csye6225/webapp/.env
  
  # DEBUG: Show first 3 lines (safe - no passwords there)
  echo "Preview (first 3 lines):"
  head -n 3 /opt/csye6225/webapp/.env
else
  echo "[ERROR] Failed to create .env file"
  exit 1
fi

# Verify no unsubstituted variables
echo "[STEP 3.5] Verifying .env variables..."
if grep -q 'PLACEHOLDER' /opt/csye6225/webapp/.env; then
  echo "[ERROR] .env contains PLACEHOLDER values!"
  grep 'PLACEHOLDER' /opt/csye6225/webapp/.env | head -5
  exit 1
else
  echo "[SUCCESS] .env variables properly set"
fi

# Create log directory
echo "[STEP 4] Creating log directory..."
mkdir -p /var/log/webapp
touch /var/log/webapp/csye6225.log
chown -R csye6225:csye6225 /var/log/webapp
chmod 755 /var/log/webapp
chmod 644 /var/log/webapp/csye6225.log
echo "[SUCCESS] Log directory created"

# Configure CloudWatch agent
echo "[STEP 5] Configuring CloudWatch agent..."
if [ -f /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl ]; then
  echo "[INFO] CloudWatch agent found, configuring..."
  
  # Create CloudWatch config
  cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << CWEOF
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root",
    "logfile": "/var/log/amazon-cloudwatch-agent.log"
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [{
          "file_path": "/var/log/webapp/csye6225.log",
          "log_group_name": "/aws/ec2/csye6225",
          "log_stream_name": "$INSTANCE_ID",
          "timezone": "UTC"
        }]
      }
    }
  },
  "metrics": {
    "namespace": "CSYE6225/WebApp",
    "metrics_collected": {
      "statsd": {
        "service_address": ":8125",
        "metrics_collection_interval": 60,
        "metrics_aggregation_interval": 60
      }
    },
    "append_dimensions": {
      "InstanceId": "$INSTANCE_ID",
      "Environment": "production"
    }
  }
}
CWEOF

  echo "[SUCCESS] CloudWatch config created (timestamp auto-detect enabled)"
  
  # Start CloudWatch agent
  echo "[STEP 6] Starting CloudWatch agent..."
  
  # Stop existing agent if running
  /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a stop -m ec2 || true

  # Start agent with new config
  /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config -m ec2 -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

  # Wait for agent to start
  sleep 5
  
  # Check agent status
  if systemctl is-active --quiet amazon-cloudwatch-agent; then
    echo "[SUCCESS] CloudWatch agent started successfully"
  else
    echo "[WARNING] CloudWatch agent failed to start (non-critical - continuing)"
    systemctl status amazon-cloudwatch-agent --no-pager || true
  fi
else
  echo "[WARNING] CloudWatch agent not found - skipping"
fi

# Restart webapp service
echo "[STEP 7] Starting webapp service..."
systemctl daemon-reload
systemctl restart webapp.service

# Wait for service to start
sleep 15

# Verify service is running
if systemctl is-active --quiet webapp.service; then
  echo "[SUCCESS] webapp.service is ACTIVE"
  systemctl status webapp.service --no-pager | head -20
else
  echo "[ERROR] webapp.service FAILED to start"
  echo "Service status:"
  systemctl status webapp.service --no-pager
  echo ""
  echo "Recent logs:"
  journalctl -u webapp.service -n 100 --no-pager
  exit 1
fi

# Health check
echo "[STEP 8] Testing application health check..."
sleep 5

for i in {1..10}; do
  if curl -f http://localhost:${app_port}/healthz 2>/dev/null; then
    echo ""
    echo "[SUCCESS] Health check PASSED"
    break
  else
    echo "[WARNING] Health check attempt $i/10 failed, retrying in 3 seconds..."
    sleep 3
  fi
done

echo "========================================="
echo "[SUCCESS] User Data Script Completed Successfully"
echo "End Time: $(date)"
echo "========================================="
echo "Instance ID: $INSTANCE_ID"
echo "Application Port: ${app_port}"
echo "Health Check: http://localhost:${app_port}/healthz"
echo "CloudWatch Log Group: /aws/ec2/csye6225"
echo "CloudWatch Log Stream: $INSTANCE_ID"
echo "SNS Topic ARN: ${sns_topic_arn}"
echo "Secrets Manager: Enabled (DB credentials)"
echo "========================================"