# Auto-Scaling, Monitored Web Tier

Project 3 of a 3-project AWS portfolio. A self-healing web tier on EC2 that scales on CPU load, is configured with Ansible instead of baked/golden images, and is monitored end-to-end with CloudWatch — no SSH keys anywhere.

## Architecture

- **Networking**: single VPC (`10.0.0.0/16`) across two AZs in `ap-south-1` (Mumbai). Two public subnets host the ALB and a single NAT gateway; two private subnets host the ASG instances. A single shared NAT gateway is used (cost trade-off over one-per-AZ; acceptable for a demo, would split for production HA).
- **Compute**: a Launch Template (Amazon Linux 2023, `t3.micro`, IMDSv2 enforced, detailed 1-minute monitoring enabled) behind an Auto Scaling Group, `min=2 / max=4 / desired=2`.
- **Load balancing**: an internet-facing Application Load Balancer with an HTTP listener and target group performing HTTP health checks against `/`.
- **Access model**: no SSH keys or bastion host. Instances are reached exclusively via **SSM Session Manager**, using an instance role scoped to `AmazonSSMManagedInstanceCore` plus a narrow CloudWatch push policy and an S3 read/write policy limited to the Ansible SSM file-transfer bucket.
- **Configuration management**: Ansible, run from a WSL control node, targets instances via a dynamic inventory (`amazon.aws.aws_ec2` plugin) filtered by tag, connecting over the `community.aws.aws_ssm` connection plugin (no SSH). The playbook installs nginx, deploys the app, and installs/configures the CloudWatch agent for custom mem/disk metrics.
- **Scaling**: `SimpleScaling` policies (`+1` / `-1` instance) driven by two explicit CloudWatch alarms on ASG-aggregate `CPUUtilization` — high-CPU (>60% for 2 min) triggers scale-out, low-CPU (<20% for 6 min) triggers scale-in.
- **Observability**: a CloudWatch dashboard covering instance count, average CPU (with threshold annotation lines), ALB request count, and ALB target response time.

## Repository layout

```
terraform/    VPC, security groups, IAM, launch template, ASG, ALB, scaling, dashboard
ansible/      dynamic inventory, playbook, roles (common, webapp, cloudwatch_agent)
docs/         case study and interview prep write-ups
scripts/      load-test helpers
```

## Deploying

```
cd terraform
terraform init
terraform apply
```

Then, from a WSL (or other Linux) control node with `ansible-core`, `boto3`, the `amazon.aws`/`community.aws` collections, and the `session-manager-plugin` installed:

```
cd ansible
ansible-playbook playbook.yml
```

The dynamic inventory auto-discovers instances by the `Project` tag, so re-running the playbook after any scale-out event configures new instances automatically — no manual inventory updates.

## Key design decisions and trade-offs

- **SimpleScaling + explicit alarms, not TargetTracking.** Chosen so the alarm → policy relationship is visible and auditable as separate resources, which is more instructive for demonstrating the mechanism than TargetTracking's single opaque resource. Trade-off: a sustained breach re-fires the policy on every evaluation while the ASG cooldown elapses (not just once on the initial transition) — see the load-test findings below for why that matters.
- **Detailed (1-minute) monitoring enabled deliberately.** Standard monitoring only reports CPU every 5 minutes, which is too coarse for 60-second-period alarms to ever leave `INSUFFICIENT_DATA`. The extra ~$2/instance/month is a conscious choice, made to keep the scaling feedback loop demonstrably fast.
- **Single NAT gateway** instead of one per AZ: cost-optimized for a portfolio project; in production this would be one per AZ to avoid a cross-AZ single point of failure for egress.
- **SSM over SSH everywhere**, including for Ansible's own connection plugin — the instance role's `AmazonSSMManagedInstanceCore` permission doubles as both the interactive Session Manager access and the Ansible transport, so there's exactly one remote-access mechanism to reason about, not two.

## Load-test findings (Phase 5)

A live load test (CPU stress via SSM Run Command, not HTTP load — a static nginx page doesn't burn enough CPU to reach the threshold) surfaced two non-obvious behaviors, documented in full in the case study:

1. **Cascading scale-out**: after the first scale-out, the ASG-average CPU stayed above the 60% threshold because the newly launched (unstressed) instance diluted but didn't sufficiently lower the average — causing a second scale-out, correctly capped at `max_size`.
2. **Alarm re-firing**: a CloudWatch alarm continues to invoke its Auto Scaling action on every subsequent breaching evaluation while remaining in `ALARM`, paced by the scaling policy's cooldown — not just once on the initial `OK → ALARM` transition. This is what let scale-in correctly walk all the way back down to `min_size` unassisted.

## Teardown

```
cd terraform
terraform destroy
```
