#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 4 || $# -gt 6 ]]; then
  printf 'Usage: %s <aws-profile> <account-id> <region> <artifact-zip> [classic-stack] [net10-stack]\n' "$0" >&2
  exit 2
fi

aws_cli=(aws --profile "$1" --region "$3")
artifact=$4
classic_stack=${5:-bookstore-classic}
net10_stack=${6:-bookstore-net10-app}
artifact_stack="$net10_stack-artifacts"
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
actual_account=$("${aws_cli[@]}" sts get-caller-identity --query Account --output text)
[[ "$actual_account" == "$2" ]] || { printf 'Expected AWS account %s, got %s\n' "$2" "$actual_account" >&2; exit 1; }

output_value() {
  "${aws_cli[@]}" cloudformation describe-stacks --stack-name "$1" \
    --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue | [0]" --output text
}

instance_id=$(output_value "$classic_stack" InstanceId)
role=$("${aws_cli[@]}" cloudformation describe-stack-resource --stack-name "$classic_stack" \
  --logical-resource-id HostRole --query 'StackResourceDetail.PhysicalResourceId' --output text)
[[ "$instance_id" == i-* && -n "$role" && "$role" != None ]]
checksum=$(python3 - "$artifact" <<'PY'
from hashlib import sha256
from pathlib import Path
import sys
print(sha256(Path(sys.argv[1]).read_bytes()).hexdigest())
PY
)

"${aws_cli[@]}" cloudformation deploy --stack-name "$artifact_stack" \
  --template-file "$script_dir/artifact-bucket.yaml" --no-fail-on-empty-changeset \
  --tags Project=bookstore-classic Environment=demo
bucket=$(output_value "$artifact_stack" ArtifactBucket)
"${aws_cli[@]}" s3 cp "$artifact" "s3://$bucket/net10/$checksum.bundle" --only-show-errors

"${aws_cli[@]}" cloudformation deploy --stack-name "$net10_stack" \
  --template-file "$script_dir/bookstore-net10.yaml" --capabilities CAPABILITY_IAM \
  --parameter-overrides "InstanceId=$instance_id" "ClassicHostRole=$role" \
    "ArtifactBucket=$bucket" "ArtifactSha256=$checksum" --no-fail-on-empty-changeset \
  --tags Project=bookstore-classic Environment=demo

association_id=$(output_value "$net10_stack" AssociationId)
printf 'Waiting for the .NET 10 installation on %s (association %s).\n' "$instance_id" "$association_id"
deadline=$((SECONDS + 3900))
while (( SECONDS < deadline )); do
  execution_id=$("${aws_cli[@]}" ssm describe-association-executions --association-id "$association_id" \
    --query 'sort_by(AssociationExecutions, &CreatedTime)[-1].ExecutionId' --output text)
  if [[ -n "$execution_id" && "$execution_id" != None ]]; then
    status=$("${aws_cli[@]}" ssm describe-association-execution-targets \
      --association-id "$association_id" --execution-id "$execution_id" \
      --query "AssociationExecutionTargets[?ResourceId=='$instance_id'].Status | [0]" --output text)
    case "$status" in
      Success) printf 'Both sites served the seeded SQL Server catalog.\n'; exit 0 ;;
      Failed|TimedOut|Cancelled|Canceled)
        printf 'Install status: %s. Inspect association %s execution %s.\n' "$status" "$association_id" "$execution_id" >&2
        exit 1 ;;
    esac
  fi
  sleep 15
done
printf 'Timed out waiting for association %s.\n' "$association_id" >&2
exit 1
