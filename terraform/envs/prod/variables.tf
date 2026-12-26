variable "project" {
  description = "共通タグ Project の値"
  type        = string
}

variable "env" {
  description = "共通タグ Env の値"
  type        = string
}

variable "region" {
  description = "対象リージョン（パラメータシート冒頭）"
  type        = string
}

variable "azs" {
  description = "利用する AZ（パラメータシート冒頭）"
  type        = list(string)

  validation {
    condition     = length(distinct(var.azs)) == 2
    error_message = "AZ は2つ指定する。3AZ 化は決済代行への事前申請が必要（Q-06）。"
  }
}

variable "vpc_cidr" {
  description = "VPC の IPv4 CIDR（パラメータシート §1）"
  type        = string

  validation {
    condition     = can(cidrnetmask(var.vpc_cidr))
    error_message = "IPv4 の CIDR 形式で指定する。"
  }
}

variable "subnets" {
  description = "サブネット名 => {az, cidr, type}（パラメータシート §2）"
  type = map(object({
    az   = string
    cidr = string
    type = string
  }))

  validation {
    condition     = alltrue([for s in var.subnets : contains(["public", "app", "db"], s.type)])
    error_message = "type は public / app / db のいずれか。"
  }

  validation {
    condition     = alltrue([for s in var.subnets : can(cidrnetmask(s.cidr))])
    error_message = "cidr は IPv4 の CIDR 形式で指定する。"
  }

  validation {
    condition     = alltrue([for s in var.subnets : contains(var.azs, s.az)])
    error_message = "サブネットの az は var.azs に含まれる値にする。"
  }

  validation {
    condition = alltrue([
      for s in var.subnets : contains([for p in var.subnets : p.az if p.type == "public"], s.az)
      if s.type == "app"
    ])
    error_message = "app サブネットがある AZ には、NAT を置く public サブネットが必要。"
  }
}

variable "s3_image_bucket" {
  description = "商品画像バケット名（パラメータシート §10。名称は未定義）"
  type        = string
}

variable "app_port" {
  description = "アプリのポート（パラメータシート §5。【要確認】U-07）"
  type        = number

  validation {
    condition     = var.app_port >= 1 && var.app_port <= 65535
    error_message = "1〜65535 で指定する。"
  }
}

variable "db_port" {
  description = "DB のポート（パラメータシート §5）"
  type        = number

  validation {
    condition     = var.db_port >= 1 && var.db_port <= 65535
    error_message = "1〜65535 で指定する。"
  }
}

variable "app_https_egress_cidrs" {
  description = "アプリからの HTTPS 送信先。決済代行の接続先が確定したら見直す（§5）"
  type        = set(string)

  validation {
    condition     = alltrue([for c in var.app_https_egress_cidrs : can(cidrnetmask(c))])
    error_message = "IPv4 の CIDR 形式で指定する。"
  }
}
