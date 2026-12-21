# Próximos passos — SRS em Rust

Este é o mapa para você, humano: o que fazer, em que ordem e quais opções existem. O `AGENTS.md` é o manual para a AI. A numeração dos itens (0 a 9) é a mesma da seção 10 do `AGENTS.md`.

Convenções:
- **PRONTO QUANDO** diz como saber que uma etapa terminou.
- **Opções** lista alternativas. A marcada como *(padrão)* é a do `AGENTS.md`.
- Preços, limites e ofertas mudam. Confira na página oficial antes de depender de algo "grátis".
- Os tempos são estimativas em dias de ~4-5 h, com ajuda de AI.

---

## 1. Checklist por item (atualizado em 04/12/2026)

Cada item termina em produção. Os grupos estão na ordem em que dependem um do outro: faça de cima para baixo. Entre parênteses, as principais áreas profissionais que trabalham com aquilo (descritas em `CARGOS.md`). Os detalhes de cada passo estão nas seções 3 a 12.

---

### Item 0 — Esqueleto no ar

**0.A Conta e custos do Google Cloud** (Cloud, FinOps)
- [x] Conta do Google Cloud, projeto `SRS-v0`, orçamento de R$ 30 por mês e crédito do AI Pro.
- [x] API do Compute Engine ligada e `gcloud auth application-default login` feito.
- [x] Conferir o faturamento em Billing → Reports (total líquido R$ 0,00; IPv4 em uso também em R$ 0,00 no período, e Network Intelligence Center zerado por Other savings) (feito em 21/12/2026).

**0.B Rede e VM com Terraform** (DevOps, Cloud)
- [x] `terraform.tfvars`, `init`, `validate`, `plan` e `apply` da rede (feito em 04/12/2026).
- [x] `vm.tf`, `outputs.tf` e `cloud-init.yaml` escritos e aplicados; VM `vm-srs` no ar (feito em 04/12/2026).
- [x] SSH na VM e `cloud-init` conferido: swap, `ufw`, Docker e Caddy (feito em 04/12/2026).
- [x] Backup do `terraform.tfstate` em `~/Projects/synapSRS-infra/` (feito em 04/12/2026).

**0.C Domínio e HTTPS** (DevOps, Redes)
- [x] Domínio `synapsrs.me` registrado, `A` na raiz e `CNAME` de `www` (feito em 04/12/2026).
- [x] HTTPS no ar com `respond` temporário; HTTP redireciona com `308` (feito em 04/12/2026).
- [x] Conferir o `www` e o cadeado no navegador (feito em 04/12/2026).

**0.D Repositório** (DevOps)
- [x] Branch `main` e `README.md`.
- [x] `.gitignore`, `.gitattributes` e `.env.example` na raiz (feito em 04/12/2026).
- [x] Repositório público (feito em 04/12/2026).

**0.E Workspace Cargo e o "olá"** (Backend)
- [x] `Cargo.toml` de workspace com `srs-core`, `modules` e `app` (feito em 21/12/2026).
- [x] `app` com Axum: `/` e `/health`, lendo `PORT` (feito em 21/12/2026).
- [x] Desligamento gracioso no `SIGTERM` (feito em 21/12/2026).
- [x] Teste de `/health` (feito em 21/12/2026).
- [x] `fmt`, `clippy` e `test` passando (feito em 21/12/2026).

**0.F Dockerfile** (DevOps)
- [x] Multi-stage, com imagem final enxuta (feito em 21/12/2026).
- [x] Cache de dependências (feito em 21/12/2026).
- [x] Usuário não-root (feito em 21/12/2026).
- [x] `cargo tree -i openssl-sys` vazio (feito em 21/12/2026).

**0.G CI no GitHub Actions** (DevOps, DevSecOps)
- [x] `ci.yml` com `fmt`, `clippy`, `test` e `cargo audit` (feito em 21/12/2026).
- [x] Cache com `Swatinem/rust-cache` (feito em 21/12/2026).
- [x] Imagem `linux/amd64` publicada no ghcr.io (feito em 21/12/2026).

**0.H Deploy na VM** (DevOps, SRE)
- [x] Decidir o modelo (pull na VM, recomendado) e como os arquivos de `deploy/` chegam à VM (feito em 21/12/2026).
- [x] `deploy/docker-compose.yml`, com o contêiner publicando a porta só em `127.0.0.1` (feito em 21/12/2026).
- [x] `deploy.sh` com tag anterior e checagem de `/health` (feito em 21/12/2026).
- [x] Timer do systemd chamando o `deploy.sh` (feito em 21/12/2026).

**0.I Caddy na frente do app** (DevOps, Segurança)
- [x] `deploy/Caddyfile` versionado, com `reverse_proxy 127.0.0.1:3000` e os cabeçalhos HSTS e `X-Content-Type-Options` (feito em 21/12/2026).

**0.J Conferir o ciclo completo** (SRE)
- [x] Testar o rollback de propósito (feito em 21/12/2026).
- [x] Mudar uma palavra no site e vê-la no ar sem entrar na VM (feito em 21/12/2026).

---

### Item 1 — Banco conectado (Backend, DBA)

- [ ] Confirmar as regiões do Neon Free e criar o projeto na mais próxima da VM.
- [ ] SQLx com `DATABASE_URL` por variável de ambiente.
- [ ] Pool com `acquire_timeout` de ~10 s e uma retentativa.
- [ ] Primeira migração, rodando no deploy.
- [ ] Rota `/health/db` testa o banco; `/health` continua sem tocar nele (para o Neon poder dormir).
- [ ] `deploy.sh` checando também o `/health/db`.
- [ ] ADR da região em `DECISOES.md`.

---

### Item 2 — Contas de usuário (Backend, Segurança)

- [ ] Decidir: fuso escolhido no cadastro ou detectado pelo navegador (o item 4 já precisa dele).
- [ ] Tabela `users`.
- [ ] Argon2id e sessões com `tower-sessions` no Postgres.
- [ ] CSRF em todo POST e limite de tentativas no login.
- [ ] Erro de login que não revela se o e-mail existe.
- [ ] Troca de senha logado: pede a senha atual e desconecta as outras sessões.
- [ ] Testes de cadastro, login, logout, troca de senha e acesso negado.

---

### Item 3 — Itens e perguntas (Backend, Frontend)

- [ ] Decidir se a resposta de referência é obrigatória ou opcional.
- [ ] Tabelas `items` e `cards` (`payload` JSONB).
- [ ] Parser de colagem em massa, função pura com testes.
- [ ] CRUD de itens e perguntas, sempre filtrando por `user_id`.
- [ ] Colagem em massa com pré-visualização antes de salvar.

---

### Item 4 — Revisão e repetição espaçada (Backend)

- [ ] Crate `fsrs` encapsulado em `srs-core`.
- [ ] `review_logs` só com inserções.
- [ ] "Devido hoje" no fuso da pessoa, com testes perto da meia-noite.
- [ ] Tela de revisão com Errei / Difícil / Bom / Fácil.
- [ ] Contador de revisões na página inicial.

---

### Item 5 — Lembretes por e-mail

**5.A Domínio de e-mail** (DevOps, Redes) — começar cedo, o DNS demora a propagar
- [ ] Verificar o domínio no provedor de e-mail e criar SPF, DKIM e DMARC.

**5.B Confirmação de e-mail** (Backend, Segurança)
- [ ] Link com token (aleatório, uso único, validade curta, só o hash no banco).
- [ ] Lembretes só para e-mail confirmado.

**5.C Job de lembretes** (Backend, DevOps)
- [ ] Decidir: lembrete só diário ou também resumo semanal.
- [ ] Subcomando `app send-reminders`.
- [ ] Respeitar o fuso e o horário, com link para desligar os lembretes.
- [ ] Idempotência com `reminder_sends`.
- [ ] Retentativas no envio.
- [ ] Timer do systemd na VM, de hora em hora.

---

### Item 6 — Recuperação de senha (Backend, Segurança) — faz parte do MVP

- [ ] Token aleatório, de uso único, com validade curta e só o hash no banco.
- [ ] Mesma mensagem exista ou não o e-mail, com limite de tentativas.
- [ ] Invalidar as sessões antigas depois da troca.
- [ ] Testes de token expirado, reutilizado e inválido.

> **Fim do MVP. Use o site por uma semana antes de seguir.**

---

### Item 7 — Logs, alertas, backup e rollback

**7.A Logs e alertas** (SRE)
- [ ] `tracing`, sem registrar senha, token ou cookie.
- [ ] Monitor de disponibilidade chamando o `/health`.

**7.B Backup e recuperação** (SRE, DBA)
- [ ] Backup diário com `pg_dump` para fora da VM.
- [ ] Testar a restauração e o rollback.

**7.C Desempenho e reforços** (SRE, Segurança)
- [ ] Teste de carga com k6 e ADR "performance sem truques".
- [ ] CSP, `cargo deny` e rota de exclusão de conta.

---

### Item 8 — Sistema de módulos (Arquitetura de software)

- [ ] Trait `CardType` e `Registry`, com o `generic` movido para dentro deles.
- [ ] ADR do desenho.

---

### Item 9 — Vitrine de portfólio

- [ ] README com link, vídeo, diagrama e "por que construí".
- [ ] Números: cobertura, tempo de resposta e custo mensal.
- [ ] ADRs e seção sobre o uso de AI.

---

## 2. Visão geral

| # | Entrega | Dias | Status |
|---|---|---|---|
| 0 | Esqueleto no ar: infra, HTTPS, domínio, CI e deploy | 3-4 | **concluído** |
| 1 | Banco conectado | 1-2 | |
| 2 | Contas de usuário | 3-4 | |
| 3 | Itens e perguntas (com colagem em massa) | 4 | |
| 4 | Revisão e repetição espaçada | 4 | |
| 5 | E-mails diários de lembrete | 3-4 | |
| 6 | Recuperação de senha | 2 | |
| | **MVP usável: ~20-24 dias. Use por uma semana antes de seguir.** | | |
| 7 | Logs, alertas, backup e rollback | 2 | |
| 8 | Sistema de módulos (`CardType` e `Registry`) | 3 | |
| 9 | Vitrine de portfólio | 1 | |

---

## 3. Item 0 — Esqueleto no ar

O site mais simples possível (página "olá" e `/health`), mas com **toda** a infraestrutura de produção funcionando. É a etapa mais trabalhosa e a que mais ensina.

### 0.A e 0.B Conta do Google Cloud, rede e VM

1. Criar o `infra/terraform.tfvars` com `project_id` e `allowed_ssh_cidr` (o seu IP com `/32`).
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

### 0.D Repositório

- Branch `main` e `README.md`.
- `.gitignore` na raiz (ignorando `/target/` e `.env`, mas não `.env.example`), `.gitattributes` com `* text=auto eol=lf` e `.env.example` sem valores reais.
- Repositório **público**: dá Actions grátis e serve de portfólio.

### 0.E Workspace Cargo e o "olá"

1. `Cargo.toml` de workspace com `crates/srs-core` (lib), `crates/modules` (lib) e `crates/app` (binário).
2. `app`: Axum + Tokio, com `/` (página "olá") e `/health` (responde `ok`). Lê `PORT` do ambiente e escuta em `0.0.0.0`.
3. Desligamento gracioso no `SIGTERM`.
4. Teste de `/health` com `tower::ServiceExt::oneshot`.
5. `cargo fmt --check`, `cargo clippy --workspace -- -D warnings` e `cargo test --workspace` passando.

**PRONTO QUANDO:** `cargo run -p app` está rodando e `curl localhost:3000/health` retorna `ok`.

### 0.F Dockerfile

1. Multi-stage: o build na imagem `rust`, e a imagem final em `debian:bookworm-slim` ou `distroless/cc`.
2. Cache de dependências (com `cargo-chef` ou copiando os manifests primeiro).
3. Usuário não-root na imagem final.
4. `cargo tree -i openssl-sys` vazio (só `rustls`).

**PRONTO QUANDO:** `docker run -p 3000:3000 srs` responde em `/health`.

### 0.G CI no GitHub Actions

1. `ci.yml` em PR e em push na `main`: `fmt`, `clippy`, `test`, `cargo audit` (e `cargo deny` quando houver um `deny.toml`).
2. Imagem `linux/amd64`, compilada em `ubuntu-latest` e publicada no `ghcr.io`, com as tags `sha-<commit>` e `latest`.
3. Cache com `Swatinem/rust-cache`.
4. Sem proteção da `main` exigindo o CI: como o push é direto na `main`, ela bloquearia os seus próprios pushes. Quem protege o site é o deploy, que só acontece com o CI verde.

**PRONTO QUANDO:** o CI fica verde e o ghcr.io tem a imagem.

### 0.C e 0.I Domínio, HTTPS e Caddy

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

### 0.H e 0.J Deploy automático e rollback

1. **Decidir o modelo.** O firewall só libera SSH para o seu IP, então o GitHub Actions não consegue entrar na VM.
   - **Pull na VM** *(recomendado)*: um systemd timer checa o ghcr.io a cada minuto, ou usa-se o Watchtower. O GitHub não precisa de nenhum acesso à VM.
   - Push por SSH: exige liberar as faixas de IP do GitHub ou usar Tailscale. Descartado no `AGENTS.md`, que já descreve o pull.
2. `deploy/docker-compose.yml` para o app (o Caddy fica no host).
3. `deploy.sh`: baixa a imagem nova, grava a tag anterior em `previous_tag`, sobe a nova e checa `/health` (a partir do item 1, também `/health/db`). Se falhar, volta sozinho.
4. **Testar o rollback de propósito** com uma versão quebrada.

**PRONTO QUANDO:** você muda uma palavra na página, faz o merge, e em poucos minutos a mudança está no ar sem você entrar na VM.

---

## 4. Item 1 — Banco conectado (1-2 dias)

- **Antes de criar o banco:** confirmar as regiões do Neon Free e criar o projeto na mais próxima da VM.
- SQLx com a `DATABASE_URL` por variável de ambiente, nunca no código.
- Pool com `acquire_timeout` de ~10 s e uma retentativa, por causa da pausa do Neon.
- Primeira migração, rodando automaticamente no deploy.
- Rota nova `/health/db`, que testa o banco. O `/health` continua **sem** tocar no banco. Motivo: o Neon Free dorme após 5 min sem uso, e é assim que ele cabe na cota (100 CU-horas/mês; acordado o mês todo, gastaria ~182). O monitor de disponibilidade chama o `/health` a cada poucos minutos; se essa rota consultasse o banco, ele nunca dormiria e a cota acabaria no meio do mês. O `/health/db` é chamado só pelo `deploy.sh`.
- Pela mesma razão, a limpeza de sessões expiradas do `tower-sessions` (item 2) roda a cada poucas horas, não a cada minuto.
- Opções: SQLx *(padrão)*, Diesel, SeaORM.
- ADR da região (em `DECISOES.md`): medir a latência VM↔banco e usuário↔VM e registrar a região do Neon escolhida e o porquê.

**PRONTO QUANDO:** `/health/db` em produção confirma que o banco está acessível, e o painel do Neon mostra o banco dormindo quando ninguém usa o site.

## 5. Item 2 — Contas de usuário (3-4 dias)

A parte mais delicada em segurança. Leia o código com cuidado.

- Tabela `users` (e-mail único, hash, fuso, preferências de lembrete).
- Argon2id para senhas. Sessões com `tower-sessions` no Postgres, cookie `httpOnly`, `Secure` e `SameSite=Lax`.
- CSRF em todo POST e limite de tentativas no login (`tower_governor`).
- Erro de login que não revela se o e-mail existe.
- Troca de senha estando logado: pede a senha atual (se alguém pegar o computador com a sessão aberta, não consegue trocar a senha), grava o novo hash Argon2id e desconecta as outras sessões.
- Testes de cadastro, login, logout, troca de senha (com senha atual errada também) e acesso negado.
- Para depois: login com Google/GitHub, link mágico, passkeys.

**PRONTO QUANDO:** você cria conta no ar, sai e entra de novo. A página protegida só abre logado, e tentativas repetidas são bloqueadas.

## 6. Item 3 — Itens e perguntas (4 dias)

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

## 7. Item 4 — Revisão e repetição espaçada (4 dias)

- Crate `fsrs`, encapsulado em `srs-core`. Exercício opcional: um SM-2 à mão, só para entender o cálculo.
- O estado do algoritmo fica no cartão. `review_logs` só recebe inserções.
- Tela: pergunta, campo de resposta, revelar a referência, botões Errei / Difícil / Bom / Fácil.
- "Devido hoje" é `due_at` até o fim do dia **no fuso da pessoa** (no banco fica em UTC).
- Página inicial com o número de revisões pendentes.
- Testes de "devido hoje" em vários fusos, perto da meia-noite.

**PRONTO QUANDO:** você revisa 3 cartões, as datas mudam conforme a nota e o contador cai.

## 8. Item 5 — Lembretes por e-mail (3-4 dias)

- Subcomando `app send-reminders`.
- **Confirmação de e-mail** antes de qualquer lembrete: o site manda um link com token, e só depois do clique o e-mail conta como confirmado (`email_verified_at`). Sem isso, alguém poderia cadastrar o e-mail de outra pessoa e fazê-la receber lembretes. Token como o da recuperação de senha: aleatório, uso único, validade curta, só o hash no banco.
- Idempotência: `reminder_sends` com chave única `(user_id, date_key)`.
- Retentativas no envio.
- Agendamento: systemd timer na VM *(padrão)*. Alternativas: cron, schedule do GitHub Actions (pode atrasar), agendador dentro do app (morre junto com ele) ou `apalis`.
- **Comece cedo:** verificar o domínio no Resend e criar SPF, DKIM e DMARC, porque o DNS demora para propagar.
- Respeitar o horário e o fuso da pessoa, com um link para desligar os lembretes.

**Decisões:** o fuso é escolhido no cadastro ou detectado pelo navegador? O lembrete é só diário ou também há um resumo semanal?

**PRONTO QUANDO:** um cartão vence e o e-mail chega na caixa de entrada (não no spam), no horário certo, uma única vez.

## 9. Item 6 — Recuperação de senha (2 dias, faz parte do MVP)

Vem logo depois do item 5 para aproveitar o que ele já montou: o envio de e-mail e o token da confirmação de e-mail (o mecanismo é o mesmo).


- Token aleatório, de uso único, com validade curta; no banco fica só o hash.
- A mesma mensagem exista ou não o e-mail, com limite de tentativas.
- Invalidar as sessões antigas depois da troca.
- Testes de token expirado, reutilizado e inválido.

**PRONTO QUANDO:** você troca a senha pelo e-mail e o link antigo para de funcionar.

> **Fim do MVP. Use o site por uma semana antes de seguir.**

## 10. Item 7 — Logs, alertas, backup e rollback (2 dias)

- `tracing`, sem nunca registrar senha, token ou cookie. Para ver os logs: journald/Docker *(padrão)*, Grafana Cloud, Better Stack, Sentry.
- Monitor de disponibilidade: UptimeRobot ou Better Stack, chamando só o `/health` (nunca o `/health/db`, para não manter o Neon acordado).
- Backup: `pg_dump` diário para fora da VM (Cloudflare R2, Backblaze B2, Google Cloud Storage).
- **Testar** a restauração e o rollback.
- Teste de carga com k6 e metas de p95/p99 (ver seção 5 do `AGENTS.md`). ADR "performance sem truques" (em `DECISOES.md`): metas, resultado medido e o que ficou de fora de propósito.
- Reforços: CSP, HSTS, `cargo audit` e `cargo deny`, e a rota de exclusão de conta (LGPD).

**PRONTO QUANDO:** você derruba o site de propósito e recebe o alerta, restaura um backup num banco de teste e faz rollback em minutos.

## 11. Item 8 — Sistema de módulos (3 dias)

- Trait `CardType` e `Registry`, com o comportamento atual movido para o módulo `generic`.
- O `srs-core` não depende de nenhum módulo (o Cargo garante isso).
- Escrever o ADR do desenho em `DECISOES.md`.
- Para o futuro (não agora): chinês (hanzi, pinyin, tons) e Python (o código do usuário **nunca** roda no servidor; usar Pyodide ou wasmtime).

**PRONTO QUANDO:** tudo funciona como antes, e um módulo novo só exige uma pasta e um registro.

## 12. Item 9 — Vitrine de portfólio (1 dia)

- README com o link do site no ar, um vídeo de ~2 min, um diagrama (Mermaid) e uma seção "por que construí e o que aprendi".
- Números: cobertura de testes, tempo de resposta, custo mensal.
- ADRs e uma seção honesta sobre como você usou AI e como verificou o resultado.

---

## 13. Trabalhando com a AI

- Peça um plano curto antes do código e leia antes de aprovar.
- Uma coisa por vez, cada uma no ar.
- Rode você mesmo: `cargo fmt --check`, `cargo clippy -- -D warnings`, `cargo test`.
- Quando o compilador reclamar de ownership ou lifetimes, peça a **explicação**, não só a correção.
- Atenção redobrada em: login, recuperação de senha, datas e fusos, filtros por usuário.
- Biblioteca nova? Pergunte por quê e quais são as alternativas.

## 14. Cuidados gerais

- **Custos:** a meta é não gastar do próprio bolso além do domínio depois do primeiro ano. O IPv4 sai do crédito do AI Pro; sem a assinatura, você paga por ele. Acompanhe o faturamento e mantenha o alerta, que avisa mas não limita o gasto.
- **Segredos:** nunca no repositório; só em variáveis de ambiente e nos *secrets* do GitHub. Se um segredo vazar no Git, apagar o arquivo não basta: troque o segredo.
- **Dados de terceiros:** guarde o mínimo (só o e-mail). Tenha exclusão de conta. Em testes, use dados falsos.

## 15. Decisões

Todas em [`DECISOES.md`](DECISOES.md): em vigor, em aberto (com o item em que precisam ser resolvidas) e histórico. Ao decidir algo, registre lá.

## 16. Glossário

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
