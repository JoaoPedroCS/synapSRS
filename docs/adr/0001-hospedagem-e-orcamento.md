# ADR 0001: Hospedagem e orçamento

- Status: substituído pelo ADR 0004
- Data: 2026-11-21

**Decisão.** O site roda na Azure for Students, numa VM `Standard_B2pts_v2` (Arm64, 2 vCPUs, 1 GB) em `westus2`, provisionada com Terraform em `infra/`. O crédito é de ~R$ 548 (~US$ 100), com validade até 16/11/2027. A VM custa ~R$ 33 por mês e o disco e o IP, ~R$ 32 por mês (estimativa), então o crédito dura ~8 meses com tudo ligado 24/7. **Por quê:** a `B2pls_v2` (4 GB, ~R$ 132 por mês) gastaria o crédito em ~3 meses, e 1 GB basta porque o banco fica fora da VM (Neon). A Oracle Always Free não está disponível sem CNPJ. **Consequências:** a VM é desligada com `az vm deallocate` quando não for usada (disco e IP continuam cobrando); há alerta de orçamento (se Budgets funcionar na assinatura Student) e um aviso no calendário em 17/10/2027. O plano de saída é a Google Cloud e2-micro (x86, 1 GB, grátis), o que exige a imagem multi-arch (ADR 0003).
