# Decisões do projeto (ADRs)

Único lugar com as decisões do projeto e o porquê de cada uma (ADR = *Architecture Decision Record*). Os outros documentos só apontam para cá.

Como usar:
- Decisão nova: acrescentar uma entrada em **Em vigor**, com o próximo número, a data, a decisão, o porquê e as consequências.
- Decisão que muda: mover a antiga para **Histórico**, com uma linha dizendo o que a substituiu. Não apagar.
- Dúvida ainda sem resposta: listar em **Em aberto**, com o item do plano em que precisa ser resolvida.

---

## Em vigor

### ADR-04 — Hospedagem no Google Cloud (28/11/2026)

**Decisão.** VM `e2-micro` (x86_64, 1 GB) em `us-east1`, disco `pd-standard` de 30 GB e IPv4 estático, com Terraform em `infra/`. Só este projeto roda na VM. O CI publica só `linux/amd64`.

**Por quê.** O [free tier](https://docs.cloud.google.com/free/docs/free-cloud-features) cobre a VM e o disco. Só o IPv4 é pago (~US$ 3,65/mês), e cabe no [crédito de US$ 10/mês do Google AI Pro](https://developers.google.com/profile/help/benefits). `us-east1` é a região do free tier mais próxima do Brasil. Com a VM e o PC em x86, o build ARM deixou de ser necessário.

**Alternativas.** Continuar na Azure (crédito acabaria em ~8 meses); `southamerica-east1` (fora do free tier); `e2-small` (passa do crédito); só IPv6 (visitantes sem IPv6 ficariam de fora); imagem multi-arch (CI mais lento).

**Consequências.** 1 GB de RAM e CPU compartilhada. Sem o AI Pro, o IPv4 passa a ser pago. Saída de rede acima de 1 GB/mês é cobrada. O orçamento só alerta, não limita.

### ADR-05 — Stack com frameworks maduros (21/11/2026)

**Decisão.** Rust com Axum, SQLx, Askama, HTMX, `tower-sessions`, Argon2 e `fsrs`. Nada de framework de autenticação pronto, mas também nada de reescrever à mão o que um crate maduro já faz.

**Por quê.** O projeto é para aprender tecnologias usadas no mercado. Crates maduros evitam erros de segurança (hash de senha, sessões) e deixam o foco no que o projeto ensina.

### ADR-06 — Nome e domínio (04/12/2026)

**Decisão.** O produto se chama **synapSRS**: repositório `JoaoPedroCS/synapSRS`, domínio `synapsrs.me`.

### ADR-07 — Acesso SSH à VM (04/12/2026)

**Decisão.** Só com chave, sem senha nem root. Chave `~/.ssh/id_ecdsa_gcp` (ECDSA P-384, com passphrase), **uma por aparelho**: nunca copiar a chave privada entre aparelhos. O firewall da VPC libera a porta 22 só para o IP do dono.

**Por quê.** Chave por aparelho permite revogar um aparelho perdido sem trocar os outros. ECDSA P-384 por escolha do dono (padrões CNSA); Ed25519 também seria seguro.

**Consequências.** Quando o IP mudar, editar `allowed_ssh_cidr` e rodar `terraform apply`. A conta Google é a raiz de tudo: precisa de verificação em duas etapas.

### ADR-08 — Contêineres só atrás do Caddy (04/12/2026)

**Decisão.** O contêiner do app publica a porta **só em `127.0.0.1`**; todo acesso de fora passa pelo Caddy (HTTPS).

**Por quê.** O Docker ignora o `ufw` ao publicar portas: uma porta publicada em `0.0.0.0` ficaria aberta para a internet mesmo com o `ufw` fechando-a.

### ADR-09 — Sem proteção da `main` exigindo o CI (04/12/2026)

**Decisão.** Não ligar a regra do GitHub que exige o CI verde para aceitar mudanças na `main`.

**Por quê.** O trabalho é feito direto na `main`, e essa regra bloquearia os próprios pushes. A produção continua protegida: a imagem só é publicada, e o deploy só acontece, se o CI passar.

### ADR-10 — `/health` sem banco e `/health/db` com banco (04/12/2026)

**Decisão.** `/health` responde sem tocar no banco e é a rota do monitor de disponibilidade. `/health/db` checa o banco e só o `deploy.sh` a chama. A limpeza de sessões roda a cada poucas horas, e o pool fecha conexões ociosas.

**Por quê.** O Neon Free dorme após 5 min sem uso, e é assim que ele cabe na cota (100 CU-horas/mês; acordado o mês todo gastaria ~182). Se o monitor consultasse o banco a cada poucos minutos, a cota acabaria no meio do mês e o banco pararia.

**Consequências.** A primeira consulta depois de o banco dormir demora ~0,5 s a mais. Por isso o pool espera até ~10 s pela conexão e tenta de novo uma vez.

### ADR-11 — Confirmação de e-mail antes de enviar lembretes (04/12/2026)

**Decisão.** O site só envia lembretes para um e-mail confirmado pelo dono, por um link com token (aleatório, uso único, validade curta, só o hash no banco). Entra no item 5, que é quando o envio de e-mail passa a existir.

**Por quê.** Sem isso, alguém poderia cadastrar o e-mail de outra pessoa e fazê-la receber lembretes que não pediu, gastando a cota de envio e a reputação do domínio.

### ADR-12 — Troca e recuperação de senha no MVP (04/12/2026)

**Decisão.** Entram no MVP: a troca de senha estando logado (item 2; pede a senha atual) e a recuperação por e-mail (item 6, antes do fim do MVP). As duas desconectam as outras sessões.

**Por quê.** A recuperação reaproveita o envio de e-mail e o token da confirmação (item 5), então custa pouco. Sem ela, quem esquecer a senha perde a conta.

### ADR-02 — Deploy por pull com timer do systemd (21/12/2026)

**Decisão.** O CI publica a imagem no `ghcr.io` e um serviço `systemd` rodando como `root`, disparado por timer a cada 60 s, executa `deploy/deploy.sh` na VM. Os arquivos de `deploy/` vêm de um clone do repositório em `/opt/synapsrs/repo`, atualizado manualmente com `git pull --ff-only`. O usuário `deploy` (SSH) não entra no grupo `docker`.

**Por quê.** O firewall libera SSH só para o IP do dono e o GitHub Actions não tem IP fixo; com pull, o GitHub não precisa acessar a VM. Rodar o `deploy.sh` via `systemd` mantém o usuário SSH sem privilégio de root (o grupo `docker` equivale a root). Não fazer `git pull` automático no timer evita executar scripts de host vindos do Git como `root` sem revisão.

**Consequências.** Atraso de até ~1 min após o CI terminar. O `deploy.sh` mantém a imagem anterior (`synapsrs-rollback:previous`), checa `/health`, faz rollback automático e grava o ID quebrado em `/var/lib/synapsrs/failed_id` para não entrar em loop.

---

## Em aberto

| Decisão | Rascunho | Resolver no item |
|---|---|---|
| Askama ou Maud para templates | Askama | 0.E |
| Região do Neon | a mais próxima da VM (provavelmente AWS `us-east-1`); medir a latência | 1 |
| Fuso: escolhido no cadastro ou detectado pelo navegador | — | 2 |
| Resposta de referência obrigatória ou opcional | opcional | 3 |
| Lembrete só diário ou também resumo semanal | — | 5 |
| Acesso SSH fora de casa: firewall por IP ou IAP | — | quando precisar |
| Título do `README.md` (`# SRS` → `synapSRS`) | — | 9 |

Decisões que ainda vão virar ADR quando chegar a hora: o desenho do sistema de módulos (item 8) e o resultado do teste de carga, "performance sem truques" (item 7).

---

## Histórico (substituídas)

### ADR-01 — Hospedagem na Azure for Students (21/11/2026) — substituído pelo ADR-04

VM `Standard_B2pts_v2` (Arm64, 1 GB) em `westus2`, paga com o crédito de estudante (~US$ 100). O crédito duraria ~8 meses com tudo ligado, então o plano de saída já era o Google Cloud `e2-micro`.

### ADR-03 — Imagem multi-arch (21/11/2026) — substituído pelo ADR-04

Imagem `linux/arm64` + `linux/amd64`, porque a VM da Azure era ARM e o PC é x86. Deixou de ser necessária com a VM x86 do Google Cloud.
