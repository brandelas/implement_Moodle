## Descrição

<!-- O que este PR faz e por quê? Cite a issue/spec relacionada, se houver. -->

## Tipo de mudança

- [ ] Bug fix (`fix`)
- [ ] Nova feature (`feat`)
- [ ] Breaking change
- [ ] Infraestrutura — Terraform / Docker
- [ ] CI/CD — GitHub Actions (`ci`)
- [ ] Documentação (`docs`)
- [ ] Testes (`test`)

## Checklist

- [ ] Título do PR e commits seguem Conventional Commits (ver `CONTRIBUTING.md`)
- [ ] `terraform fmt -check -recursive` sem diferenças (pasta `terraform/`)
- [ ] `terraform validate` → `Success!` (pasta `terraform/`)
- [ ] `python -m pytest -q` passa (pasta `tests/`)
- [ ] `docker compose -f docker/docker-compose.yml config -q` sem erros
- [ ] Nenhum segredo, `.env`, `*.tfvars` ou `*.tfstate` no diff
- [ ] Documentação (README / `docs/`) atualizada, se necessário
- [ ] Revisei meu próprio código

## Como testar

```bash
# Instruções para o reviewer reproduzir a mudança
```

## Evidências

<!-- Prints, trechos de log ou links para execuções do Actions.
     Confira se nenhum print mostra senhas, tokens ou o conteúdo do .env / terraform.tfvars. -->
