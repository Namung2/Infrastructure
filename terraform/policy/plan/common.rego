package main

import rego.v1

# 학번. 모든 VM 이름은 "-<학번>" 으로 끝나야 한다.
student_id := "32224332"

# 허용 오퍼링 (학생 쿼터 안에서만). Large 이상 금지.
allowed_offerings := {"Small", "Medium"}

# 쿼터 6 vCPU / 12GB 기준 최대 VM 수 (Medium 1 + Small 4)
max_instances := 5

# 삭제가 아닌 모든 cloudstack_instance 변경
instances contains rc if {
	some rc in input.resource_changes
	rc.type == "cloudstack_instance"
	not rc.change.actions == ["delete"]
}
