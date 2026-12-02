variable "name_suffix" {
  description = "VM 이름 접미사(학번)"
  type        = string
}

variable "cluster_name" {
  description = "클러스터 식별자 (VM 이름 접두사)"
  type        = string
}

variable "network_id" {
  description = "Shared Network ID(UUID)"
  type        = string
}

variable "zone" {
  description = "Zone 이름"
  type        = string
}

variable "template_id" {
  description = "템플릿 ID"
  type        = string
}

variable "offering_id" {
  description = "서비스 오퍼링 ID"
  type        = string
}

variable "root_disk_size" {
  description = "루트 디스크 크기(GB)"
  type        = number
  default     = 20
}

variable "ssh_public_key" {
  description = "ubuntu 계정 SSH 공개키"
  type        = string
}

variable "k3s_token" {
  description = "k3s 클러스터 토큰"
  type        = string
  sensitive   = true
}

variable "k3s_version" {
  description = "k3s 버전 고정값 (비우면 채널 사용)"
  type        = string
  default     = ""
}

variable "k3s_channel" {
  description = "k3s 설치 채널"
  type        = string
  default     = "stable"
}

variable "instance_count" {
  description = "에이전트 대수"
  type        = number
  default     = 4
}

variable "server_ip" {
  description = "조인할 k3s 서버 IP"
  type        = string
}
