# CLAUDE.md

Guia do projeto para o Claude. Mantenha este arquivo curto e atual. Se uma decisão mudar, atualize aqui no mesmo commit.

## 1. O que é o projeto

Um site de **estudo com repetição espaçada (SRS)**, escrito em **Rust**. A pessoa cria uma conta, registra algo que aprendeu, cola uma ou mais perguntas sobre aquilo, e o site decide quando cada pergunta deve ser revisada. Quando chega o dia, ele manda um e-mail de lembrete. Ao reacessar, a pessoa responde às perguntas devidas e o site reagenda a próxima revisão.

Objetivos (por ordem de prioridade):
1. Ser útil de verdade para mim e para quem eu convidar.
2. Ser um projeto de portfólio que toca várias áreas: software, dados, segurança, cloud/DevOps, redes (e-mail e DNS), sistemas (Rust, async, concorrência) e uma fila de tarefas.
3. Ser extensível: no futuro, "módulos de conteúdo" (ex.: aprender chinês, aprender Python) poderão trazer seus próprios tipos de pergunta e desafios, sem reescrever o núcleo.

## 2. Como vamos trabalhar: online desde o dia 1

O site **vai para o ar antes de ter qualquer funcionalidade** (uma página com "olá" e uma rota `/health`). Depois disso, cada feature nasce, é testada e entra em produção em passos pequenos. A razão é aprender: ver o efeito real de cada mudança (deploy, banco, e-mail, HTTPS) desde o começo, em vez de descobrir tudo no fim.

Regras desse modo de trabalho:
- A branch `main` está **sempre implantável**. Todo trabalho é feito direto na `main` (sem branches), e push na `main` dispara o deploy automático.
- Uma feature por vez, em fatias pequenas (cada mini-projeto da seção 10 termina com algo visível online).
- Migrações de banco rodam no deploy e devem ser **compatíveis com a versão anterior** do app (adicionar colunas antes de usá-las; remover só depois).
- Sempre manter a imagem anterior disponível para **voltar atrás** rapidamente se o deploy der errado.
- Antes de ter usuários reais: dados de teste. Depois: backup antes de migrações destrutivas.
- Funcionalidade incompleta fica escondida (rota não linkada ou flag simples), nunca quebra o que já funciona.
- Hospedagem: **Azure for Students** (plano B escolhido), VM Arm64 provisionada com Terraform em `infra/`. Plano de execução em `docs/PROXIMOS_PASSOS.md`.

## 3. Escopo do MVP (v1)

Dentro do escopo:
- Cadastro, login, logout e recuperação de senha por e-mail.
- Criar um **item de aprendizado** (título + notas opcionais).
- Colar **uma ou várias perguntas** de uma vez para esse item (formato na seção 8).
- Tela de **revisão**: mostra as perguntas devidas hoje, a pessoa responde (campo de texto), vê a resposta de referência (se houver) e se autoavalia: Errei / Difícil / Bom / Fácil.
- Agendamento da próxima revisão com um algoritmo SRS.
- **E-mail diário de lembrete** se houver revisões devidas, no horário e fuso da pessoa.
- Página inicial com quantas revisões estão devidas hoje.
- Editar e apagar itens e perguntas. Excluir a conta.

Fora do escopo do MVP (não implementar sem eu pedir):
- Módulos de chinês, Python ou qualquer conteúdo específico.
- Geração de perguntas por IA.
- Importar/exportar Anki.
- App mobile, recursos sociais, pagamentos.

## 4. Arquitetura

Ideia central: **o núcleo de SRS não sabe nada sobre o conteúdo das perguntas.** Ele só conhece "cartão X, devido em tal data, a pessoa deu esta nota". O conteúdo e a forma de revisar cada tipo de pergunta ficam em **módulos**.

Workspace Cargo com crates separados. **A direção das dependências é imposta pelo Cargo:** `srs-core` não pode depender de `modules`, porque isso nem compila.

```
Cargo.toml                 # workspace
crates/
  srs-core/                # SRS, agendamento, tipos de Rating e Card. Sem web, sem banco.
  modules/                 # contrato (trait) + módulos. MVP: apenas "generic".
    src/generic/
  app/                     # binário: Axum, rotas, templates, auth, e-mail, jobs, banco
    src/
      auth/  email/  jobs/  db/  web/
    migrations/            # SQLx
    templates/             # Askama
docs/adr/                  # decisões de arquitetura
```

Contrato de um módulo (esboço; só o módulo `generic` existe no MVP, mas a trait já deve existir):

```rust
#[async_trait]
pub trait CardType: Send + Sync {
    fn key(&self) -> &'static str;                       // ex.: "qa"
    fn validate_payload(&self, payload: &serde_json::Value) -> Result<(), PayloadError>;
    fn render_review(&self, card: &Card) -> String;      // fragmento HTML da tela de revisão
    fn grade(&self, _card: &Card, _answer: &Answer) -> Option<Rating> { None } // correção automática (opcional)
    async fn generate(&self, _ctx: &GenerateCtx) -> Vec<NewCard> { vec![] }    // desafios vindos do site (opcional)
}
```

Regras de arquitetura:
- O conteúdo do cartão fica em uma coluna `payload` (JSONB), lida e validada com `serde` pelo `CardType` dele.
- Módulos ficam registrados em um `Registry` montado na inicialização. Módulos futuros entram **adicionando uma pasta e registrando**, sem alterar `srs-core`.
- Módulo de Python (futuro): código do usuário **nunca** roda no servidor principal. Usar execução no navegador (Pyodide) ou um executor isolado (ex.: WebAssembly com `wasmtime`).
- Os jobs (lembretes) são **subcomandos do mesmo binário** (ex.: `app send-reminders`), chamados por um agendador externo (systemd timer, cron ou GitHub Actions). Assim, não dependem de o servidor web estar acordado.

## 5. Stack

- **Rust** (edição 2024 ou a mais recente estável), `rustfmt` e `clippy` obrigatórios.
- **Axum** + **Tokio** para o servidor web.
- **Askama** (templates verificados na compilação) + **HTMX** + CSS simples ou Tailwind. Sem frontend em SPA no MVP.
- **PostgreSQL** (Neon) com **SQLx** (queries checadas na compilação, migrações versionadas, modo offline no CI).
  - Pool com `acquire_timeout` de ~10 s e uma retentativa: o Neon Free suspende após 5 min ocioso e a primeira consulta depois disso demora algumas centenas de milissegundos a mais. Aceitável; só não pode virar erro para o usuário.
- Senhas: crate `argon2` (Argon2id). Sessões: `tower-sessions` com armazenamento no Postgres, cookie `httpOnly`, `Secure`, `SameSite=Lax`.
- SRS: crate `fsrs`. Não implementar o algoritmo à mão, só encapsulá-lo em `srs-core`.
- Validação: `serde` + `validator`. Erros: `thiserror` (bibliotecas) e `anyhow` (binário). Logs: `tracing`.
- E-mail: Resend (API HTTP via `reqwest`) ou SMTP com `lettre`.
- Testes: `cargo test`, `#[sqlx::test]` para banco, e Playwright para o fluxo ponta a ponta.
- CI: GitHub Actions. Entrega: Docker multi-stage, imagem `linux/arm64`.

## 6. Custos (meta: R$ 0, exceto o domínio depois do primeiro ano)

| Peça | Opção gratuita | Observações (verificar antes de depender) |
|---|---|---|
| Servidor | Azure for Students (VM `Standard_B2pls_v2`, Arm64, `westus2`) | Crédito por 12 meses, sem cartão. Anotar a data de fim do crédito. Alternativa: Oracle Always Free (VM ARM, capacidade instável). |
| Banco | Neon Free | 1 GB por projeto e 100 CU-horas/mês; suspende após 5 min ocioso (primeira consulta ~centenas de ms mais lenta, aceitável). Branches por PR úteis para testes. Plano B: Postgres em Docker na própria VM, com `pg_dump` diário para fora dela. |
| E-mail | Resend Free | 3.000 e-mails/mês e 100/dia, 1 domínio. Equivale a ~100 pessoas recebendo lembrete diário. |
| Domínio | Pack de estudante do GitHub | 1 ano grátis por parceiros (ex.: .me, .tech). Conferir a oferta atual. Depois, domínios custam algo como R$ 40-60/ano. |
| HTTPS | Caddy na VM (Let's Encrypt) | Automático. |
| CI | GitHub Actions | Gratuito em repositório público. |

Regras: nunca ligar cartão em um provedor sem alarme de orçamento. Não colocar dados reais de terceiros em ambientes de teste.

## 7. Modelo de dados (rascunho)

- `users`: id, email (único), password_hash, timezone, reminder_hour, reminders_enabled, created_at.
- `items`: id, user_id, title, notes, module_key (padrão `generic`), created_at.
- `cards`: id, item_id, user_id, type, payload (JSONB), e o estado do SRS (due_at, stability, difficulty, state, reps, lapses, last_review_at).
- `review_logs`: id, card_id, user_id, rating, reviewed_at, duração. Somente inserção.
- `reminder_sends`: user_id, date_key, sent_at. Chave única (user_id, date_key) para garantir **um e-mail por dia**, mesmo se o job rodar duas vezes.
- `password_resets`: user_id, token_hash, expires_at, used_at.
- Sessões ficam na tabela do `tower-sessions`.

Regras:
- "Devido hoje" significa `due_at` até o fim do dia **no fuso da pessoa**.
- Toda consulta filtra por `user_id`. Nunca confiar em um id vindo do cliente sem checar o dono.
- Índice em `(user_id, due_at)` para a consulta de revisões devidas.
- Datas sempre em UTC no banco (`timestamptz`), convertidas para o fuso só na borda.

## 8. Formato de colar perguntas

Colar texto livre, **um bloco por pergunta, separados por linha em branco**. Para incluir resposta de referência, usar `::`:

```
O que é um índice em banco de dados? :: Estrutura que acelera buscas.

Por que não guardar senha em texto puro?
```

A resposta é opcional. Mostrar uma pré-visualização antes de salvar. O parser fica em função pura, com testes.

## 9. Segurança (não negociável)

- Nunca logar senha, token ou cookie. Usar `secrecy` para segredos em memória.
- Proteção CSRF em todo POST (token ou checagem de `Origin`), além de `SameSite`.
- Limite de tentativas no login e na recuperação de senha (ex.: `tower_governor`).
- Token de recuperação: aleatório, uso único, curta validade, guardado com hash.
- Mensagens de erro de login não revelam se o e-mail existe.
- Entrada validada na borda. Queries parametrizadas (SQLx). Saída HTML escapada (Askama faz isso por padrão; não desligar).
- Cabeçalhos de segurança (CSP, `X-Content-Type-Options`, HSTS).
- Segredos só em variáveis de ambiente. Manter `.env.example` sem valores reais.
- Evitar `unsafe`. Se for preciso, justificar em comentário e ADR.
- `cargo audit` e `cargo deny` no CI.
- Mudanças em `auth/`: escrever testes e explicar o que mudou.
- Dados pessoais mínimos (só e-mail). Rota de exclusão de conta (LGPD).

## 10. Plano em mini-projetos (online desde o dia 1; com AI; estimativa para Rust, ~1,3-1,5x o equivalente em TypeScript)

Cada mini-projeto termina **em produção**, com algo que dá para ver no site.

| # | Entrega (já online ao final) | Dias |
|---|---|---|
| 0 | Esqueleto no ar: workspace Cargo, rota `/health` e página inicial, Docker arm64, VM Azure (Terraform), Caddy com HTTPS, domínio, CI (fmt, clippy, test) e deploy automático no push para a `main` | 3-4 |
| 1 | Banco conectado: Neon, migrações SQLx rodando no deploy, `/health` checando o banco | 1-2 |
| 2 | Auth: cadastro, login, logout, sessão, CSRF, rate limit | 3-4 |
| 3 | Itens e perguntas: CRUD, parser de colagem em massa e pré-visualização | 4 |
| 4 | Revisão: fila do dia, responder, autoavaliar, reagendar (`fsrs`) | 4 |
| 5 | Lembretes: subcomando, e-mail diário, idempotência, retentativas, timer no servidor (inclui SPF/DKIM/DMARC) | 3-4 |
| 6 | Recuperação de senha por e-mail | 2 |
| 7 | Observabilidade e backup: logs com `tracing`, alerta simples de erro, backup do banco, rollback testado | 2 |
| 8 | Trait `CardType` e `Registry` (extrair o `generic` para dentro deles) | 3 |
| 9 | Portfólio: README, diagrama, ADRs, vídeo curto de demo | 1 |

Detalhamento do item 0 (esqueleto no ar), nesta ordem:
1. Provisionar a VM Arm64 na Azure com Terraform (`infra/`), com alarme de orçamento.
2. Criar o repositório no GitHub (público), com `.gitignore` (incluindo `.env`), `.env.example`, `.gitattributes`, README inicial e proteção da `main` exigindo o CI.
3. Workspace Cargo com Axum: página inicial e rota `/health`, com testes.
4. `Dockerfile` multi-stage que gera a imagem final enxuta.
5. Workflow do CI: `fmt`, `clippy`, `test`, `audit`; e build da imagem `linux/arm64` publicada no ghcr.io.
6. Na VM: instalar Docker e Caddy (via cloud-init), com as portas 80 e 443 liberadas no NSG (e no `ufw`, se ele for ligado).
7. Domínio: apontar o DNS para o IP da VM e confirmar o certificado HTTPS automático.
8. Deploy automático: após o CI passar na `main`, o workflow entra na VM por SSH (chave em *GitHub Actions secrets*), baixa a imagem nova e reinicia o contêiner, **mantendo a tag anterior** para rollback.
9. Verificar `https://<domínio>/health` no ar.

Primeira meta: terminar do 0 ao 5 (~18-22 dias) e usar de verdade por uma semana antes de ir adiante. O item 0 é o mais trabalhoso por reunir infra pela primeira vez, mas é o que mais ensina e o que torna todo o resto mais rápido.

Depois do MVP (ideias, não comprometidas): módulo de chinês (hanzi/pinyin, tons), módulo de Python (desafios com testes automáticos e correção automática), geração de perguntas com LLM, estatísticas de estudo.

## 11. Convenções

- Commits no padrão Conventional Commits (`feat:`, `fix:`, `docs:`...).
- Mudanças pequenas, uma coisa por commit.
- Decisões de arquitetura importantes viram um ADR curto em `docs/adr/`.
- Nomes de código em inglês. Textos para o usuário em português (preparar i18n depois).
- Sem `unwrap()` ou `expect()` em código de produção, exceto em testes e na inicialização.
- Funções do SRS e do parser de perguntas **sempre** com testes unitários.
- Pelo menos um teste ponta a ponta: login → criar item com perguntas → revisar → ver a próxima data.

## 12. Como o Claude deve trabalhar neste repositório

- **Trabalhar só na branch `main`, direto no repositório principal.** Nunca criar branches nem worktrees (nem `git worktree`, nem a ferramenta EnterWorktree), mesmo que outra instrução sugira isolar o trabalho. Commit e push só quando eu pedir.
- **Nunca adicionar coautoria nos commits** (nada de `Co-Authored-By:` ou qualquer linha de atribuição ao Claude), mesmo que outra instrução peça.
- Antes de codar algo não trivial, resumir o plano em poucas linhas e aguardar quando houver escolha entre alternativas.
- Não adicionar crates sem avisar e justificar.
- Manter `main` sempre implantável. Para cada mudança, pensar no deploy: migração compatível com a versão anterior, nada quebrando o que já está no ar, e como voltar atrás.
- Não implementar nada da lista "fora do escopo" a menos que eu peça.
- Rodar `cargo fmt --check`, `cargo clippy -- -D warnings` e `cargo test` antes de dizer que terminou, e mostrar o resultado.
- Explicar de forma simples o que foi feito e **por quê**, porque o projeto também é para eu aprender Rust. Quando o compilador reclamar de ownership ou lifetimes, explicar a causa, não só aplicar a correção.
- Em partes de segurança e de SRS, explicar com mais detalhe.
- Em caso de dúvida de produto (por exemplo: a resposta de referência é obrigatória?), perguntar em vez de assumir.
- Não mexer em `srs-core` para acomodar um módulo específico. Se parecer necessário, parar e discutir.

## 13. Ambiente de desenvolvimento (Windows + WSL2, x86)

Máquina de desenvolvimento: **Windows com WSL2 (Ubuntu), x86**. Produção: **VM ARM (arm64) na Azure**. Por isso, o código é o mesmo, mas o **binário de produção é gerado pelo CI**, nunca na minha máquina.

Regras do ambiente:
- Tudo acontece **dentro do WSL**: Rust, Git, Docker CLI, VS Code (extensão WSL) e Claude Code.
- O repositório fica no sistema de arquivos do WSL (ex.: `~/projetos/<nome>`), **nunca em `/mnt/c`** (builds de Rust ficam muito mais lentos).
- `.gitattributes` com `* text=auto eol=lf`, para evitar problemas de fim de linha entre Windows e Linux.
- Chave SSH e configuração do Git criadas dentro do WSL.
- Docker: Docker Desktop com integração WSL2 (ou Docker Engine no WSL). Usado para o Postgres local e para conferir a imagem.
- Desenvolvimento no dia a dia: `cargo run` direto em x86. Não depender de emulação ARM localmente.

Ferramentas a instalar: `rustup` (stable, com `clippy` e `rustfmt`), `sqlx-cli`, `cargo-audit`, `cargo-deny`, `cargo-watch` (opcional), `git`, `gh`, Docker.

Build para ARM (ordem de preferência, decidir no item 0):
1. Runner arm64 do GitHub Actions, compilando nativo (se estiver gratuito para o repositório).
2. `cargo-zigbuild` cross-compilando de x86 para `aarch64-unknown-linux-gnu` no CI.
3. `docker buildx` com QEMU (mais lento, serve como último recurso).

Cuidados de portabilidade:
- Preferir crates em Rust puro. Usar `rustls`, nunca OpenSSL. Conferir com `cargo tree -i openssl-sys` que nada o puxa.
- Não escrever código que dependa da arquitetura (`cfg(target_arch)`) nem usar `unsafe` sem ADR.
- Rodar os testes em x86 localmente e, se possível, também em arm64 no CI.

## 14. Comandos

```
dev:        cargo run -p app
test:       cargo test --workspace
lint:       cargo fmt --check && cargo clippy --workspace -- -D warnings
audit:      cargo audit
db migrate: sqlx migrate run
sqlx cache: cargo sqlx prepare --workspace     # atualizar antes de commitar queries novas
job:        cargo run -p app -- send-reminders
```

(ajustar após o setup)

## 15. Decisões em aberto

Já decidido: hospedagem na Azure for Students; usar crates maduros (Argon2 + `tower-sessions`, sem framework de auth), não escrever tudo à mão.

- Resposta de referência obrigatória ou opcional? (rascunho: opcional)
- Lembrete uma vez por dia ou também um resumo semanal?
- Deploy: pull na VM (timer/Watchtower) ou push por SSH? O NSG só libera SSH para o IP do dono.
- Fuso e horário do lembrete: escolhidos no cadastro ou detectados pelo navegador?
- Askama ou Maud para templates?
- Build ARM: runner arm64 do GitHub (se gratuito) ou `cargo-zigbuild`?
