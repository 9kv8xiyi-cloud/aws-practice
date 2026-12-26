variable "project" {
  type = string
}

variable "env" {
  type = string
}

variable "region" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "subnets" {
  description = "サブネット名 => {az, cidr, type}"
  type = map(object({
    az   = string
    cidr = string
    type = string
  }))
}

variable "s3_image_bucket" {
  description = "S3 ゲートウェイエンドポイントで許可する商品画像バケット名"
  type        = string
}
