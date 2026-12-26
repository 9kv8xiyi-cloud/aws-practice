locals {
  public_subnets = { for k, s in var.subnets : k => s if s.type == "public" }
  app_subnets    = { for k, s in var.subnets : k => s if s.type == "app" }

  # AZ の末尾文字（a / c）
  az_suffix = { for k, s in var.subnets : k => trimprefix(s.az, var.region) }

  # NAT は AZ ごとに1台。キー a / c、値は配置先の public サブネット名
  nat_subnets = { for k, s in local.public_subnets : local.az_suffix[k] => k }
}

resource "aws_vpc" "this" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "vpc-${var.project}-${var.env}" }
}

resource "aws_subnet" "this" {
  for_each = var.subnets

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.value.az
  cidr_block              = each.value.cidr
  map_public_ip_on_launch = false

  tags = { Name = each.key }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "igw-${var.project}-${var.env}" }
}

# 決済代行に登録する固定 IP（Q-06）。NAT と分離し、削除を禁止する。
resource "aws_eip" "nat" {
  for_each = local.nat_subnets

  domain = "vpc"

  tags = { Name = "eip-nat-${each.key}" }

  lifecycle {
    prevent_destroy = true
  }
}

resource "aws_nat_gateway" "this" {
  for_each = local.nat_subnets

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.this[each.value].id

  tags = { Name = "nat-${each.key}" }

  depends_on = [aws_internet_gateway.this]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "rtb-public" }
}

resource "aws_route" "public_default" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

# アプリ用は AZ ごとに分け、同じ AZ の NAT へ向ける
resource "aws_route_table" "app" {
  for_each = local.app_subnets

  vpc_id = aws_vpc.this.id

  tags = { Name = "rtb-app-${local.az_suffix[each.key]}" }
}

resource "aws_route" "app_default" {
  for_each = local.app_subnets

  route_table_id         = aws_route_table.app[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[local.az_suffix[each.key]].id
}

# DB 用は local ルートのみ
resource "aws_route_table" "db" {
  vpc_id = aws_vpc.this.id

  tags = { Name = "rtb-db" }
}

resource "aws_route_table_association" "this" {
  for_each = var.subnets

  subnet_id = aws_subnet.this[each.key].id
  route_table_id = (
    each.value.type == "public" ? aws_route_table.public.id :
    each.value.type == "app" ? aws_route_table.app[each.key].id :
    aws_route_table.db.id
  )
}

data "aws_iam_policy_document" "s3_endpoint" {
  statement {
    sid       = "ProductImageObjects"
    actions   = ["s3:GetObject", "s3:PutObject"]
    resources = ["arn:aws:s3:::${var.s3_image_bucket}/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }

  statement {
    sid       = "ProductImageList"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${var.s3_image_bucket}"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }

  # ECR のイメージレイヤーは AWS 管理の S3 バケットから取得する。
  # 許可しないと Fargate タスクがイメージを取得できない。
  statement {
    sid       = "EcrImageLayers"
    actions   = ["s3:GetObject"]
    resources = ["arn:aws:s3:::prod-${var.region}-starport-layer-bucket/*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }
  }
}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [for rt in aws_route_table.app : rt.id]
  policy            = data.aws_iam_policy_document.s3_endpoint.json

  tags = { Name = "vpce-s3" }
}
