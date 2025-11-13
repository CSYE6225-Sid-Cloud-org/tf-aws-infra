#!/bin/bash
set -e
exec > >(tee -a /var/log/user-data.log) 2>&1

echo "========================================="
echo "EC2 User Data Script - Assignment 8"
echo "Start Time: $(date)"

# Get instance ID using IMDSv2
TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" 2>/dev/null)
INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id 2>/dev/null)
echo "Instance ID: $INSTANCE_ID"
echo "========================================="

# Wait for RDS
echo "[STEP 1] Waiting 60 seconds for RDS to be ready..."
sleep 60

# Create .env file - CRITICAL: No quotes around ENVEOF to allow variable substitution
echo "[STEP 2] Creating .env file..."

cat > /opt/csye6225/webapp/.env << ENVEOF
DATABASE_URL=postgres://${db_username}:${db_password}@${db_host}:${db_port}/${db_name}
DB_HOST=${db_host}
DB_PORT=${db_port}
DB_NAME=${db_name}
DB_USER=${db_username}
DB_PASSWORD=${db_password}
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

# Verify variables were substituted
echo "[STEP 2.5] Verifying .env variables..."
if grep -q '\$\{' /opt/csye6225/webapp/.env; then
  echo "✗ ERROR: .env contains unsubstituted variables!"
  grep '\$\{' /opt/csye6225/webapp/.env | head -5
  exit 1
else
  echo "✓ .env variables properly substituted"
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
          "timezone": "UTC",
          "timestamp_format": "%Y-%m-%dT%H:%M:%S.%fZ"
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
  echo "⚠ CloudWatch agent not found - skipping"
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

HEALTH_CHECK_PASSED=false

for i in {1..10}; do
  if curl -f http://localhost:${app_port}/healthz; then
    echo ""
    echo "✓ Health check PASSED"
    break
  else
    echo "[WARNING] Health check attempt $i/10 failed, retrying in 3 seconds..."
    sleep 3
  fi
done

if [ "$HEALTH_CHECK_PASSED" = false ]; then
  echo "[ERROR] Health check FAILED after 10 attempts"
  echo "Application logs:"
  journalctl -u webapp.service -n 50 --no-pager
  exit 1
fi

echo "========================================="
echo "[SUCCESS] User Data Script Completed Successfully"
echo "End Time: $(date)"
echo "========================================="
echo "Instance ID: $INSTANCE_ID"
echo "Application Port: ${app_port}"
echo "Health Check: http://localhost:${app_port}/healthz"
echo "CloudWatch Log Group: /aws/ec2/csye6225"
echo "CloudWatch Log Stream: $INSTANCE_ID"
echo "========================================"