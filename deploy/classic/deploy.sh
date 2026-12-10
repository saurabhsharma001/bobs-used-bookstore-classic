#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 3 || $# -gt 4 ]]; then
  printf 'Usage: %s <aws-profile> <account-id> <region> [stack-name]\n' "$0" >&2
  exit 2
fi

profile=$1
account=$2
region=$3
stack_name=${4:-bookstore-classic}
script_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
aws_cli=(aws --profile "$profile" --region "$region")
actual_account=$("${aws_cli[@]}" sts get-caller-identity --query Account --output text)
if [[ "$actual_account" != "$account" ]]; then
  printf 'Expected AWS account %s, got %s\n' "$account" "$actual_account" >&2
  exit 1
fi

template=$(mktemp)
trap 'rm -f "$template"' EXIT
python3 "$script_dir/render-template.py" > "$template"
"${aws_cli[@]}" cloudformation validate-template --template-body "file://$template" >/dev/null
parameters=("InstallMicrosoftIntermediate=${BOOKSTORE_INSTALL_MS_INTERMEDIATE:-false}")
if [[ -n ${BOOKSTORE_SOURCE_REPOSITORY:-} || -n ${BOOKSTORE_SOURCE_COMMIT:-} ]]; then
  parameters+=("SourceRepository=${BOOKSTORE_SOURCE_REPOSITORY:?set BOOKSTORE_SOURCE_REPOSITORY and BOOKSTORE_SOURCE_COMMIT}")
  parameters+=("SourceCommit=${BOOKSTORE_SOURCE_COMMIT:?set BOOKSTORE_SOURCE_REPOSITORY and BOOKSTORE_SOURCE_COMMIT}")
fi
"${aws_cli[@]}" cloudformation deploy \
  --stack-name "$stack_name" \
  --template-file "$template" \
  --capabilities CAPABILITY_IAM \
  --parameter-overrides "${parameters[@]}" \
  --no-fail-on-empty-changeset \
  --tags Project=bookstore-classic Environment=demo
"${aws_cli[@]}" cloudformation describe-stacks --stack-name "$stack_name" \
  --query 'Stacks[0].Outputs[].[OutputKey,OutputValue]' --output table

output_value() {
  "${aws_cli[@]}" cloudformation describe-stacks --stack-name "$stack_name" \
    --query "Stacks[0].Outputs[?OutputKey=='$1'].OutputValue | [0]" --output text
}

association_id=$(output_value AssociationId)
instance_id=$(output_value InstanceId)
printf 'Waiting for the bookstore install and smoke checks on %s.\n' "$instance_id"
deadline=$((SECONDS + 6000))
while (( SECONDS < deadline )); do
  execution_id=$("${aws_cli[@]}" ssm describe-association-executions --association-id "$association_id" \
    --query 'sort_by(AssociationExecutions, &CreatedTime)[-1].ExecutionId' --output text)
  if [[ "$execution_id" != None && -n "$execution_id" ]]; then
    status=$("${aws_cli[@]}" ssm describe-association-execution-targets \
      --association-id "$association_id" --execution-id "$execution_id" \
      --query "AssociationExecutionTargets[?ResourceId=='$instance_id'].Status | [0]" --output text)
    case "$status" in
      Success)
        printf 'Bookstore install and smoke checks passed.\n'
        exit 0
        ;;
      Failed|TimedOut|Cancelled|Canceled)
        printf 'Install status: %s. Inspect association %s execution %s.\n' "$status" "$association_id" "$execution_id" >&2
        exit 1
        ;;
    esac
  fi
  sleep 15
done
printf 'Timed out waiting for association %s on %s.\n' "$association_id" "$instance_id" >&2
exit 1
