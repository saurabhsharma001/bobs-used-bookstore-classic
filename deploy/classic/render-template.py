"""Render a CloudFormation template with the versioned installer embedded."""
from hashlib import sha256
from pathlib import Path
from textwrap import indent

root = Path(__file__).resolve().parent
infrastructure = (root / 'infrastructure.yaml').read_text()
installer = (root / 'install.ps1').read_text()
smoke_checks = (root / 'smoke.ps1').read_text().rstrip()
marker = '    # INCLUDE_SMOKE_CHECKS'
if installer.count(marker) != 1:
    raise ValueError('Expected exactly one smoke-check insertion point')
installer = installer.replace(marker, indent(smoke_checks, '    '))
revision = sha256(installer.encode()).hexdigest()[:12]
document = f'InstallDocument{revision}'
resources, outputs = infrastructure.split('\nOutputs:\n')
print(resources)
print(f'''  {document}:
    Type: AWS::SSM::Document
    Properties:
      DocumentType: Command
      DocumentFormat: YAML
      Content:
        schemaVersion: '2.2'
        description: Install and check Classic bookstore on Windows
        parameters:
          installMicrosoftIntermediate:
            type: String
            default: 'false'
            allowedValues: ['false', 'true']
            interpolationType: ENV_VAR
        mainSteps:
          - action: aws:runPowerShellScript
            name: installBookstore
            inputs:
              timeoutSeconds: '5400'
              runCommand:
                - |-''')
print(indent(installer.rstrip(), ' ' * 18))
print(f'''  InstallAssociation:
    Type: AWS::SSM::Association
    Properties:
      Name: !Ref {document}
      Parameters:
        installMicrosoftIntermediate: [!Ref InstallMicrosoftIntermediate]
      Targets:
        - Key: InstanceIds
          Values: [!Ref WindowsHost]
Outputs:
  AssociationId:
    Value: !GetAtt InstallAssociation.AssociationId''')
print(outputs, end='')
