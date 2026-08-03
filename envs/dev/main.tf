locals {
  tags = {
    Project     = "aws-vpc-foundation"
    Environment = "dev"
    ManagedBy   = "terraform"
  }
}

module "vpc" {
  source = "../../modules/vpc"

  vpc_cidr             = var.vpc_cidr
  azs                  = var.azs
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  name_prefix          = var.name_prefix
  tags                 = local.tags
}

module "compute" {
  source = "../../modules/compute"

  vpc_id                          = module.vpc.vpc_id
  private_subnet_id               = module.vpc.private_subnet_ids[0]
  vpc_endpoints_security_group_id = module.vpc.vpc_endpoints_security_group_id
  s3_prefix_list_id               = module.vpc.s3_prefix_list_id
  instance_type                   = var.instance_type
  name_prefix                     = var.name_prefix
  tags                            = local.tags
}
