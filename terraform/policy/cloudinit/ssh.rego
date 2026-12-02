package main

import rego.v1

# P4: SSH 비밀번호 로그인 금지. cloud-init 템플릿(YAML)에 적용한다.
deny contains msg if {
	input.ssh_pwauth != false
	msg := "P4 ssh: ssh_pwauth 는 false 여야 한다 (비밀번호 로그인 금지)"
}

deny contains msg if {
	input.disable_root != true
	msg := "P4 ssh: disable_root 는 true 여야 한다"
}

deny contains msg if {
	input.password
	msg := "P4 ssh: cloud-init 에 계정 비밀번호(password:)를 두지 않는다"
}

deny contains msg if {
	some u in input.users
	u.lock_passwd != true
	msg := sprintf("P4 ssh: 사용자 %q 의 lock_passwd 는 true 여야 한다", [u.name])
}

deny contains msg if {
	some u in input.users
	count(object.get(u, "ssh_authorized_keys", [])) == 0
	msg := sprintf("P4 ssh: 사용자 %q 에 ssh_authorized_keys 가 없다", [u.name])
}
