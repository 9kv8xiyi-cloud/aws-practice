variable "project" {
  type = string
}

variable "env" {
  type = string
}

variable "vpc_id" {
  description = "network モジュールの出力"
  type        = string
}

variable "subnet_ids" {
  description = "network モジュールの出力。現在の SG 定義では参照しない（SG は VPC 単位）"
  type        = map(string)
}

variable "app_port" {
  type = number
}

variable "db_port" {
  type = number
}

variable "app_https_egress_cidrs" {
  type = set(string)
}
