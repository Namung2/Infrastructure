package main

import rego.v1

# P3: VM 총 대수 상한 (학생 쿼터 6 vCPU / 12GB)
deny contains msg if {
	n := count(instances)
	n > max_instances
	msg := sprintf("P3 quota: cloudstack_instance 가 %d 대로 상한 %d 대를 넘는다", [n, max_instances])
}
