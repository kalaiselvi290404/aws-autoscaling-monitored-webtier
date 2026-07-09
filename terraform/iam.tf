############################################
# IAM Role for ASG EC2 Instances
############################################

resource "aws_iam_role" "web_tier_role" {
  name = "web-tier-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Project = "aws-autoscaling-monitored-webtier"
  }
}

############################################
# Custom policy: CloudWatch metrics & logs
############################################

resource "aws_iam_policy" "cloudwatch_policy" {
  name        = "web-tier-cloudwatch-policy"
  description = "Allows instances to push custom metrics and logs to CloudWatch"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "cloudwatch:PutMetricData",
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogStreams"
        ]
        Resource = "*"
      }
    ]
  })
}

############################################
# Attach policies to the role
############################################

resource "aws_iam_role_policy_attachment" "attach_cloudwatch" {
  role       = aws_iam_role.web_tier_role.name
  policy_arn = aws_iam_policy.cloudwatch_policy.arn
}

# Session Manager access (no SSH keys) - also covers the aws_ssm
# Ansible connection plugin used to reach private-subnet instances.
resource "aws_iam_role_policy_attachment" "attach_ssm" {
  role       = aws_iam_role.web_tier_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

############################################
# Instance profile (attaches to Launch Template)
############################################

resource "aws_iam_instance_profile" "web_tier_profile" {
  name = "web-tier-instance-profile"
  role = aws_iam_role.web_tier_role.name
}
