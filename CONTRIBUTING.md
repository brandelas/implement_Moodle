# Como contribuir

Guia curto para propor mudanças neste repositório (Moodle 4.x em Docker local + infraestrutura AWS com Terraform).

## Fluxo de trabalho: branch → PR → revisão

1. Atualize a `main` local: `git switch main && git pull --ff-only`.
2. Crie uma branch com prefixo do tipo da mudança, por exemplo `feat/compute-user-data`, `fix/ci-docker-lint` ou `docs/chaos-experiment`.
3. Faça commits pequenos seguindo [Conventional Commits](#conventional-commits).
4. Rode as [validações locais](#testes-e-validações) antes do push.
5. Abra um Pull Request para a `main` e preencha o template (`.github/pull_request_template.md`).
6. Os revisores são atribuídos automaticamente pelo `.github/CODEOWNERS`. O PR só é integrado depois da revisão e com os workflows do GitHub Actions verdes.

> Nunca versione `docker/.env`, `terraform/*.tfvars` ou `*.tfstate`. Use `docker/.env.example` e `terraform/terraform.tfvars.example` como modelo.

## Conventional Commits

Formato: `tipo(escopo opcional): descrição curta no imperativo/presente`

| Tipo | Quando usar | Exemplo real do histórico |
|---|---|---|
| `feat` | Nova funcionalidade | `feat(compute): implementa EC2 t3.micro, user_data e compose de producao` |
| `fix` | Correção de bug | `fix(ci): remove hashFiles invalido do if do job terraform-validate` |
| `docs` | Só documentação | `docs(architecture): adiciona documentacao da arquitetura Moodle AWS` |
| `ci` | Workflows do GitHub Actions | `ci: permite executar terraform-validate manualmente` |
| `chore` | Manutenção sem mudar comportamento | `chore: ajusta gitignore, normaliza fim de linha e remove deadline do hypothesis` |
| `refactor` | Reorganização de código sem mudar comportamento | `refactor(networking): extrai CIDRs para variaveis` *(exemplo ilustrativo)* |
| `test` | Criação ou ajuste de testes | `test: cobre padroes obrigatorios do gitignore` *(exemplo ilustrativo)* |

Escopos usados no projeto: `terraform`, `networking`, `compute`, `database`, `docker`, `ci`, `kiro`, `evidencias`, `architecture`.

## Testes e validações

Rode a partir da raiz do repositório:

```bash
# Testes de propriedade (pytest + hypothesis) — não precisam de AWS
pip install pytest hypothesis pyyaml
cd tests && python -m pytest -q && cd ..

# Terraform: formatação e validação (sem backend remoto)
cd terraform
terraform fmt -check -recursive
terraform init -backend=false
terraform validate
cd ..

# Docker Compose: valida a sintaxe (precisa de docker/.env criado a partir do .env.example)
docker compose -f docker/docker-compose.yml config -q

# Health check do ambiente local (com o ambiente no ar)
bash scripts/health-check.sh http://localhost:8080
```

Os mesmos checks rodam no GitHub Actions (`terraform-validate.yml`, `docker-lint.yml`, `terraform-plan.yml`).
