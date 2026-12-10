# Terraform — Moodle na AWS

Configuração raiz que integra os módulos `networking`, `database` e `compute`
para provisionar o Moodle no AWS Academy Learner Lab (`us-east-1`).

## Pré-requisitos

- Terraform >= 1.5 e provider `hashicorp/aws` ~> 5.0
- AWS CLI 2.x com as credenciais temporárias do Learner Lab
  (`aws_access_key_id`, `aws_secret_access_key` e `aws_session_token`)
- Par de chaves SSH local (somente a chave pública vai para o Terraform)

## Variáveis

Copie o exemplo e preencha os valores. O `terraform.tfvars` é ignorado pelo Git
e nunca deve ser commitado.

```powershell
Copy-Item terraform\terraform.tfvars.example terraform\terraform.tfvars
```

Variáveis obrigatórias (sem valor padrão):

| Variável | Descrição |
|---|---|
| `ssh_allowed_cidr` | Seu IP público no formato `X.X.X.X/32` |
| `ec2_public_key` | Conteúdo da chave pública OpenSSH |
| `db_username` | Usuário master do RDS |
| `db_password` | Senha master do RDS |
| `moodle_admin_password` | Senha do administrador do Moodle |

As credenciais são `sensitive` e não aparecem no plan, mas ficam gravadas no
`terraform.tfstate`, que também é ignorado pelo Git.

## Validação e plano

Execute a partir da raiz do repositório:

```powershell
terraform -chdir=terraform init
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform validate
terraform -chdir=terraform plan
```

No GitHub Actions, o workflow `terraform-plan.yml` executa `init`, `validate` e
`plan` em cada Pull Request que altera `terraform/**` e publica o plano como
comentário na PR.

## Outputs

| Output | Descrição |
|---|---|
| `vpc_id` | ID da VPC criada |
| `ec2_public_dns` | DNS público da EC2 que hospeda o Moodle |
| `ec2_public_ip` | IP público da EC2 |
| `rds_endpoint` | Endpoint do RDS (`host:porta`), acessível só de dentro da VPC |
| `moodle_url` | URL pública do Moodle (`http://<ec2_public_dns>`) |

```powershell
terraform -chdir=terraform output moodle_url
```

## Aviso de custo

`terraform apply` cria recursos reais na AWS (EC2, RDS, IPv4 público) que
consomem créditos do Learner Lab. A estimativa mensal está em
[`docs/architecture-design.md`](../docs/architecture-design.md#custo-estimado).
Ao terminar os testes, remova a infraestrutura com
`terraform -chdir=terraform destroy`.
