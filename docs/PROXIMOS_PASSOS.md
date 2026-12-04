# Próximos passos — SRS em Rust

Este é o mapa para você, humano: o que fazer, em que ordem e quais opções existem. O `AGENTS.md` é o manual para a AI. A numeração dos itens (0 a 9) é a mesma da seção 10 do `AGENTS.md`.

Convenções:
- **PRONTO QUANDO** diz como saber que uma etapa terminou.
- **Opções** lista alternativas. A marcada como *(padrão)* é a do `AGENTS.md`.
- Preços, limites e ofertas mudam. Confira na página oficial antes de depender de algo "grátis".
- Os tempos são estimativas em dias de ~4-5 h, com ajuda de AI.

---

## 1. Estado atual (04/12/2026)

- [x] Hospedagem decidida: **Google Cloud**, VM `e2-micro` (x86_64, 1 GB) em **`us-east1`** (Carolina do Sul). Substitui a Azure ([ADR 0004](adr/0004-hospedagem-google-cloud.md)).
- [x] Custo esperado: só o IPv4 público (~US$ 3,65 por mês), dentro do crédito de US$ 10 por mês do Google AI Pro.
- [x] Terraform: `main.tf`, `variables.tf` e `network.tf` (VPC, sub-rede e firewall) reescritos para o Google Cloud. `validate` passa. A rede foi aplicada em 04/12/2026 (ver item abaixo).
- [x] Terraform: `vm.tf` (VM e IP estático), `outputs.tf` e `cloud-init.yaml` escritos e **aplicados**; VM `vm-srs` no ar (feito em 04/12/2026).
- [x] VM: SSH funcionando e `cloud-init` conferido: `done`, x86_64, swap de 2 GB, `ufw` com 22/80/443, Docker e Caddy instalados, Caddy ativo (feito em 04/12/2026).
- [x] 0.A: backup do `terraform.tfstate` em `~/Projects/synapSRS-infra/`, idêntico ao original (refazer após cada `apply`; falta uma segunda cópia fora do disco) (feito em 04/12/2026).
- [ ] 0.A: conferir o faturamento (só o IPv4 cobrado, abatido pelo crédito) em Billing → Reports.
- [x] Domínio **`synapsrs.me`** registrado e registro DNS `A` (`@`) apontando para o IP da VM. `curl -I http://synapsrs.me` respondeu `200` com `Server: Caddy` (página padrão do Caddy), o que prova DNS, firewall da VPC, `ufw` e Caddy funcionando juntos (feito em 04/12/2026). O `CNAME` de `www` aponta para `synapsrs.me.`.
- [x] DNS: o painel (Advanced DNS) veio com **4 registros `A` do GitHub Pages** (`185.199.108-111.153`) na raiz, que desviariam ~80% do tráfego e quebrariam o certificado. Foram apagados; `getent ahostsv4 synapsrs.me` devolve **só** o IP da VM (feito em 04/12/2026). Sem `dig`/`nslookup` no Arch por padrão: usar `getent` ou `curl` na API DNS-over-HTTPS da Cloudflare.
- [x] 0.F: **HTTPS no ar** em `https://synapsrs.me` (`HTTP/2 200`; HTTP redireciona com `308`), com `respond` temporário; falta conferir o `www` e o cadeado no navegador (feito em 04/12/2026). Passos usados: escrever o `Caddyfile` com `synapsrs.me, www.synapsrs.me`. Por enquanto com `respond "synapSRS no ar" 200`; trocar por `reverse_proxy 127.0.0.1:3000` quando o app existir. Aplicar na VM com `sudo nano /etc/caddy/Caddyfile` e `sudo systemctl reload caddy`, e acompanhar com `sudo journalctl -u caddy -f`. Decisão pendente: editar direto na VM agora e versionar em `deploy/Caddyfile` no 0.G (sugerido), ou versionar já.
- [x] Google Cloud: teste grátis ativo, projeto criado, alerta de orçamento (R$ 30 por mês) e crédito do AI Pro resgatado e conferido em Billing → Credits.
- [x] Google Cloud: **projeto novo dedicado ao SRS** criado pelo terminal, dentro da organização, com nome `SRS-v0` (o ID não está neste arquivo; ver `gcloud config get-value project`). Vinculado à conta de faturamento `My Billing Account` (`billingEnabled: true`).
- [x] Google Cloud: API do Compute Engine ligada no projeto novo, e `gcloud auth application-default login` feito (credenciais do Terraform).
- [ ] Google Cloud: apagar o projeto antigo `My First Project` (criado sozinho pelo teste grátis) depois de conferir que está vazio. **Não apagar** o `Default Gemini Project` (é do AI Studio).
- [x] Terraform: `infra/terraform.tfvars` criado por você, `init`, `validate`, `plan` e **`apply` da rede** feitos: VPC `vpc-srs`, sub-rede `snet-app`, firewalls `allow-ssh` e `allow-web` (feito em 04/12/2026).
- [x] `infra/.gitignore`: o padrão já está `*.pem` (conferido em 04/12/2026).
- [ ] **Prazo:** fazer o Upgrade para conta paga antes de 28/02/2027, quando o teste grátis termina.
- [ ] Azure: o grupo `rg-portfolio` pode ainda existir. Conferir no portal que está vazio e apagá-lo.
- [x] Repositório: branch `main` e `README.md`.
- [x] Decisão: **usar frameworks maduros** (Axum, SQLx, Askama, `tower-sessions`, `fsrs`), conforme o `AGENTS.md`.
- [ ] Repositório: falta `.gitignore` na raiz, `.gitattributes` e `.env.example` (hoje só existe `infra/.gitignore`).
- [ ] Código Rust: nada ainda.

### Decisões e contexto de 04/12/2026

- **Nome:** o produto e o repositório passam a se chamar **synapSRS** (GitHub `JoaoPedroCS/synapSRS`, ainda privado; pasta `~/Projects/synapSRS`). O título do `README.md` ainda diz `# SRS`: decidir se muda.
- **Chave SSH:** `~/.ssh/id_ecdsa_gcp` (ECDSA P-384, com passphrase), por escolha do dono (alinhada aos padrões CNSA). Ed25519 também seria seguro; nenhuma fonte oficial consultada recomenda abandoná-lo. A chave Ed25519 antiga nunca foi para a VM e foi apagada. A chave do **GitHub** (seção 0.4 do guia) é outra e continua Ed25519.
- **Mais de um aparelho (laptop):** uma chave por aparelho, nunca copiar a privada. Gerar a do laptop lá, trazer só a `.pub`, e acrescentar uma linha ao `ssh-keys` do `vm.tf` (`join("\n", [...])`); mudar o `ssh-keys` não recria a VM. Ver `infra/GUIA.md`, seção 7.5.
- **Acesso fora de casa:** hoje o firewall libera o SSH só para o IP do dono (editar `allowed_ssh_cidr` e `terraform apply` quando mudar). Alternativa avaliada: **IAP** (`gcloud compute ssh --tunnel-through-iap`), que troca a checagem de IP pela da conta Google, mas contraria a regra "SSH só do IP do dono" do `AGENTS.md`. Decisão adiada. Em qualquer caso, a conta Google precisa de verificação em duas etapas (de preferência chave de segurança ou passkey).
- **Docker na VM:** instalado o `docker.io` do Ubuntu. O Docker ignora o `ufw` ao publicar portas: publicar **só em `127.0.0.1`** e deixar o Caddy na frente. O usuário `deploy` **não** está no grupo `docker` (equivale a root); decidir no 0.G.
- **`cloud-init.yaml`:** roda só no primeiro boot. Mudar o `user-data` depois faz o Terraform propor **recriar a VM** (`forces replacement`). Log do boot: `/var/log/cloud-init-output.log`.
- **Estado do Terraform:** `infra/terraform.tfstate` mora só no PC (ignorado pelo Git). Fazer backup fora do repositório; sem ele o Terraform esquece a VM. Rodar o Terraform em outro aparelho exige o estado e `gcloud auth application-default login` lá.
- **Custo da rede:** VPC, sub-rede e firewall não são cobradas (conhecimento de preços, não visto no `plan`). O que cobra é o IPv4 estático (~US$ 3,65 por mês); conferir em Billing → Reports.

> **Modo de trabalho (regra no `AGENTS.md`, seção 12):** a AI **ensina como fazer** e você executa ou escreve (comandos, Terraform, Rust, Docker, CI, DNS). Ela só faz por você se você pedir.
>
> **Notas do Google Cloud (04/12/2026):** o nome da organização (`...-org`, criada automaticamente) aparece cinza e não é editável, mesmo com o papel Organization Administrator; não afeta nada. Rede, sub-rede, firewall, projeto e API ligada **não geram custo**; a cobrança só começa com o IPv4 da VM (~US$ 3,65/mês, abatido do crédito). Ainda falta conferir em Billing → Reports qual crédito é consumido primeiro.

## 2. Visão geral

| # | Entrega | Dias | Status |
|---|---|---|---|
| — | Contas e computador (você, sem AI) | 1-2 | em parte |
| 0 | Esqueleto no ar: infra, HTTPS, domínio, CI e deploy | 3-4 | **em andamento** |
| 1 | Banco conectado | 1-2 | |
| 2 | Contas de usuário | 3-4 | |
| 3 | Itens e perguntas (com colagem em massa) | 4 | |
| 4 | Revisão e repetição espaçada | 4 | |
| 5 | E-mails diários de lembrete | 3-4 | |
| | **MVP usável: ~18-22 dias. Use por uma semana antes de seguir.** | | |
| 6 | Recuperação de senha | 2 | |
| 7 | Logs, alertas, backup e rollback | 2 | |
| 8 | Sistema de módulos (`CardType` e `Registry`) | 3 | |
| 9 | Vitrine de portfólio | 1 | |

---

## 3. Contas e computador (só você pode fazer)

- [ ] **GitHub Student Developer Pack** (education.github.com/pack). A aprovação pode levar dias. Dá direito a um domínio grátis por 1 ano.
- [ ] **Google Cloud: VM grátis e crédito de US$ 10 por mês** (o próximo passo da infra; detalhes em [`infra/GUIA.md`, seção 2](../infra/GUIA.md#2-preparar-o-google-cloud)). Faça na ordem:
  - [x] Entrar no [console do Google Cloud](https://console.cloud.google.com) com a mesma conta Google que assina o AI Pro.
  - [x] Criar o projeto e uma conta de faturamento com cartão (feito pelo teste grátis).
  - [x] **Logo em seguida**, criar o orçamento de R$ 30 por mês (~US$ 5), sem descontar créditos.
  - [x] ~~Fazer o pagamento único de US$ 5~~ **Não é necessário:** esse pré-pagamento é só da Gemini API (AI Studio). O crédito foi resgatado sem ele.
  - [x] Conferir que a conta de faturamento está ativa e sem pendências (exigência do free tier).
  - [x] Criar o perfil no Google Developer Program, resgatar o crédito na conta de faturamento do projeto e marcar "Always use this billing account".
  - [x] Em Billing → Credits, conferir que o crédito apareceu (R$ 61,02, validade até 28/11/2027) e que o escopo inclui o Compute Engine.
  - [x] Ligar a API do Compute Engine. A VM só entra no free tier se for `e2-micro`, em `us-east1`, com disco `pd-standard` de até 30 GB (item 0.A).
  - **PRONTO QUANDO:** o orçamento existe, o crédito aparece em Billing → Credits e a API está ligada.
  - Opções se o free tier mudar: Hetzner, Contabo ou Vultr (pagos e baratos).
- [ ] **Neon** (neon.com), plano grátis e sem cartão. **Antes de criar**, confirme as regiões disponíveis no plano Free e escolha a mais próxima da VM (provavelmente **AWS `us-east-1`**, N. Virginia): a latência VM↔banco pesa mais que a latência até o usuário. Guarde a connection string em local seguro.
  - Opções: Supabase (pausa após ~1 semana parado). Postgres na própria VM não é recomendado com 1 GB, e o backup ficaria com você.
- [ ] **Resend** (resend.com): 3.000 e-mails/mês e 100/dia, 1 domínio.
  - Opções: Amazon SES, Brevo, Mailgun, Postmark, ou SMTP com `lettre`.
- [x] **Domínio**: `synapsrs.me` registrado (feito em 04/12/2026).
- [ ] Opcional: **Cloudflare** (grátis) para gerenciar o DNS.
- [ ] **Computador (Arch Linux, x86_64):** Rust (rustup), git, `gh`, Docker, `sqlx-cli`, `cargo-audit`, `cargo-deny`, Terraform e `gcloud`. Passo a passo em [`infra/GUIA.md`, seção 0](../infra/GUIA.md#0-preparar-a-máquina-arch-linux).
- [ ] **Rust mínimo:** o [Livro](https://doc.rust-lang.org/book), Rustlings, Comprehensive Rust. Leia sobre *ownership* e *borrowing* cedo.

---

## 4. Item 0 — Esqueleto no ar

O site mais simples possível (página "olá" e `/health`), mas com **toda** a infraestrutura de produção funcionando. É a etapa mais trabalhosa e a que mais ensina.

### 0.A Fechar o Terraform

1. Preparar o projeto no Google Cloud (seção 3) e criar o `infra/terraform.tfvars` com `project_id` e `allowed_ssh_cidr` (o seu IP com `/32`).
2. Aplicar a rede: `terraform plan`, ler, e só então `apply` (VPC, sub-rede e duas regras de firewall).
3. **`infra/vm.tf`**: `google_compute_address` (IP estático, criado **junto** com a VM) e `google_compute_instance` `e2-micro`, com:
   - imagem Ubuntu 24.04 LTS **amd64**;
   - disco `pd-standard` de 30 GB (o `pd-balanced`, padrão do console, não entra no free tier);
   - login só por chave SSH, com usuário que não seja root.
4. **cloud-init** (metadado `user-data`): criar um **swap de 1–2 GB**, ligar o `ufw` liberando 22, 80 e 443, ativar `unattended-upgrades` e instalar Docker e Caddy.
   - O firewall da VPC bloqueia primeiro; o `ufw` é a segunda camada. As duas devem liberar as mesmas portas.
5. **`infra/outputs.tf`**: IP público e o comando `ssh` pronto.
6. `terraform fmt`, `validate`, `plan` e `apply`. Faça backup do `terraform.tfstate` **fora** do repositório.
7. No primeiro relatório de faturamento, conferir que só o IPv4 é cobrado e que o crédito o abate.

**PRONTO QUANDO:** `ssh usuario@<ip>` funciona, `docker --version` e `caddy version` respondem na VM, `swapon --show` mostra o swap, `sudo ufw status` mostra só 22/80/443, e o alerta de orçamento existe.

### 0.B Repositório

- [x] Branch `main` e `README.md`.
- [ ] `.gitignore` na raiz (ignorando `/target/` e `.env`, mas não `.env.example`), `.gitattributes` com `* text=auto eol=lf` e `.env.example` sem valores reais.
- [ ] Repositório **público**. Hoje ele está privado. Público dá Actions grátis e serve de portfólio. Antes de abrir, lembre que o *subscription ID* da Azure está no histórico do Git. Ele não é senha, mas é bom estar ciente.
- [ ] Proteção da `main` exigindo o CI (depois do 0.E).

### 0.C Workspace Cargo e o "olá"

1. `Cargo.toml` de workspace com `crates/srs-core` (lib), `crates/modules` (lib) e `crates/app` (binário).
2. `app`: Axum + Tokio, com `/` (página "olá") e `/health` (responde `ok`). Lê `PORT` do ambiente e escuta em `0.0.0.0`.
3. Desligamento gracioso no `SIGTERM`.
4. Teste de `/health` com `tower::ServiceExt::oneshot`.
5. `cargo fmt --check`, `cargo clippy --workspace -- -D warnings` e `cargo test --workspace` passando.

**PRONTO QUANDO:** `cargo run -p app` está rodando e `curl localhost:3000/health` retorna `ok`.

### 0.D Dockerfile

1. Multi-stage: o build na imagem `rust`, e a imagem final em `debian:bookworm-slim` ou `distroless/cc`.
2. Cache de dependências (com `cargo-chef` ou copiando os manifests primeiro).
3. Usuário não-root na imagem final.
4. `cargo tree -i openssl-sys` vazio (só `rustls`).

**PRONTO QUANDO:** `docker run -p 3000:3000 srs` responde em `/health`.

### 0.E CI no GitHub Actions

1. `ci.yml` em PR e em push na `main`: `fmt`, `clippy`, `test`, `cargo audit` (e `cargo deny` quando houver um `deny.toml`).
2. Imagem `linux/amd64`, compilada em `ubuntu-latest` e publicada no `ghcr.io`, com as tags `sha-<commit>` e `latest`.
3. Cache com `Swatinem/rust-cache`.
4. Ligar a proteção da `main` exigindo o CI.

**PRONTO QUANDO:** o CI fica verde e o ghcr.io tem a imagem.

### 0.F Caddy, domínio e HTTPS

1. Registro DNS `A` apontando para o IP público da VM.
2. `deploy/Caddyfile` (versionado):
   ```
   seu-dominio.tld {
       reverse_proxy 127.0.0.1:3000
   }
   ```
3. O contêiner publica a porta **só em `127.0.0.1`**, para que todo acesso passe pelo Caddy.
4. Cabeçalhos no Caddy: HSTS e `X-Content-Type-Options`. O CSP vem junto com as páginas.
   - Opções: Caddy *(padrão)*, Nginx + Certbot, Traefik, Cloudflare Tunnel.

**PRONTO QUANDO:** `https://seu-dominio/health` abre com cadeado.

### 0.G Deploy automático e rollback

1. **Decidir o modelo.** O firewall só libera SSH para o seu IP, então o GitHub Actions não consegue entrar na VM.
   - **Pull na VM** *(recomendado)*: um systemd timer checa o ghcr.io a cada minuto, ou usa-se o Watchtower. O GitHub não precisa de nenhum acesso à VM.
   - Push por SSH: exige liberar as faixas de IP do GitHub ou usar Tailscale. Descartado no `AGENTS.md`, que já descreve o pull.
2. `deploy/docker-compose.yml` para o app (o Caddy fica no host).
3. `deploy.sh`: baixa a imagem nova, grava a tag anterior em `previous_tag`, sobe a nova e checa `/health`. Se falhar, volta sozinho.
4. **Testar o rollback de propósito** com uma versão quebrada.

**PRONTO QUANDO:** você muda uma palavra na página, faz o merge, e em poucos minutos a mudança está no ar sem você entrar na VM.

---

## 5. Item 1 — Banco conectado (1-2 dias)

- **Antes de criar o banco:** confirmar as regiões do Neon Free e criar o projeto na mais próxima da VM (ver seção 3).
- SQLx com a `DATABASE_URL` por variável de ambiente, nunca no código.
- Pool com `acquire_timeout` de ~10 s e uma retentativa, por causa da pausa do Neon.
- Primeira migração, rodando automaticamente no deploy.
- `/health` também testa o banco.
- Opções: SQLx *(padrão)*, Diesel, SeaORM.
- ADR da região: medir a latência VM↔banco e usuário↔VM e registrar a região do Neon escolhida e o porquê.

**PRONTO QUANDO:** `/health` em produção confirma que o banco está acessível.

## 6. Item 2 — Contas de usuário (3-4 dias)

A parte mais delicada em segurança. Leia o código com cuidado.

- Tabela `users` (e-mail único, hash, fuso, preferências de lembrete).
- Argon2id para senhas. Sessões com `tower-sessions` no Postgres, cookie `httpOnly`, `Secure` e `SameSite=Lax`.
- CSRF em todo POST e limite de tentativas no login (`tower_governor`).
- Erro de login que não revela se o e-mail existe.
- Testes de cadastro, login, logout e acesso negado.
- Para depois: login com Google/GitHub, link mágico, passkeys.

**PRONTO QUANDO:** você cria conta no ar, sai e entra de novo. A página protegida só abre logado, e tentativas repetidas são bloqueadas.

## 7. Item 3 — Itens e perguntas (4 dias)

- Tabelas `items` e `cards` (conteúdo em `payload` JSONB).
- CRUD de itens e perguntas.
- Colagem em massa: um bloco por pergunta, separados por linha em branco, com `::` antes da resposta opcional:
  ```
  O que é um índice em banco de dados? :: Estrutura que acelera buscas.

  Por que não guardar senha em texto puro?
  ```
- Pré-visualização antes de salvar. O parser é uma **função pura, escrita e testada antes das telas**.
- Toda consulta filtra por `user_id`.

**Decisão:** a resposta de referência é obrigatória ou opcional? (rascunho: opcional)

**PRONTO QUANDO:** você cola 5 perguntas, vê a pré-visualização, salva e as encontra no item.

## 8. Item 4 — Revisão e repetição espaçada (4 dias)

- Crate `fsrs`, encapsulado em `srs-core`. Exercício opcional: um SM-2 à mão, só para entender o cálculo.
- O estado do algoritmo fica no cartão. `review_logs` só recebe inserções.
- Tela: pergunta, campo de resposta, revelar a referência, botões Errei / Difícil / Bom / Fácil.
- "Devido hoje" é `due_at` até o fim do dia **no fuso da pessoa** (no banco fica em UTC).
- Página inicial com o número de revisões pendentes.
- Testes de "devido hoje" em vários fusos, perto da meia-noite.

**PRONTO QUANDO:** você revisa 3 cartões, as datas mudam conforme a nota e o contador cai.

## 9. Item 5 — Lembretes por e-mail (3-4 dias)

- Subcomando `app send-reminders`.
- Idempotência: `reminder_sends` com chave única `(user_id, date_key)`.
- Retentativas no envio.
- Agendamento: systemd timer na VM *(padrão)*. Alternativas: cron, schedule do GitHub Actions (pode atrasar), agendador dentro do app (morre junto com ele) ou `apalis`.
- **Comece cedo:** verificar o domínio no Resend e criar SPF, DKIM e DMARC, porque o DNS demora para propagar.
- Respeitar o horário e o fuso da pessoa, com um link para desligar os lembretes.

**Decisões:** o fuso é escolhido no cadastro ou detectado pelo navegador? O lembrete é só diário ou também há um resumo semanal?

**PRONTO QUANDO:** um cartão vence e o e-mail chega na caixa de entrada (não no spam), no horário certo, uma única vez.

> **Fim do MVP. Use o site por uma semana antes de seguir.**

## 10. Item 6 — Recuperação de senha (2 dias)

- Token aleatório, de uso único, com validade curta; no banco fica só o hash.
- A mesma mensagem exista ou não o e-mail, com limite de tentativas.
- Invalidar as sessões antigas depois da troca.
- Testes de token expirado, reutilizado e inválido.

**PRONTO QUANDO:** você troca a senha pelo e-mail e o link antigo para de funcionar.

## 11. Item 7 — Logs, alertas, backup e rollback (2 dias)

- `tracing`, sem nunca registrar senha, token ou cookie. Para ver os logs: journald/Docker *(padrão)*, Grafana Cloud, Better Stack, Sentry.
- Monitor de disponibilidade: UptimeRobot ou Better Stack.
- Backup: `pg_dump` diário para fora da VM (Cloudflare R2, Backblaze B2, Google Cloud Storage).
- **Testar** a restauração e o rollback.
- Teste de carga com k6 e metas de p95/p99 (ver seção 5 do `AGENTS.md`). ADR "performance sem truques": metas, resultado medido e o que ficou de fora de propósito.
- Reforços: CSP, HSTS, `cargo audit` e `cargo deny`, e a rota de exclusão de conta (LGPD).

**PRONTO QUANDO:** você derruba o site de propósito e recebe o alerta, restaura um backup num banco de teste e faz rollback em minutos.

## 12. Item 8 — Sistema de módulos (3 dias)

- Trait `CardType` e `Registry`, com o comportamento atual movido para o módulo `generic`.
- O `srs-core` não depende de nenhum módulo (o Cargo garante isso).
- Escrever um ADR do desenho.
- Para o futuro (não agora): chinês (hanzi, pinyin, tons) e Python (o código do usuário **nunca** roda no servidor; usar Pyodide ou wasmtime).

**PRONTO QUANDO:** tudo funciona como antes, e um módulo novo só exige uma pasta e um registro.

## 13. Item 9 — Vitrine de portfólio (1 dia)

- README com o link do site no ar, um vídeo de ~2 min, um diagrama (Mermaid) e uma seção "por que construí e o que aprendi".
- Números: cobertura de testes, tempo de resposta, custo mensal.
- ADRs e uma seção honesta sobre como você usou AI e como verificou o resultado.

---

## 14. Trabalhando com a AI

- Peça um plano curto antes do código e leia antes de aprovar.
- Uma coisa por vez, cada uma no ar.
- Rode você mesmo: `cargo fmt --check`, `cargo clippy -- -D warnings`, `cargo test`.
- Quando o compilador reclamar de ownership ou lifetimes, peça a **explicação**, não só a correção.
- Atenção redobrada em: login, recuperação de senha, datas e fusos, filtros por usuário.
- Biblioteca nova? Pergunte por quê e quais são as alternativas.

## 15. Cuidados gerais

- **Custos:** a meta é não gastar do próprio bolso além do domínio depois do primeiro ano. Não há pagamento de ativação: o pré-pagamento de US$ 5 é só da Gemini API. O IPv4 sai do crédito do AI Pro; sem a assinatura, você paga por ele. A conta está no teste grátis até 28/02/2027: faça o Upgrade antes disso, senão os recursos são parados. Acompanhe o faturamento e mantenha o alerta, que avisa mas não limita o gasto.
- **Segredos:** nunca no repositório; só em variáveis de ambiente e nos *secrets* do GitHub. Se um segredo vazar no Git, apagar o arquivo não basta: troque o segredo.
- **Dados de terceiros:** guarde o mínimo (só o e-mail). Tenha exclusão de conta. Em testes, use dados falsos.

## 16. Decisões

| Decisão | Status |
|---|---|
| Hospedagem | ✅ Google Cloud (`us-east1`, `e2-micro`, x86_64, 1 GB) |
| Frameworks ou tudo à mão | ✅ Frameworks maduros (Axum, SQLx, Askama, `tower-sessions`, `fsrs`) |
| Imagem | ✅ `linux/amd64` |
| Modelo de deploy | ⏳ pull na VM (recomendado; confirmar) — item 0.G |
| Região do Neon | ⏳ a mais próxima da VM (provavelmente AWS `us-east-1`) — item 1 |
| Askama ou Maud | ⏳ rascunho: Askama — item 0.C/2 |
| Resposta de referência | ⏳ rascunho: opcional — item 3 |
| Fuso do lembrete | ⏳ cadastro ou navegador — item 5 |
| Resumo semanal | ⏳ item 5 |

Ao decidir, registre também no `AGENTS.md`.

## 17. Glossário

| Termo | Significado |
|---|---|
| VM | Computador virtual alugado na internet, onde o site roda |
| ARM / x86 | Arquiteturas de processador. O PC e a VM são x86 |
| VPC | Rede privada no Google Cloud; as regras de firewall ficam nela |
| Terraform | Infraestrutura descrita em arquivos e criada por comando |
| Docker / imagem | Programa empacotado com tudo de que precisa |
| CI/CD | Robô que testa (CI) e publica (CD) a cada mudança |
| Deploy / rollback | Colocar uma versão no ar / voltar para a anterior |
| Migração | Arquivo versionado que altera a estrutura do banco |
| SPF / DKIM / DMARC | Registros DNS que provam que o e-mail veio do seu domínio |
| CSRF | Outro site fazendo o navegador enviar um formulário sem a pessoa querer |
| Rate limit | Limite de tentativas por tempo |
| Idempotência | Rodar duas vezes tem o mesmo efeito que rodar uma |
| FSRS / SM-2 | Algoritmos de repetição espaçada (moderno / clássico) |
| Crate / trait | Pacote do Rust / contrato que um tipo implementa |
| ADR | Nota curta registrando uma decisão e o porquê |
