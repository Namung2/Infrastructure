# ---- Solid Cloud (CloudStack) 접속 ----
variable "api_url" {
  description = "CloudStack API 엔드포인트"
  type        = string
  default     = "https://dku.kloud.zone/client/api"
}

variable "api_key" {
  description = "CloudStack API Key (콘솔 프로필 > 사용자 상세 > API 키)"
  type        = string
  sensitive   = true
}

variable "secret_key" {
  description = "CloudStack Secret Key"
  type        = string
  sensitive   = true
}

variable "shared_network_id" {
  description = "VM을 붙일 Shared Network의 ID(UUID). 이 provider에는 네트워크 이름 조회 data source가 없어 변수로 받는다"
  type        = string

  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.shared_network_id))
    error_message = "shared_network_id 는 UUID 형식(36자)이어야 한다."
  }
}

variable "zone_name" {
  description = "CloudStack Zone 이름"
  type        = string
  default     = "DKU"
}

variable "template_name_regex" {
  description = "VM 템플릿 이름 정규식. 앵커(^$)를 넣어 비슷한 이름이 걸리지 않게 한다"
  type        = string
  default     = "^Ubuntu_24.04$"
}

# ---- 이름 규칙 / 접근 ----
variable "name_suffix" {
  description = "모든 VM 이름의 접미사(학번). Conftest 정책이 검사한다"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{8}$", var.name_suffix))
    error_message = "name_suffix 는 8자리 학번이어야 한다."
  }
}

variable "cluster_name" {
  description = "클러스터 식별자. VM 이름 접두사와 k3s 노드 레이블에 쓴다"
  type        = string
  default     = "d2house"
}

variable "ssh_public_key" {
  description = "ubuntu 계정에 등록할 SSH 공개키 한 줄. 비밀번호 로그인은 cloud-init에서 비활성화한다"
  type        = string

  validation {
    condition     = can(regex("^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp256) AAAA", var.ssh_public_key))
    error_message = "ssh_public_key 는 'ssh-ed25519 AAAA...' 형식의 공개키 한 줄이어야 한다."
  }
}

# ---- 클러스터 규모 (학생 쿼터 6 vCPU / 12GB) ----
variable "agent_count" {
  description = "k3s 에이전트(워커) 대수. Small(1 vCPU/2GB) 오퍼링. 서버 Medium(2/4) + 에이전트 4대 = 쿼터 한도"
  type        = number
  default     = 4

  validation {
    condition     = var.agent_count >= 1 && var.agent_count <= 4
    error_message = "agent_count 는 1~4 사이여야 한다 (쿼터 6 vCPU / 12GB)."
  }
}

variable "root_disk_size" {
  description = "VM 루트 디스크 크기(GB)"
  type        = number
  default     = 20
}

# ---- k3s ----
variable "k3s_version" {
  description = "k3s 버전 고정값. 최초 배포에서 실측한 버전으로 고정해 재생성 시 같은 버전이 설치되게 한다. 비우면 k3s_channel 의 최신 안정 버전을 설치한다"
  type        = string
  default     = "v1.37.2+k3s1"
}

variable "k3s_channel" {
  description = "k3s 설치 채널 (k3s_version 이 비어 있을 때 사용)"
  type        = string
  default     = "stable"
}

variable "k3s_token_rotation" {
  description = "k3s 조인 토큰 회전 키. 값을 바꾸면(예: 날짜) random_password 가 새 토큰을 만든다. 적용은 config/scripts/rotate-k3s-token.sh (S4 대응)"
  type        = string
  default     = "initial"
}
