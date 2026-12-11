#!/usr/bin/env bash
# 제출용 zip 생성: git 이 추적하거나 추적 가능한 파일만 담는다 (.gitignore 대상인 tfvars·tfstate·kubeconfig·.terraform 등은 자동 제외).
# 사용: ./package.sh   → 32224332.zip (압축을 풀면 최상위에 32224332_report.pdf 가 바로 보인다)
set -euo pipefail
cd "$(dirname "$0")"
NAME="32224332"
stage=$(mktemp -d)
dest="$stage/$NAME"; mkdir -p "$dest"

# git 이 아는 파일 중 실제로 존재하는 것만 복사한다 (삭제했지만 아직 커밋하지 않은 파일 제외)
copy_listed() {
  local src=$1 to=$2
  (cd "$src" && git ls-files -co --exclude-standard -z | while IFS= read -r -d '' file; do
    [ -e "$file" ] && [ "$file" != package.sh ] && printf '%s\0' "$file"
  done | rsync -a --from0 --files-from=- . "$to/")
}

copy_listed . "$dest"
# docs/ 는 공개 저장소에서 제외(.gitignore)했지만 제출물에는 넣는다
rsync -a --exclude "REPORT.html" --exclude "report-template.docx" --exclude '~$*' --exclude "REPORT.pdf" docs/ "$dest/docs/"
mkdir -p "$dest/app/erp" && copy_listed app/erp "$dest/app/erp"
# 최종 보고서 PDF 는 최상위에 둔다: 저장소 루트에 Word 에서 내보낸 PDF 가 있으면 그것을, 없으면 docs/REPORT.pdf 를 쓴다
# zip 안의 파일 이름은 영문으로 둔다 (맥에서 만든 한글 이름은 윈도우에서 자모가 풀려 보인다)
rm -f "$dest"/*.pdf
report=$(find . -maxdepth 1 -name '*.pdf' | head -1)
cp "${report:-docs/REPORT.pdf}" "$dest/${NAME}_report.pdf"
for f in "$dest"/docs/*.docx; do [ -e "$f" ] && mv "$f" "$dest/docs/${NAME}_report.docx"; done

forbidden=$(cd "$dest" && find . \( -name '*.tfstate*' -o -name 'terraform.tfvars' -o -name 'kubeconfig*' -o -name '.env' -o -name '*.pem' -o -name 'plan.json' -o -name '.terraform' -o -name 'node_modules' -o -name '*-raw.json.gz' \) | head)
[ -z "$forbidden" ] || { echo "forbidden files in package:"; echo "$forbidden"; exit 1; }
gitleaks detect --source "$dest" --no-git --redact >/dev/null 2>&1 || { echo "gitleaks found secrets in package"; exit 1; }

rm -f "$NAME.zip"
(cd "$dest" && zip -qr -X "$OLDPWD/$NAME.zip" .)
echo "created $NAME.zip: $(du -h "$NAME.zip" | cut -f1), $(unzip -l "$NAME.zip" | tail -1 | awk '{print $2}') files"
