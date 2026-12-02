# D2house 인프라 — provider 설정
# 자격증명은 코드에 적지 않는다. terraform.tfvars(.gitignore 대상) 또는 TF_VAR_* 환경변수로 받는다.
terraform {
  required_version = ">= 1.5"

  required_providers {
    cloudstack = {
      source  = "cloudstack/cloudstack"
      version = "~> 0.5.0" # 수업 기준 버전 고정. 0.6 이상 사용 금지
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "cloudstack" {
  api_url    = var.api_url
  api_key    = var.api_key
  secret_key = var.secret_key
}
