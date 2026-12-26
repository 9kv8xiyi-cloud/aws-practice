terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # 本番適用前に、暗号化・ロック・アクセス制限を有効にした S3 バックエンドを設定する。
  # バケットは事前に作成しておく。
  # backend "s3" {
  #   bucket       = "<state バケット名>"
  #   key          = "ec/prod/terraform.tfstate"
  #   region       = "ap-northeast-1"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}

provider "aws" {
  region = var.region

  # 共通タグ。タグに対応するすべてのリソースに付与される。
  default_tags {
    tags = {
      Project = var.project
      Env     = var.env
    }
  }
}

module "network" {
  source = "../../modules/network"

  project         = var.project
  env             = var.env
  region          = var.region
  vpc_cidr        = var.vpc_cidr
  subnets         = var.subnets
  s3_image_bucket = var.s3_image_bucket
}

module "security" {
  source = "../../modules/security"

  project                = var.project
  env                    = var.env
  vpc_id                 = module.network.vpc_id
  subnet_ids             = module.network.subnet_ids
  app_port               = var.app_port
  db_port                = var.db_port
  app_https_egress_cidrs = var.app_https_egress_cidrs
}
