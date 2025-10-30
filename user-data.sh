#!/bin/bash
set -e

# Redirect all output to log file
exec > >(tee -a /var/log/user-data.log) 2>&1

echo "========================================="
echo "EC2 User Data Script - Assignment 7"
echo "Start Time: $(date)"
echo "========================================="

# Wait for RDS to be fully available
echo "Waiting 60 seconds for RDS to be ready..."
sleep 60

# ========================================
# CREATE APPLICATION .ENV FILE
# ========================================

echo "Creating /opt/csye6225/webapp/.env..."
cat > /opt/csye6225/webapp/.env << 'ENVEOF'
DATABASE_URL=postgres://${db_username}:${db_password}@${db_host}:${db_port}/${db_name}?sslmode=require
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
LOG_LEVEL=info
ENVEOF

# Set proper permissions
echo "Setting file permissions..."
chown csye6225:csye6225 /opt/csye6225/webapp/.env
chmod 600 /opt/csye6225/webapp/.env

# Verify file was created
if [ -f /opt/csye6225/webapp/.env ]; then
  echo "✓ .env file created successfully"
  ls -la /opt/csye6225/webapp/.env
else
  echo "✗ ERROR: .env file not created"
  exit 1
fi

# ========================================
# CREATE LOG DIRECTORY
# ========================================

echo "Creating log directory..."
mkdir -p /var/log/webapp
chown -R csye6225:csye6225 /var/log/webapp
chmod 755 /var/log/webapp

# ========================================
# CONFIGURE CLOUDWATCH AGENT
# ========================================

echo "Configuring CloudWatch agent..."

# Get instance ID
INSTANCE_ID=$(ec2-metadata --instance-id | cut -d " " -f 2)
echo "Instance ID: $INSTANCE_ID"

# Create CloudWatch agent configuration
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << 'CWEOF'
{
  "agent": {
    "metrics_collection_interval": 60,
    "run_as_user": "root"
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/webapp/csye6225.log",
            "log_group_name": "/aws/ec2/csye6225",
            "log_stream_name": "{instance_id}",
            "timezone": "UTC",
            "timestamp_format": "%Y-%m-%dT%H:%M:%S.%fZ"
          }
        ]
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
      "InstanceId": "$${aws:InstanceId}",
      "Environment": "production"
    }
  }
}
CWEOF

echo "CloudWatch agent config created"

# Start CloudWatch agent
echo "Starting CloudWatch agent..."
/opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl \
  -a fetch-config \
  -m ec2 \
  -s \
  -c file:/opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json

# Verify CloudWatch agent is running
sleep 5
if systemctl is-active --quiet amazon-cloudwatch-agent; then
  echo "✓ CloudWatch agent started successfully"
  systemctl status amazon-cloudwatch-agent --no-pager | head -20
else
  echo "✗ ERROR: CloudWatch agent failed to start"
  systemctl status amazon-cloudwatch-agent --no-pager
  journalctl -u amazon-cloudwatch-agent -n 50 --no-pager
fi

# ========================================
# RESTART APPLICATION SERVICE
# ========================================

echo "Restarting webapp.service..."
systemctl daemon-reload
systemctl restart webapp.service

# Wait for service to start
echo "Waiting 15 seconds for service to start..."
sleep 15

# Check service status
if systemctl is-active --quiet webapp.service; then
  echo "✓ webapp.service is ACTIVE"
  systemctl status webapp.service --no-pager | head -20
else
  echo "✗ webapp.service FAILED to start"
  echo "Service status:"
  systemctl status webapp.service --no-pager
  echo ""
  echo "Recent logs:"
  journalctl -u webapp.service -n 100 --no-pager
  exit 1
fi

# ========================================
# HEALTH CHECK
# ========================================

echo "Testing application health check..."
sleep 5

for i in {1..10}; do
  if curl -f http://localhost:${app_port}/healthz; then
    echo "✓ Health check PASSED"
    break
  else
    echo "Health check attempt $i/10 failed, retrying..."
    sleep 3
  fi
done

echo "========================================="
echo "User Data Script Complete"
echo "End Time: $(date)"
echo "========================================="