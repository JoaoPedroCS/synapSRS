# Próximos passos — SRS em Rust

Este é o mapa para você, humano: o que fazer, em que ordem e quais opções existem. O `CLAUDE.md` é o manual para a AI. A numeração dos itens (0 a 9) é a mesma da seção 10 do `CLAUDE.md`.

Convenções:
- **PRONTO QUANDO** diz como saber que uma etapa terminou.
- **Opções** lista alternativas. A marcada como *(padrão)* é a do `CLAUDE.md`.
- Preços, limites e ofertas mudam. Confira na página oficial antes de depender de algo "grátis".
- Os tempos são estimativas em dias de ~4-5 h, com ajuda de AI.

---

## 1. Estado atual (21/11/2026)

- [x] Hospedagem decidida: **Azure for Students** (plano B), região `westus2`, VM `Standard_B2pls_v2` (Arm64, 2 vCPU, 4 GB).
- [x] Terraform: grupo de recursos `rg-portfolio` criado na Azure (`terraform apply` feito).
- [x] Terraform: `network.tf` escrito (VNet, sub-rede, IP público, NSG com 22/80/443 e NIC), mas **ainda não aplicado**.
- [x] Repositório: branch `main` e `README.md`.
- [x] Decisão: **usar frameworks maduros** (Axum, SQLx, Askama, `tower-sessions`, `fsrs`), conforme o `CLAUDE.md`.
- [ ] Repositório: falta `.gitignore` na raiz, `.gitattributes` e `.env.example` (hoje só existe `infra/.gitignore`).
- [ ] Terraform: falta o `variables.tf` (`var.allowed_ssh_cidr` é usado, mas não está declarado, então o `plan` ainda falha), a VM, os outputs e o alarme de orçamento.
- [ ] Código Rust: nada ainda.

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
- [x] **Servidor:** Azure for Students.
  - Anote **a data em que o crédito acaba** e, antes dela, decida para onde migrar.
  - Opções se precisar trocar: Oracle Always Free (ARM grátis, capacidade instável), Hetzner/Contabo/Vultr (pago e barato), AWS e Google (créditos temporários, pedem cartão).
- [ ] **Neon** (neon.com), plano grátis e sem cartão. Crie o projeto na região **`us-west-2`**, perto da VM. Guarde a connection string em local seguro.
  - Opções: Postgres em Docker na própria VM (sem pausa, mas o backup fica com você) ou Supabase (pausa após ~1 semana parado).
- [ ] **Resend** (resend.com): 3.000 e-mails/mês e 100/dia, 1 domínio.
  - Opções: Amazon SES, Brevo, Mailgun, Postmark, ou SMTP com `lettre`.
- [ ] **Domínio**: do Student Pack (Namecheap `.me`, get.tech), Registro.br ou Cloudflare Registrar.
- [ ] Opcional: **Cloudflare** (grátis) para gerenciar o DNS.
- [ ] **Computador:** Rust (rustup), git, `gh`, Docker, `sqlx-cli`, `cargo-audit`, `cargo-deny`. O projeto fica no sistema de arquivos do Linux, nunca em `/mnt/c`.
- [ ] **Rust mínimo:** o [Livro](https://doc.rust-lang.org/book), Rustlings, Comprehensive Rust. Leia sobre *ownership* e *borrowing* cedo.

---

## 4. Item 0 — Esqueleto no ar

O site mais simples possível (página "olá" e `/health`), mas com **toda** a infraestrutura de produção funcionando. É a etapa mais trabalhosa e a que mais ensina.

### 0.A Fechar o Terraform

1. **`infra/variables.tf`**: declarar `allowed_ssh_cidr` (o seu IP com `/32`, nunca `0.0.0.0/0`) e `subscription_id`. Tirar o ID do `main.tf` e passar por `terraform.tfvars` (já ignorado no Git) ou pela variável `ARM_SUBSCRIPTION_ID`.
2. **`infra/vm.tf`**: `azurerm_linux_virtual_machine` com:
   - imagem Ubuntu 24.04 LTS **arm64** (a SKU tem que ser a variante arm64, senão a criação dá erro de arquitetura);
   - login só por chave SSH (`disable_password_authentication = true`), com usuário que não seja root;
   - disco Standard SSD de 30 GB.
3. **cloud-init (`custom_data`)**: instalar Docker, Caddy e `unattended-upgrades`.
   - Na Azure, quem bloqueia portas é o **NSG**; o `ufw` do Ubuntu vem desligado. Se você ligá-lo, libere 22, 80 e 443 nele também.
4. **`infra/outputs.tf`**: IP público e o comando `ssh` pronto.
5. **Alarme de orçamento** (`azurerm_consumption_budget_resource_group`, como no `infra/GUIA.md`, ou pelo portal): avisos em 50%, 80% e 100%.
6. `terraform fmt`, `validate`, `plan` e `apply`. Faça backup do `terraform.tfstate` **fora** do repositório.

**PRONTO QUANDO:** `ssh usuario@<ip>` funciona, `docker --version` e `caddy version` respondem na VM, e o alarme de orçamento existe.

### 0.B Repositório

- [x] Branch `main` e `README.md`.
- [ ] `.gitignore` na raiz (ignorando `/target/` e `.env`, mas não `.env.example`), `.gitattributes` com `* text=auto eol=lf` e `.env.example` sem valores reais.
- [ ] Repositório **público**. Hoje ele está privado. Público dá Actions grátis e runner arm64, e serve de portfólio. Antes de abrir, lembre que o *subscription ID* já está no histórico do Git. Ele não é senha, mas é bom estar ciente.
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
2. Imagem **linux/arm64** publicada no `ghcr.io`, com as tags `sha-<commit>` e `latest`.
   - Recomendação: runner **`ubuntu-24.04-arm`** (grátis em repositório público, compila nativo). Plano B: `cargo-zigbuild`. Último recurso: QEMU.
3. Cache com `Swatinem/rust-cache`.
4. Ligar a proteção da `main` exigindo o CI.

**PRONTO QUANDO:** o CI de um PR fica verde e o ghcr.io tem a imagem arm64.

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

1. **Decidir o modelo.** O NSG só libera SSH para o seu IP, então o GitHub Actions não consegue entrar na VM.
   - **Pull na VM** *(recomendado)*: um systemd timer checa o ghcr.io a cada minuto, ou usa-se o Watchtower. O GitHub não precisa de nenhum acesso à VM.
   - Push por SSH (o que o `CLAUDE.md` prevê hoje): exige liberar as faixas de IP do GitHub ou usar Tailscale.
2. `deploy/docker-compose.yml` para o app (o Caddy fica no host).
3. `deploy.sh`: baixa a imagem nova, grava a tag anterior em `previous_tag`, sobe a nova e checa `/health`. Se falhar, volta sozinho.
4. **Testar o rollback de propósito** com uma versão quebrada.

**PRONTO QUANDO:** você muda uma palavra na página, faz o merge, e em poucos minutos a mudança está no ar sem você entrar na VM.

---

## 5. Item 1 — Banco conectado (1-2 dias)

- SQLx com a `DATABASE_URL` por variável de ambiente, nunca no código.
- Pool com `acquire_timeout` de ~10 s e uma retentativa, por causa da pausa do Neon.
- Primeira migração, rodando automaticamente no deploy.
- `/health` também testa o banco.
- Opções: SQLx *(padrão)*, Diesel, SeaORM.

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
- Backup: `pg_dump` diário para fora da VM (Azure Blob Storage, Cloudflare R2, Backblaze B2).
- **Testar** a restauração e o rollback.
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

- **Custos:** a meta é R$ 0, exceto o domínio depois do primeiro ano. Alarme de orçamento sempre. O crédito da Azure tem data para acabar.
- **Segredos:** nunca no repositório; só em variáveis de ambiente e nos *secrets* do GitHub. Se um segredo vazar no Git, apagar o arquivo não basta: troque o segredo.
- **Dados de terceiros:** guarde o mínimo (só o e-mail). Tenha exclusão de conta. Em testes, use dados falsos.

## 16. Decisões

| Decisão | Status |
|---|---|
| Hospedagem | ✅ Azure for Students (`westus2`, Arm64) |
| Frameworks ou tudo à mão | ✅ Frameworks maduros (Axum, SQLx, Askama, `tower-sessions`, `fsrs`) |
| Build ARM | ⏳ runner `ubuntu-24.04-arm` (recomendado) ou `cargo-zigbuild` — item 0.E |
| Modelo de deploy | ⏳ pull na VM (recomendado) ou push por SSH — item 0.G |
| Askama ou Maud | ⏳ rascunho: Askama — item 0.C/2 |
| Resposta de referência | ⏳ rascunho: opcional — item 3 |
| Fuso do lembrete | ⏳ cadastro ou navegador — item 5 |
| Resumo semanal | ⏳ item 5 |

Ao decidir, registre também no `CLAUDE.md`.

## 17. Glossário

| Termo | Significado |
|---|---|
| VM | Computador virtual alugado na internet, onde o site roda |
| ARM / x86 | Arquiteturas de processador. O PC é x86 e a VM é ARM, então o binário precisa ser compilado para a certa |
| NSG | *Network Security Group*: o firewall da Azure |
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
