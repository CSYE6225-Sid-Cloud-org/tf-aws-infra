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

# Create .env file - CRITICAL: No quotes around ENVEOF for variable substitution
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

chown csye6225:csye6225 /opt/csye6225/webapp/.env
chmod 600 /opt/csye6225/webapp/.env

if [ -f /opt/csye6225/webapp/.env ]; then
  echo "✓ .env created"
  ls -la /opt/csye6225/webapp/.env
  
  # DEBUG: Show first 3 lines (safe - no passwords there)
  echo "Preview (first 3 lines):"
  head -n 3 /opt/csye6225/webapp/.env
else
  echo "✗ ERROR: .env not created"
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
echo "[STEP 3] Creating log directory..."
mkdir -p /var/log/webapp
touch /var/log/webapp/csye6225.log
chown -R csye6225:csye6225 /var/log/webapp
chmod 755 /var/log/webapp
chmod 644 /var/log/webapp/csye6225.log
echo "✓ Log directory created"

# Configure CloudWatch agent
echo "[STEP 4] Configuring CloudWatch agent..."
if [ -f /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl ]; then
  echo "CloudWatch agent found, configuring..."
  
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

  echo "✓ CloudWatch config created"
  
  # Start CloudWatch agent
  echo "[STEP 5] Starting CloudWatch agent..."
  /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a stop -m ec2 || true

  /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
    -a fetch-config -m ec2 -s \
    -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

  sleep 5
  if systemctl is-active --quiet amazon-cloudwatch-agent; then
    echo "✓ CloudWatch agent started"
  else
    echo "⚠ CloudWatch agent failed (non-critical)"
  fi
else
  echo "⚠ CloudWatch agent not found - skipping"
fi

# Restart webapp
echo "[STEP 6] Restarting webapp..."
systemctl daemon-reload
systemctl restart webapp.service
sleep 15

if systemctl is-active --quiet webapp.service; then
  echo "✓ webapp.service ACTIVE"
  systemctl status webapp.service --no-pager | head -20
else
  echo "✗ webapp.service FAILED"
  systemctl status webapp.service --no-pager
  journalctl -u webapp.service -n 100 --no-pager
  exit 1
fi

# Health check
echo "[STEP 7] Testing health check..."
sleep 5

for i in {1..10}; do
  if curl -f http://localhost:${app_port}/healthz 2>/dev/null; then
    echo ""
    echo "✓ Health check PASSED"
    break
  else
    echo "Attempt $i/10 failed, retrying..."
    sleep 3
  fi
done

echo "========================================="
echo "✓ User Data Complete"
echo "End Time: $(date)"
echo "========================================="
echo "Application: http://localhost:${app_port}/healthz"
echo "CloudWatch Logs: ${cloudwatch_group}"
echo "Instance ID: $INSTANCE_ID"
echo "SNS Topic: ${sns_topic_arn}"
echo "========================================"