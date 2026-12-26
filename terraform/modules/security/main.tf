locals {
  # SG の説明は AWS の制約により ASCII で書く
  security_groups = {
    alb = "Public ALB"
    app = "ECS tasks"
    db  = "RDS for MySQL"
  }

  # パラメータシート §5。peer は相手側の SG、cidr は相手側の CIDR
  ingress_rules = {
    alb_https = { sg = "alb", port = 443, cidr = "0.0.0.0/0", peer = null }
    alb_http  = { sg = "alb", port = 80, cidr = "0.0.0.0/0", peer = null } # HTTPS へのリダイレクト専用
    app_alb   = { sg = "app", port = var.app_port, cidr = null, peer = "alb" }
    db_app    = { sg = "db", port = var.db_port, cidr = null, peer = "app" }
  }

  # sg-db にはアウトバウンドを定義しない
  egress_rules = merge(
    {
      alb_app = { sg = "alb", port = var.app_port, cidr = null, peer = "app" }
      app_db  = { sg = "app", port = var.db_port, cidr = null, peer = "db" }
    },
    {
      for c in var.app_https_egress_cidrs :
      "app_https_${c}" => { sg = "app", port = 443, cidr = c, peer = null }
    }
  )
}

resource "aws_security_group" "this" {
  for_each = local.security_groups

  # SG 名は "sg-" で始められないため、設計上の名称は Name タグに付ける
  name        = "${var.project}-${var.env}-${each.key}"
  description = each.value
  vpc_id      = var.vpc_id

  tags = { Name = "sg-${each.key}" }
}

resource "aws_vpc_security_group_ingress_rule" "this" {
  for_each = local.ingress_rules

  security_group_id            = aws_security_group.this[each.value.sg].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  cidr_ipv4                    = each.value.cidr
  referenced_security_group_id = each.value.peer == null ? null : aws_security_group.this[each.value.peer].id

  tags = { Name = each.key }
}

resource "aws_vpc_security_group_egress_rule" "this" {
  for_each = local.egress_rules

  security_group_id            = aws_security_group.this[each.value.sg].id
  ip_protocol                  = "tcp"
  from_port                    = each.value.port
  to_port                      = each.value.port
  cidr_ipv4                    = each.value.cidr
  referenced_security_group_id = each.value.peer == null ? null : aws_security_group.this[each.value.peer].id

  tags = { Name = each.key }
}
