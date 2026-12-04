# AGENTS.md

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
- Hospedagem: **Google Cloud**, VM `e2-micro` (x86_64, 1 GB) em `us-east1` (Carolina do Sul, a região do free tier mais próxima do Brasil), provisionada com Terraform em `infra/`. O free tier cobre a VM e o disco; o que se paga é o IPv4 público (~US$ 3,65/mês), coberto pelo crédito mensal de US$ 10 do Google AI Pro. Só este projeto roda na VM. Guia: `infra/GUIA.md`. Plano de execução em `docs/PROXIMOS_PASSOS.md`.

## 3. Escopo do MVP (v1)

Dentro do escopo:
- Cadastro, login, logout e recuperação de senha por e-mail.
- Troca de senha estando logado (pede a senha atual; desconecta as outras sessões).
- **Confirmação de e-mail:** o site só envia lembretes para um e-mail confirmado pelo dono (link enviado por e-mail). Evita mandar e-mail para quem não pediu.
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
infra/                     # Terraform do Google Cloud e GUIA.md (fora do workspace Cargo)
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
  - **Não manter o Neon acordado à toa:** acordado 24 h, ele gasta ~182 CU-horas/mês (na menor máquina, 0,25 CU) e o Free dá 100; ao estourar, o banco para até o mês seguinte. Por isso: `/health` **não** toca no banco (é a rota do monitor de disponibilidade, que chama com frequência); `/health/db` checa o banco e só o `deploy.sh` a chama; a limpeza de sessões expiradas do `tower-sessions` roda em intervalo de horas, não minutos; nada no app consulta o banco em laço; por garantia, o pool fecha conexões ociosas (`min_connections` 0 e `idle_timeout` abaixo de 5 min).
  - Pool com `acquire_timeout` de ~10 s e uma retentativa: o Neon Free suspende após 5 min ocioso e a primeira consulta depois disso demora algumas centenas de milissegundos a mais. Aceitável; só não pode virar erro para o usuário.
- Senhas: crate `argon2` (Argon2id). Sessões: `tower-sessions` com armazenamento no Postgres, cookie `httpOnly`, `Secure`, `SameSite=Lax`.
- SRS: crate `fsrs`. Não implementar o algoritmo à mão, só encapsulá-lo em `srs-core`.
- Validação: `serde` + `validator`. Erros: `thiserror` (bibliotecas) e `anyhow` (binário). Logs: `tracing`.
- E-mail: Resend (API HTTP via `reqwest`) ou SMTP com `lettre`.
- Testes: `cargo test`, `#[sqlx::test]` para banco, e Playwright para o fluxo ponta a ponta.
- CI: GitHub Actions. Entrega: Docker multi-stage, imagem `linux/amd64`.

### Performance (bem feito, sem truques)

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

## 6. Custos (meta: R$ 0 do próprio bolso, sem pagamento de ativação; o IPv4 sai do crédito mensal do Google AI Pro)

| Peça | Opção gratuita | Observações (verificar antes de depender) |
|---|---|---|
| Servidor | Google Cloud `e2-micro` (x86_64, 1 GB, `us-east1`) | Free tier: horas de uma `e2-micro` por mês, 30 GB de disco **padrão** (`pd-standard`) e 1 GB de saída de rede a partir da América do Norte (exceto China e Austrália). Uma segunda VM não é grátis. |
| IPv4 público | Crédito do Google AI Pro (US$ 10/mês) | ~US$ 3,65/mês em uso (US$ 0,005/h). IP reservado e não anexado custa mais: reservar só junto com a VM e liberar se ela for apagada. O crédito precisa ser resgatado (Developer Program + conta de faturamento) e cada parcela vence em 1 ano. Em 29/11/2026, Billing → Credits mostrava o escopo como "all of Google Cloud Platform and Google Maps APIs", o que inclui o Compute Engine. Falta conferir, no primeiro relatório de faturamento, qual crédito (teste grátis ou AI Pro) é consumido primeiro. |
| Banco | Neon Free | 1 GB por projeto e 100 CU-horas/mês; suspende após 5 min ocioso (primeira consulta ~centenas de ms mais lenta, aceitável). Branches por PR úteis para testes. Criar o projeto na região **mais próxima da VM** (provavelmente AWS `us-east-1`, N. Virginia; confirmar no plano Free), porque a latência VM↔banco pesa mais que a latência até o usuário. |
| E-mail | Resend Free | 3.000 e-mails/mês e 100/dia, 1 domínio. Equivale a ~100 pessoas recebendo lembrete diário. |
| Domínio | Pack de estudante do GitHub | 1 ano grátis por parceiros (ex.: .me, .tech). Conferir a oferta atual. Depois, domínios custam algo como R$ 40-60/ano. |
| HTTPS | Caddy na VM (Let's Encrypt) | Automático. |
| CI | GitHub Actions | Gratuito em repositório público. |

Regras: nunca ligar cartão em um provedor sem alarme de orçamento. Não colocar dados reais de terceiros em ambientes de teste.
- Acompanhar o gasto e o saldo do crédito em Billing (Reports e Credits). Criar um orçamento de US$ 5/mês com alertas, calculado **sem descontar os créditos**. O alerta só avisa; não limita o gasto.
- Se a assinatura do Google AI Pro acabar, a VM continua no free tier, mas o IPv4 passa a ser cobrado.
- Não existe pagamento obrigatório de US$ 5: esse pré-pagamento é só da Gemini API (AI Studio). Ele não paga a VM e não é exigido para resgatar o crédito (confirmado em 29/11/2026).
- A conta de faturamento está no **teste grátis** (US$ 300, expira em 28/02/2027). Fazer o **Upgrade** para conta paga antes dessa data, senão os recursos são parados e depois apagados. Com a conta paga, o que passar dos créditos e do free tier vai para o cartão.

## 7. Modelo de dados (rascunho)

- `users`: id, email (único), email_verified_at, password_hash, timezone, reminder_hour, reminders_enabled, created_at.
- `email_verifications`: user_id, token_hash, expires_at, used_at.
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
- Infra: SSH só com chave (sem senha) e liberado no firewall da VPC apenas para o IP do dono; 80/443 abertos; todo o resto fechado. `ufw` ligado na VM.
- Nunca versionar `*.tfstate*`, `*.tfvars` com segredos, `*.pem` nem chaves JSON de service account. O ID do projeto não é segredo, mas não vale divulgar sem necessidade.
- Antes de qualquer `terraform apply`, ler o `plan` completo; atenção a `destroy` e `forces replacement`.

## 10. Plano em mini-projetos (online desde o dia 1; com AI; estimativa para Rust, ~1,3-1,5x o equivalente em TypeScript)

Cada mini-projeto termina **em produção**, com algo que dá para ver no site.

| # | Entrega (já online ao final) | Dias |
|---|---|---|
| 0 | Esqueleto no ar: workspace Cargo, rota `/health` e página inicial, Docker, VM no Google Cloud (Terraform), Caddy com HTTPS, domínio, CI (fmt, clippy, test) e deploy automático no push para a `main` | 3-4 |
| 1 | Banco conectado: Neon, migrações SQLx rodando no deploy, rota `/health/db` checando o banco | 1-2 |
| 2 | Auth: cadastro, login, logout, troca de senha logado, sessão, CSRF, rate limit | 3-4 |
| 3 | Itens e perguntas: CRUD, parser de colagem em massa e pré-visualização | 4 |
| 4 | Revisão: fila do dia, responder, autoavaliar, reagendar (`fsrs`) | 4 |
| 5 | Lembretes: confirmação de e-mail, subcomando, e-mail diário só para e-mail confirmado, idempotência, retentativas, timer no servidor (inclui SPF/DKIM/DMARC) | 3-4 |
| 6 | Recuperação de senha por e-mail | 2 |
| 7 | Observabilidade e backup: logs com `tracing`, alerta simples de erro, backup do banco, rollback testado | 2 |
| 8 | Trait `CardType` e `Registry` (extrair o `generic` para dentro deles) | 3 |
| 9 | Portfólio: README, diagrama, ADRs, vídeo curto de demo | 1 |

Detalhamento do item 0 (esqueleto no ar), nesta ordem:
1. Provisionar com Terraform (`infra/`): VPC, sub-rede e firewall (SSH só do IP do dono; 80/443 abertos); depois, a VM `e2-micro` com Ubuntu 24.04 amd64, disco `pd-standard` de 30 GB e IP público estático. Criar o alerta de orçamento no Billing antes do primeiro `apply`.
2. Criar o repositório no GitHub (público), com `.gitignore` (incluindo `.env`), `.env.example`, `.gitattributes` e README inicial. Sem proteção da `main` exigindo o CI: o push é direto na `main`, e o que protege a produção é o deploy só acontecer com o CI verde.
3. Workspace Cargo com Axum: página inicial e rota `/health`, com testes.
4. `Dockerfile` multi-stage que gera a imagem final enxuta.
5. Workflow do CI: `fmt`, `clippy`, `test`, `audit`; e build da imagem `linux/amd64` publicada no ghcr.io.
6. Na VM (via cloud-init): criar um **swap de 1–2 GB** (a VM tem 1 GB de RAM), ligar o `ufw`, ativar atualizações automáticas de segurança, instalar Docker e Caddy; portas 80 e 443 liberadas no firewall da VPC e no `ufw`.
7. Domínio: apontar o DNS para o IP da VM e confirmar o certificado HTTPS automático.
8. Deploy automático por **pull**: após o CI passar na `main`, ele publica a imagem no ghcr.io; a VM busca a imagem nova (timer do systemd ou Watchtower) e reinicia o contêiner, **mantendo a tag anterior** para rollback. Assim o firewall não precisa liberar SSH para o GitHub Actions (que não tem IP fixo).
9. Verificar `https://<domínio>/health` no ar.

Primeira meta: terminar do 0 ao 6 (~20-24 dias; a recuperação de senha entra no MVP porque reaproveita o e-mail e o token do item 5) e usar de verdade por uma semana antes de ir adiante. O item 0 é o mais trabalhoso por reunir infra pela primeira vez, mas é o que mais ensina e o que torna todo o resto mais rápido.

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
- **Ensinar a fazer, em vez de só fazer.** Tudo o que fizer sentido eu escrever à mão para aprender a tecnologia (comandos de terminal, Terraform, Rust, Docker, SQL, CI, configuração de DNS etc.), me ensinar como fazer: explicar o passo a passo, o que cada comando ou bloco faz e por quê, e deixar eu executar ou escrever. Não ir lá e fazer por mim, **exceto se eu pedir** explicitamente ("faz pra mim", "pode escrever"). Em caso de dúvida se algo é para eu fazer ou para você fazer, perguntar.
- **Datar o progresso.** Ao marcar um item como feito (`[x]`) em `infra/GUIA.md` ou `docs/PROXIMOS_PASSOS.md`, acrescentar a data no fim da linha, no formato `(feito em DD/MM/AAAA)`, só para controle. Itens já marcados sem data ficam como estão; não inventar datas passadas.
- **Respostas curtas, com insight.** Ir direto ao resultado, sem papo e sem recapitular. Quando houver algo que valha aprender, fechar com **um** bloco `★ Insight` de no máximo 2 linhas. Detalhar só quando eu pedir ("explica mais") ou em segurança e SRS.
- **Docs só com o que é do projeto.** Em `docs/` e `infra/GUIA.md` entram etapas, decisões e pendências reais. Não registrar assuntos laterais: perguntas minhas para resolver algo pontual, limpezas avulsas, curiosidades do console, histórico de como um problema foi achado. Se eu tiver dúvida se algo é importante, perguntar antes de escrever.
- Em partes de segurança e de SRS, explicar com mais detalhe.
- Em caso de dúvida de produto (por exemplo: a resposta de referência é obrigatória?), perguntar em vez de assumir.
- Não mexer em `srs-core` para acomodar um módulo específico. Se parecer necessário, parar e discutir.
- **Terraform:** nunca rodar `terraform apply` nem `terraform destroy` sem eu pedir. Mostrar o `plan` e explicar o que ele cria, altera ou destrói. Uma coisa de cada vez (rede, depois VM, depois o resto). Explicar cada bloco novo, porque o objetivo é aprender. Informar o custo mensal estimado em reais de qualquer recurso novo. Não mexer em `infra/` sem avisar, e nunca commitar o estado (`*.tfstate*`).

## 13. Ambiente de desenvolvimento (Arch Linux, x86)

Máquina de desenvolvimento: **Arch Linux nativo, x86_64** (zsh). Produção: **VM x86_64 no Google Cloud**. Mesmo com a arquitetura igual, o **binário de produção é gerado pelo CI**, nunca na minha máquina.

Regras do ambiente:
- O repositório fica em `~/Projects/synapSRS`.
- Pacotes do sistema pelo `pacman` (repositório `extra`). Rust pelo `rustup` (não o pacote `rust` do Arch), para fixar a versão e ter `clippy`/`rustfmt` iguais aos do CI.
- `.gitattributes` com `* text=auto eol=lf`, para manter fim de linha LF para quem clonar em outro sistema.
- Docker Engine nativo (pacote `docker` + `docker-buildx` + `docker-compose`), com o serviço do systemd ligado. Usado para o Postgres local e para conferir a imagem.
- Arch é *rolling release*: antes de investigar um erro estranho de build, conferir se não foi uma atualização recente (`pacman -Syu` e `rustup update`).
- Desenvolvimento no dia a dia: `cargo run` direto em x86. Não depender de emulação ARM localmente.

Ferramentas a instalar: `rustup` (stable, com `clippy` e `rustfmt`), `sqlx-cli`, `cargo-audit`, `cargo-deny`, `cargo-watch` (opcional), `git`, `gh`, Docker, `terraform`, `google-cloud-cli` (AUR). Passo a passo de instalação em `infra/GUIA.md` (seção 0).

Build: o CI compila nativo em x86_64 (`ubuntu-latest`) e publica só `linux/amd64` (ver `docs/adr/0004-hospedagem-google-cloud.md`).

Cuidados de portabilidade:
- Preferir crates em Rust puro. Usar `rustls`, nunca OpenSSL. Conferir com `cargo tree -i openssl-sys` que nada o puxa.
- Não escrever código que dependa da arquitetura (`cfg(target_arch)`) nem usar `unsafe` sem ADR.
- Rodar os testes em x86 localmente e no CI.

## 14. Comandos

```
dev:        cargo run -p app
test:       cargo test --workspace
lint:       cargo fmt --check && cargo clippy --workspace -- -D warnings
audit:      cargo audit
db migrate: sqlx migrate run
sqlx cache: cargo sqlx prepare --workspace     # atualizar antes de commitar queries novas
job:        cargo run -p app -- send-reminders
infra:      cd infra && terraform fmt && terraform validate && terraform plan
infra apply: terraform apply        # só com o plan revisado
vm off:     gcloud compute instances stop <vm> --zone us-east1-b   # disco e IP continuam existindo (o IP pode custar mais)
vm on:      gcloud compute instances start <vm> --zone us-east1-b
```

(ajustar após o setup)

## 15. Decisões em aberto

Já decidido: nome do produto **synapSRS** (repositório `JoaoPedroCS/synapSRS`, domínio `synapsrs.me`); chave SSH ECDSA P-384 (`id_ecdsa_gcp`, uma chave por aparelho); hospedagem no Google Cloud (`e2-micro`, `us-east1`); imagem só `linux/amd64`; usar crates maduros (Argon2 + `tower-sessions`, sem framework de auth), não escrever tudo à mão.

- Resposta de referência obrigatória ou opcional? (rascunho: opcional)
- Lembrete uma vez por dia ou também um resumo semanal?
- Deploy: **pull** na VM (timer ou Watchtower) está recomendado, porque o firewall só libera SSH para o IP do dono e o GitHub Actions não tem IP fixo. Confirmar.
- Região do Neon: perto da VM (provavelmente AWS `us-east-1`). Confirmar no plano Free.
- Fuso e horário do lembrete: escolhidos no cadastro ou detectados pelo navegador?
- Askama ou Maud para templates?
- O título do `README.md` ainda diz `# SRS`: passa a `synapSRS`?
- Acesso SSH fora de casa: manter o firewall por IP ou adotar o IAP (troca a regra "SSH só do IP do dono")?
- O usuário `deploy` entra no grupo `docker` (equivale a root) ou o deploy usa outro mecanismo?
