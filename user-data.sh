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

# Parse JSON using jq (more robust than grep/sed)
DB_USERNAME=$(echo "$SECRET_JSON" | jq -r '.username')
DB_PASSWORD=$(echo "$SECRET_JSON" | jq -r '.password')
DB_HOST=$(echo "$SECRET_JSON" | jq -r '.host')
DB_PORT=$(echo "$SECRET_JSON" | jq -r '.port')
DB_NAME=$(echo "$SECRET_JSON" | jq -r '.dbname')

# Verify all values were parsed successfully
if [ -z "$DB_USERNAME" ] || [ -z "$DB_PASSWORD" ] || [ -z "$DB_HOST" ] || [ -z "$DB_PORT" ] || [ -z "$DB_NAME" ]; then
    echo "[ERROR] Failed to parse secret JSON. One or more values are empty."
    echo "DB_USERNAME: $DB_USERNAME"
    echo "DB_HOST: $DB_HOST"
    echo "DB_PORT: $DB_PORT"
    echo "DB_NAME: $DB_NAME"
    exit 1
fi

echo "[SUCCESS] Database credentials retrieved from Secrets Manager"
echo "  - DB_HOST: $DB_HOST"
echo "  - DB_PORT: $DB_PORT"
echo "  - DB_NAME: $DB_NAME"
echo "  - DB_USER: $DB_USERNAME"
echo "  - DB_PASSWORD: [REDACTED]"

# Create .env file (FORCE OVERWRITE)
echo "[STEP 3] Creating .env file (overwriting any existing file)..."

# Remove existing .env if present
sudo rm -f /opt/csye6225/webapp/.env

cat > /tmp/.env << ENVEOF
DATABASE_URL=postgres://$DB_USERNAME:$DB_PASSWORD@$DB_HOST:$DB_PORT/$DB_NAME
DB_HOST=$DB_HOST
DB_PORT=$DB_PORT
DB_NAME=$DB_NAME
DB_USER=$DB_USERNAME
DB_PASSWORD=$DB_PASSWORD
DB_SSL=true
PORT=8080
NODE_ENV=production
DB_SYNC_ALTER=true
BCRYPT_ROUNDS=12
S3_BUCKET_NAME=${s3_bucket_name}
AWS_REGION=${aws_region}
SNS_TOPIC_ARN=${sns_topic_arn}
LOG_LEVEL=info
LOG_FILE=/var/log/webapp/csye6225.log
STATSD_HOST=localhost
STATSD_PORT=8125
METRICS_ENABLED=true
ENVEOF

# Move to correct location with proper ownership
sudo mv /tmp/.env /opt/csye6225/webapp/.env
sudo chown csye6225:csye6225 /opt/csye6225/webapp/.env
sudo chmod 600 /opt/csye6225/webapp/.env

# Verify .env file creation
if [ -f /opt/csye6225/webapp/.env ]; then
  echo "[SUCCESS] .env file created successfully"
  ls -la /opt/csye6225/webapp/.env
  
  # DEBUG: Verify it has real values, not PLACEHOLDER
  if grep -q "PLACEHOLDER" /opt/csye6225/webapp/.env; then
    echo "[ERROR] .env still contains PLACEHOLDER values!"
    exit 1
  else
    echo "[SUCCESS] .env has real values from Secrets Manager"
  fi
else
  echo "[ERROR] Failed to create .env file"
  exit 1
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
          "log_group_name": "${cloudwatch_group}",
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

  echo "[SUCCESS] CloudWatch config created"
  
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

# Start webapp service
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
  if curl -f http://localhost:8080/healthz 2>/dev/null; then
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
echo "Application Port: 8080"
echo "Health Check: http://localhost:8080/healthz"
echo "CloudWatch Log Group: ${cloudwatch_group}"
echo "CloudWatch Log Stream: $INSTANCE_ID"
echo "SNS Topic ARN: ${sns_topic_arn}"
echo "Secrets Manager: Enabled (DB credentials)"
echo "========================================="