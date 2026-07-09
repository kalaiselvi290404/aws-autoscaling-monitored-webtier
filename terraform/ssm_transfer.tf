############################################
# S3 bucket used by the aws_ssm Ansible
# connection plugin as a file-transfer
# intermediary (both control node and
# managed instances read/write here).
############################################

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "ssm_transfer" {
  bucket = "${var.project_name}-ssm-transfer-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name    = "${var.project_name}-ssm-transfer"
    Project = "aws-autoscaling-monitored-webtier"
  }
}

resource "aws_s3_bucket_public_access_block" "ssm_transfer" {
  bucket = aws_s3_bucket.ssm_transfer.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "ssm_transfer" {
  bucket = aws_s3_bucket.ssm_transfer.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "ssm_transfer" {
  bucket = aws_s3_bucket.ssm_transfer.id

  rule {
    id     = "expire-transfer-objects"
    status = "Enabled"

    filter {}

    expiration {
      days = 1
    }
  }
}

resource "aws_iam_policy" "ssm_transfer_policy" {
  name        = "web-tier-ssm-transfer-policy"
  description = "Allows instances to read/write the aws_ssm file-transfer bucket"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:PutObject",
          "s3:GetObject",
          "s3:GetEncryptionConfiguration"
        ]
        Resource = "${aws_s3_bucket.ssm_transfer.arn}/*"
      },
      {
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = aws_s3_bucket.ssm_transfer.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "attach_ssm_transfer" {
  role       = aws_iam_role.web_tier_role.name
  policy_arn = aws_iam_policy.ssm_transfer_policy.arn
}
