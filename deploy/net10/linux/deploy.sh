#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 4 || $# -gt 6 ]]; then
  printf 'Usage: %s <profile> <account-id> <region> <artifact.tar.gz> [classic-stack] [linux-stack]\n' "$0" >&2
  exit 2
fi
export AWS_PAGER=
aws_cli=(aws --profile "$1" --region "$3")
artifact=$4
classic=${5:-bookstore-classic}
stack=${6:-bookstore-net10-linux}
artifact_stack="$stack-artifacts"
directory=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
actual=$("${aws_cli[@]}" sts get-caller-identity --query Account --output text)
[[ "$actual" == "$2" ]] || { printf 'Expected AWS account %s, got %s\n' "$2" "$actual" >&2; exit 1; }

classic_resource() {
  "${aws_cli[@]}" cloudformation describe-stack-resource --stack-name "$classic" \
    --logical-resource-id "$1" --query StackResourceDetail.PhysicalResourceId --output text
}

instance=$(classic_resource WindowsHost)
subnet=$(classic_resource ApplicationSubnet)
vpc=$(classic_resource Vpc)
group=$(classic_resource HostSecurityGroup)
role=$(classic_resource HostRole)
sql_ip=$("${aws_cli[@]}" ec2 describe-instances --instance-ids "$instance" \
  --query 'Reservations[0].Instances[0].PrivateIpAddress' --output text)
checksum=$(python3 -c 'import hashlib,sys; print(hashlib.file_digest(open(sys.argv[1], "rb"), "sha256").hexdigest())' "$artifact")
template=$(mktemp)
trap 'rm -f "$template"' EXIT
python3 "$directory/render-template.py" > "$template"

"${aws_cli[@]}" cloudformation deploy --stack-name "$artifact_stack" \
  --template-file "$directory/../artifact-bucket.yaml" --no-fail-on-empty-changeset
bucket=$("${aws_cli[@]}" cloudformation describe-stacks --stack-name "$artifact_stack" \
  --query "Stacks[0].Outputs[?OutputKey=='ArtifactBucket'].OutputValue | [0]" --output text)
"${aws_cli[@]}" s3 cp "$artifact" "s3://$bucket/net10-linux/$checksum.tar.gz" --only-show-errors

"${aws_cli[@]}" cloudformation deploy --stack-name "$stack" \
  --template-file "$template" --capabilities CAPABILITY_IAM --no-fail-on-empty-changeset \
  --parameter-overrides "VpcId=$vpc" "SubnetId=$subnet" "SqlInstanceId=$instance" \
    "SqlSecurityGroupId=$group" "SqlHostRole=$role" "SqlPrivateIp=$sql_ip" \
    "ArtifactBucket=$bucket" "ArtifactSha256=$checksum" \
  --tags Project=bookstore-classic Environment=demo
"${aws_cli[@]}" cloudformation describe-stacks --stack-name "$stack" \
  --query 'Stacks[0].Outputs[].[OutputKey,OutputValue]' --output table
