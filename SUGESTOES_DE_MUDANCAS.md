# Sugestões de mudanças nos docs do projeto SRS

Data: 2026-11-21. Base: tudo o que levantamos sobre a Azure for Students (crédito, preços, tamanhos liberados) e o que o `CLAUDE.md` e o `README.md` dizem hoje.

Nada aqui foi aplicado. Cada bloco mostra **onde** mudar (número da linha do `CLAUDE.md` que você me enviou), o **antes** e o **depois**. Os números de linha podem ter se movido se você editou o arquivo.

Resumo do que mudou na realidade:

| Fato | Valor |
|---|---|
| Crédito Azure for Students | **R$ 548** (~US$ 100), validade 12 meses (até **16/11/2027**), cobrança em reais |
| VM escolhida | **`Standard_B2pts_v2`** em `westus2` (Arm64, 2 vCPUs, **1 GB**), ~**R$ 33 por mês** (VM) |
| Disco + IP público | ~R$ 32 por mês (estimativa, confirmar), cobrados mesmo com a VM desligada |
| Duração do crédito | ~8 meses com a VM ligada 24/7; perto de 12 meses com ~300 h por mês |
| Antes (no doc) | `B2pls_v2` (4 GB, ~R$ 132 por mês): só dura ~3 meses, não cabe |
| Banco | Neon (fora da VM), então 1 GB de RAM basta |

---

## A. `CLAUDE.md`

### A1. Linha 25: hospedagem

**Antes**
```
- Hospedagem: **Azure for Students** (plano B escolhido), VM Arm64 provisionada com Terraform em `infra/`. Plano de execução em `docs/PROXIMOS_PASSOS.md`.
```
**Depois**
```
- Hospedagem: **Azure for Students**, VM `Standard_B2pts_v2` (Arm64, 1 GB) em `westus2`, provisionada com Terraform em `infra/`. O crédito (~R$ 548, validade até 16/11/2027) é consumido, não é grátis: ligada 24/7 dura ~8 meses. Plano de saída: Google Cloud e2-micro (x86, grátis). Guia: `infra/GUIA.md`. Plano de execução em `docs/PROXIMOS_PASSOS.md`.
```

### A2. Linha 98: título da seção de custos

**Antes**
```
## 6. Custos (meta: R$ 0, exceto o domínio depois do primeiro ano)
```
**Depois**
```
## 6. Custos (meta: R$ 0 em dinheiro; o servidor consome o crédito da Azure)
```

### A3. Linha 102: linha "Servidor" da tabela

**Antes**
```
| Servidor | Azure for Students (VM `Standard_B2pls_v2`, Arm64, `westus2`) | Crédito por 12 meses, sem cartão. Anotar a data de fim do crédito. Alternativa: Oracle Always Free (VM ARM, capacidade instável). |
```
**Depois**
```
| Servidor | Azure for Students (VM `Standard_B2pts_v2`, Arm64, 1 GB, `westus2`) | Crédito de ~R$ 548 (~US$ 100), validade até **16/11/2027**, cobrança em reais. VM ~R$ 33 por mês + disco e IP ~R$ 32 por mês (estimativa): ~R$ 65 por mês, ~8 meses ligada 24/7. Desligar com `az vm deallocate` quando não usar; disco e IP continuam cobrando. Plano de saída: Google Cloud e2-micro (grátis, x86). A Oracle Always Free não está disponível para quem não tem CNPJ (o cadastro exige empresa). |
```

### A4. Linha 103: Neon (região e plano B)

**Antes (trecho final)**
```
Plano B: Postgres em Docker na própria VM, com `pg_dump` diário para fora dela. |
```
**Depois**
```
Criar o projeto na região **mais próxima da VM** (EUA, perto de Oregon; confirmar as regiões disponíveis), porque a latência VM↔banco pesa mais que a latência até o usuário. Plano B: Postgres em Docker na própria VM **exige um tamanho maior** (`B2pls_v2`, 4 GB, ~R$ 132 por mês), o que gasta o crédito em ~3 meses; avaliar outro Postgres gratuito antes. |
```

### A5. Seção 6: regras de crédito (acrescentar após a linha 109)

**Depois de** `Regras: nunca ligar cartão...` **acrescentar**
```
- Acompanhar o saldo do crédito em Cost Management → Credits e o gasto em Cost analysis. Criar um alerta de orçamento (em torno de R$ 70 por mês), se a assinatura Student permitir Budgets.
- Marcar no calendário: aviso 30 dias antes de o crédito acabar, para migrar (ver `docs/adr/`).
```

### A6. Seção 4 (arquitetura): árvore do workspace

**Acrescentar** na árvore (depois de `docs/adr/`):
```
infra/                     # Terraform da Azure e GUIA.md (fora do workspace Cargo)
```

### A7. Seção 9 (segurança): itens de infraestrutura

**Acrescentar**
```
- Infra: SSH só com chave (sem senha) e liberado no NSG apenas para o IP do dono; 80/443 abertos; todo o resto fechado. `ufw` ligado na VM.
- Nunca versionar `*.tfstate*`, `*.tfvars` com segredos nem `*.pem` (já no `.gitignore` de `infra/`). O `subscription_id` não é segredo, mas não vale divulgar sem necessidade.
- Antes de qualquer `terraform apply`, ler o `plan` completo; atenção a `destroy` e `forces replacement`.
```

### A8. Seção 10, item 0 (linhas 172, 176, 177 e 179): detalhamento

**Passo 1 (linha 172), antes**
```
1. Provisionar a VM Arm64 na Azure com Terraform (`infra/`), com alarme de orçamento.
```
**Depois**
```
1. Provisionar com Terraform (`infra/`): resource group, rede, IP público estático, NSG (SSH só do IP do dono; 80/443 abertos), VM `Standard_B2pts_v2` com Ubuntu 24.04 arm64, e alerta de orçamento (se Budgets funcionar na assinatura Student).
```

**Passo 5 (linha 176), antes**
```
5. Workflow do CI: `fmt`, `clippy`, `test`, `audit`; e build da imagem `linux/arm64` publicada no ghcr.io.
```
**Depois**
```
5. Workflow do CI: `fmt`, `clippy`, `test`, `audit`; e build da imagem **multi-arch (`linux/arm64` e `linux/amd64`)** publicada no ghcr.io. A VM usa arm64, e a migração futura para a e2-micro do Google (x86) já fica pronta.
```

**Passo 6 (linha 177), antes**
```
6. Na VM: instalar Docker e Caddy (via cloud-init), com as portas 80 e 443 liberadas no NSG (e no `ufw`, se ele for ligado).
```
**Depois**
```
6. Na VM (via cloud-init): criar um **swap de 1–2 GB** (a VM tem 1 GB de RAM), ligar o `ufw`, ativar atualizações automáticas de segurança, instalar Docker e Caddy; portas 80 e 443 liberadas no NSG e no `ufw`.
```

**Passo 8 (linha 179), antes**
```
8. Deploy automático: após o CI passar na `main`, o workflow entra na VM por SSH (chave em *GitHub Actions secrets*), baixa a imagem nova e reinicia o contêiner, **mantendo a tag anterior** para rollback.
```
**Depois**
```
8. Deploy automático por **pull**: após o CI passar na `main`, ele publica a imagem no ghcr.io; a VM busca a imagem nova (timer do systemd ou Watchtower) e reinicia o contêiner, **mantendo a tag anterior** para rollback. Assim o NSG não precisa liberar SSH para o GitHub Actions (que não tem IP fixo).
```

### A9. Seção 12 (como o Claude deve trabalhar): regras de Terraform

**Acrescentar**
```
- **Terraform:** nunca rodar `terraform apply` nem `terraform destroy` sem eu pedir. Mostrar o `plan` e explicar o que ele cria, altera ou destrói. Uma coisa de cada vez (rede, depois VM, depois o resto). Explicar cada bloco novo, porque o objetivo é aprender. Informar o custo mensal estimado em reais de qualquer recurso novo. Não mexer em `infra/` sem avisar, e nunca commitar o estado (`*.tfstate*`).
```

### A10. Nova seção: performance sem truques (acrescentar depois da seção 5 ou na 11)

```
## Performance (bem feito, sem truques)

Meta: um app que performa bem com práticas de produção, sem trocar manutenção por pontos de benchmark.

Fazer:
- Pool de conexões dimensionado para a VM (poucas conexões; o Neon limita conexões), statements preparados (o SQLx já faz), índices certos e conferidos com `EXPLAIN`.
- Servir direto pelo Axum atrás do Caddy; sem camadas de middleware desnecessárias.
- Imagem Docker enxuta; o app deve caber com folga em 1 GB (a VM também roda Docker, Caddy e o sistema).
- **Medir antes de otimizar:** testes de carga com k6 e metas de p95/p99 documentadas; registrar o resultado em um ADR.
- Batching de escrita só se a medição apontar gargalo.

Não fazer:
- Parser HTTP ou JSON próprio, `io_uring`, `unsafe` para ganhar velocidade.
- Afrouxar durabilidade (por exemplo, fsync desligado) para ganhar velocidade.
```

### A11. Seção 13 (linhas 224–227): build para ARM

**Acrescentar uma linha ao final da lista**
```
Independente da opção escolhida, o CI deve publicar **imagem multi-arch** (`linux/amd64` e `linux/arm64`), para poder migrar para uma VM x86 (Google Cloud e2-micro) sem refazer o build.
```

### A12. Seção 14 (comandos): Terraform

**Acrescentar**
```
infra:      cd infra && terraform fmt && terraform validate && terraform plan
infra apply: terraform apply        # só com o plan revisado
vm off:     az vm deallocate -g <grupo> -n <vm>   # para a cobrança da VM (disco e IP continuam)
vm on:      az vm start -g <grupo> -n <vm>
```

### A13. Seção 15: decisões em aberto

**Antes (linha 254)**
```
- Deploy: pull na VM (timer/Watchtower) ou push por SSH? O NSG só libera SSH para o IP do dono.
```
**Depois**
```
- Deploy: **pull** na VM (timer ou Watchtower) está recomendado, porque o NSG só libera SSH para o IP do dono e o GitHub Actions não tem IP fixo. Confirmar.
- Região do Neon: perto da VM (EUA, perto de Oregon). Confirmar as regiões disponíveis.
- Para onde migrar quando o crédito da Azure acabar (Google Cloud e2-micro é o candidato; a e2-micro é x86 e tem 1 GB).
```

**Antes (linha 257)**
```
- Build ARM: runner arm64 do GitHub (se gratuito) ou `cargo-zigbuild`?
```
**Depois**
```
- Build multi-arch: runner arm64 do GitHub (se gratuito) para o arm64 e build normal para o amd64, ou `cargo-zigbuild` para os dois?
```

---

## B. `README.md`

### B1. Seção "Stack"

**Antes**
```
Infra na Azure provisionada com Terraform, Docker arm64, Caddy com HTTPS e CI/CD no GitHub Actions.
```
**Depois**
```
Infra na Azure provisionada com Terraform (VM Arm64 de 1 GB), Docker (imagem multi-arch arm64/amd64), Caddy com HTTPS e CI/CD no GitHub Actions.
```

### B2. Seção "Estrutura"

**Antes**
```
infra/          Terraform da Azure (ver infra/GUIA.md)
docs/           plano de próximos passos (ADRs entram em docs/adr/)
```
**Depois**
```
infra/          Terraform da Azure (ver infra/GUIA.md)
docs/           plano de próximos passos, guia de conceitos de cloud e Terraform
                (CLOUD_TERRAFORM_GUIDE.md); ADRs entram em docs/adr/
```

---

## C. `docs/PROXIMOS_PASSOS.md` (não vi o arquivo; itens para conferir)

- O item 0 usa a VM `B2pts_v2` e o orçamento atualizado.
- Há uma data de aviso (30 dias antes de 16/11/2027, ou antes, se o crédito acabar antes) para o plano de migração.
- O deploy por pull e o CI multi-arch estão descritos.
- A tarefa "confirmar a região do Neon" aparece antes de criar o banco (item 1).

---

## D. ADRs sugeridos (`docs/adr/`, um parágrafo cada)

1. **Hospedagem e orçamento:** Azure for Students, `B2pts_v2`, crédito de ~R$ 548, desligar com deallocate quando possível, plano de saída para o Google Cloud e2-micro.
2. **Deploy por pull:** por que a VM busca a imagem em vez de receber SSH do GitHub Actions (NSG com SSH só do IP do dono).
3. **Região:** VM em `westus2` e Neon em região próxima; o que foi medido (latência VM↔banco e usuário↔VM).
4. **Imagem multi-arch:** arm64 para a VM atual e amd64 para a migração e para o desenvolvimento local.
5. **Performance sem truques:** metas de p95/p99, resultado do teste de carga com k6 e o que ficou de fora de propósito.

---

## E. Pontos que ainda dependem de confirmação

- Valor exato do crédito (a tela mostrava R$ 538; você disse R$ 548) em Cost Management + Billing → Credits.
- Custo real de disco e IP em reais (estimei ~R$ 32 por mês; dá para confirmar com a API de preços).
- Se Budgets funciona em assinatura Student.
- Regiões do Neon Free disponíveis.
- Se o runner arm64 do GitHub Actions é gratuito para o seu repositório público.
