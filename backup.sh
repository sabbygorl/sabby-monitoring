#!/bin/bash

# Variables
DATE=$(date +%Y-%m-%d_%H-%M-%S)
BACKUP_DIR="/opt/backups/monitoring"
S3_BUCKET="s3://sabby-monitoring-backups"
MONITORING_DIR="/opt/monitoring"

# Create local backup directory
mkdir -p $BACKUP_DIR

echo "Starting backup at $DATE..."

# Stop containers briefly for consistent backup
cd $MONITORING_DIR
docker compose pause

# Backup config files
tar -czf $BACKUP_DIR/monitoring-config-$DATE.tar.gz \
  $MONITORING_DIR/docker-compose.yml \
  $MONITORING_DIR/prometheus/ \
  $MONITORING_DIR/grafana/

# Backup Docker volumes
docker run --rm \
  -v monitoring_grafana-data:/data \
  -v $BACKUP_DIR:/backup \
  alpine tar -czf /backup/grafana-data-$DATE.tar.gz /data

docker run --rm \
  -v monitoring_prometheus-data:/data \
  -v $BACKUP_DIR:/backup \
  alpine tar -czf /backup/prometheus-data-$DATE.tar.gz /data

docker run --rm \
  -v monitoring_nagios-data:/data \
  -v $BACKUP_DIR:/backup \
  alpine tar -czf /backup/nagios-data-$DATE.tar.gz /data

# Resume containers
docker compose unpause

# Upload to S3
echo "Uploading to S3..."
aws s3 cp $BACKUP_DIR/monitoring-config-$DATE.tar.gz $S3_BUCKET/configs/
aws s3 cp $BACKUP_DIR/grafana-data-$DATE.tar.gz $S3_BUCKET/volumes/
aws s3 cp $BACKUP_DIR/prometheus-data-$DATE.tar.gz $S3_BUCKET/volumes/
aws s3 cp $BACKUP_DIR/nagios-data-$DATE.tar.gz $S3_BUCKET/volumes/

# Delete local backups older than 7 days
find $BACKUP_DIR -type f -mtime +7 -delete

echo "Backup completed successfully at $(date)!"
