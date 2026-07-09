#!/bin/bash
set -euo pipefail

dnf install -y nginx
systemctl enable nginx

TOKEN=$(curl -sX PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
INSTANCE_ID=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
AZ=$(curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/availability-zone)

cat > /usr/share/nginx/html/index.html <<HTML
<html>
  <head><title>${project_name}</title></head>
  <body>
    <h1>${project_name}</h1>
    <p>Served by instance: $INSTANCE_ID</p>
    <p>Availability zone: $AZ</p>
  </body>
</html>
HTML

systemctl start nginx
