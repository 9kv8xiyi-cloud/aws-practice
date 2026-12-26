# Terraform 対応表と解説

## 0. 作成範囲と前提

- 実装したのは `network`（VPC・サブネット・IGW・NAT GW・EIP・ルートテーブル・S3 ゲートウェイエンドポイント）と `security`（セキュリティグループ）です。
- 指示の「C-1 の表」は添付資料に無いため、**パラメータシート §5** の SG 表を正としました。セキュリティ設計書 §2 の表は不備があります（`設計不備一覧.md` No.3）。
- VPC エンドポイントは、資料で確定している S3 ゲートウェイ型のみです。インターフェース型は未決（U-12）のため作っていません。
- `security` は指示どおり VPC ID とサブネット ID を入力にしています。SG は VPC 単位のため、サブネット ID は現状参照していません。
- 仮の値は2つです。`app_port = 8080`（資料の例示値）と `s3_image_bucket`（資料に名称なし）。適用前に置き換えてください。

```
terraform/
├── .gitignore
├── envs/prod/        main.tf / variables.tf / terraform.tfvars.example
└── modules/
    ├── network/      main.tf / variables.tf / outputs.tf / versions.tf
    └── security/     main.tf / variables.tf / outputs.tf / versions.tf
```

## 1. パラメータシートと Terraform 変数の対応表

### 1.1 実装済み

| § | パラメータシートの項目 | 変数（envs/prod） | 値 | 使用箇所 |
|---|---|---|---|---|
| 冒頭 | 対象リージョン | `region` | `ap-northeast-1` | provider、network |
| 冒頭 | AZ | `azs` | `ap-northeast-1a`, `ap-northeast-1c` | 入力チェック |
| 1 | VPC IPv4 CIDR | `vpc_cidr` | `10.20.0.0/16` | `aws_vpc.this` |
| 2 | サブネット名・AZ・CIDR・種別 | `subnets`（map） | 6件 | `aws_subnet.this` |
| 3 | ルートテーブル・関連付け | `subnets` の `type` から導出 | `rtb-public`, `rtb-app-a/c`, `rtb-db` | `aws_route_table*`, `aws_route*` |
| 4 | NAT Gateway・Elastic IP | `subnets` の public から導出（AZ ごとに1台） | `nat-a/c`, `eip-nat-a/c` | `aws_nat_gateway`, `aws_eip`（`prevent_destroy`） |
| 5 | アプリのポート | `app_port` | `8080`（仮・U-07） | SG ルール |
| 5 | DB のポート | `db_port` | `3306` | SG ルール |
| 5 | `sg-app` の 443 送信先 | `app_https_egress_cidrs` | `0.0.0.0/0`（暫定） | SG ルール |
| 10 | 商品画像の S3 バケット | `s3_image_bucket` | 仮の名称 | エンドポイントポリシー |
| — | 共通タグ | `project` / `env` | `ec` / `prod` | `default_tags` |

- パラメータシート §16 の案 `nat_eips` は変数にせず、public サブネットから導出しました。二重管理を避けるためです。
- `sg-alb` の 443・80 の許可元 `0.0.0.0/0` は公開サイトの固定仕様のため、`security` モジュール内に記述しています（基本設計書 §3.5 #3、#4）。
- SG 名は AWS の制約で `sg-` から始められないため、実名は `ec-prod-alb` 等、Name タグを `sg-alb` 等にしています。
- 共通タグは、タグに対応するリソースすべてに付きます。ルートやルートテーブル関連付けは、AWS 側にタグの仕組みがありません。

### 1.2 未実装（network / security の対象外）

`terraform.tfvars.example` には、値が決まっているものをコメントとして記載しています。

| § | 項目 | 変数名（案） | 値 |
|---|---|---|---|
| 6 | 管理画面の許可元 | `admin_allowed_cidrs` | `["203.0.113.0/28"]` |
| 6 | TLS ポリシー・管理画面の条件 | `ssl_policy` / `admin_path` | 例示のみ / 【要決定】 |
| 7 | タスク CPU・メモリ | `ecs_task_cpu` / `ecs_task_memory` | `2048` / `6144` |
| 7 | 最小・最大タスク数 | `ecs_min_tasks` / `ecs_max_tasks` | `2` / `14` |
| 8 | CPU 目標値 | `ecs_cpu_target` | `60` |
| 8 | セール日のスケジュール | `sale_schedule` | 時刻と台数、セール日は【要確認】 |
| 9 | エンジンバージョン | `rds_engine_version` | 【要決定】 |
| 9 | インスタンスクラス・冗長化 | `rds_instance_class` / `rds_multi_az` | `db.m7g.xlarge` / `true` |
| 9 | バックアップ保持期間・コピー先 | `rds_backup_retention_days` / `dr_region` | 【要決定】/【要確認】 |
| 11 | Lambda 同時実行・再試行回数 | `lambda_max_concurrency` / `sqs_max_receive_count` | `10` / `5`（案） |
| 12 | 監査ログ保持 | `log_retention_audit_days` | `365` |
| 13 | IAM ロール | 変数化せずリソースで定義 | — |
| 14 | 監視の閾値 | `alarm_thresholds` | 初期案（運用設計書 §1） |
| 15 | 予算 | `monthly_budget_usd` | `2000` |

