# aws-vpc-foundation

A reusable, secure-by-default multi-AZ VPC module for AWS, plus a minimal
EC2 instance proving it works. Private subnets have **no route to the
internet at all** — no NAT gateway, by design, not by oversight.

## Architecture

```mermaid
flowchart TB
    IGW[Internet Gateway]
    subgraph VPC["VPC 10.0.0.0/16"]
        subgraph AZ_A["eu-central-1a"]
            PubA[Public subnet 10.0.0.0/24]
            PrivA[Private subnet 10.0.10.0/24]
        end
        subgraph AZ_B["eu-central-1b"]
            PubB[Public subnet 10.0.1.0/24]
            PrivB[Private subnet 10.0.11.0/24]
        end
        EP[VPC Interface Endpoints: ssm, ssmmessages, ec2messages]
        S3EP[S3 Gateway Endpoint]
        EC2[EC2 instance - no public IP, no SSH key]
    end
    Internet((Internet))

    Internet <--> IGW
    IGW <--> PubA
    IGW <--> PubB
    PrivA -.no route.-> Internet
    PrivB -.no route.-> Internet
    EC2 --> EP
    EC2 --> S3EP
    PrivA --- EC2
```

## Why no NAT gateway

This isn't a cost shortcut dressed up as a feature. Private subnets get
**zero egress path to the internet** — there's no NAT gateway and no
default route in their route tables at all. Even if something in the
private tier were compromised, there's no route out to the public internet
or to any AWS account other than this one.

Anything the instance needs from AWS (SSM control channel, S3) goes over
VPC endpoints instead, which stay entirely inside AWS's network. The S3
endpoint carries an account-scoped policy, so even that path can't be used
to reach buckets outside this AWS account.

## Why SSM instead of SSH

The EC2 instance has no key pair, no public IP, and no inbound security
group rules — port 22 doesn't exist here. Access is entirely through AWS
Systems Manager Session Manager: IAM-authenticated, logged to CloudTrail,
no keys to leak or rotate.

## Prerequisites

- Terraform >= 1.7.0
- AWS CLI configured with credentials that can create VPCs, EC2 instances,
  IAM roles, S3 buckets, and DynamoDB tables
- The [Session Manager plugin for the AWS CLI](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-working-with-install-plugin.html) —
  without it, `aws ssm start-session` fails with a plugin-not-found error.
  This is the most common stumbling block for this exact workflow, so
  install it before you get to the "Reaching the instance" step below.

## One-time manual setup (state backend)

Terraform's `backend` block can't reference variables or another
resource's output, so there's no way to have Terraform create its own
state bucket and then use it in the same run. This repo creates the
bucket and lock table by hand, once, via the AWS CLI:

```bash
aws s3api create-bucket --bucket <your-bucket-name> --region eu-central-1 \
  --create-bucket-configuration LocationConstraint=eu-central-1

aws s3api put-bucket-versioning --bucket <your-bucket-name> \
  --versioning-configuration Status=Enabled

aws s3api put-bucket-encryption --bucket <your-bucket-name> \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-public-access-block --bucket <your-bucket-name> \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws dynamodb create-table --table-name terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST --region eu-central-1
```

Then edit `envs/dev/dev.s3.tfbackend` and replace `REPLACE_WITH_YOUR_BUCKET_NAME`
with the bucket you just created.

## Deploying

```bash
cd envs/dev
terraform init -backend-config=dev.s3.tfbackend
terraform plan
terraform apply
```

## Reaching the instance

No SSH. Instead:

```bash
aws ssm start-session --target "$(terraform output -raw instance_id)"
```

## Cleanup

This stack is not free to leave running. The 3 interface VPC endpoints
(ssm, ssmmessages, ec2messages), each deployed across 2 AZs, run
continuously (~$45-50/month in eu-central-1 before data processing charges)
whether or not the instance is ever used. Destroy the stack once you're
done evaluating it:

```bash
cd envs/dev
terraform destroy
```

## Repo layout

```
modules/vpc/       reusable VPC module: subnets, routing, endpoints
modules/compute/   reusable SSM-only EC2 module
envs/dev/          root module wiring the two together for a dev environment
```

## Trade-offs and what I'd change at larger scale

- No NAT means no general internet egress for the instance (e.g. no
  `yum update` against public repos) — at real scale you'd likely add a
  NAT gateway or a dedicated egress-filtering proxy for package installs,
  accepting the cost trade-off deliberately rather than defaulting to it.
- Interface VPC endpoints have their own per-AZ hourly cost — with more
  services needed (ECR, CloudWatch Logs, etc.) that adds up and is worth
  comparing against a single NAT gateway's cost.
- Two AZs is enough to prove the multi-AZ subnet design; a production
  setup would likely use three for better fault tolerance.

## Skills demonstrated

- Terraform module design (clear inputs/outputs, no hardcoded values)
- Least-privilege network design (default-deny private subnets)
- VPC interface/gateway endpoints
- IAM instance profiles scoped to a single managed policy
- Remote state with S3 + DynamoDB locking
