# SRS

Site de estudo com **repetição espaçada**, escrito em Rust. Você registra o que aprendeu, cola perguntas sobre aquilo, e o site decide quando cada uma deve ser revisada, mandando um lembrete por e-mail no dia certo.

> Em construção. O site vai ao ar antes de ter funcionalidades, e cada feature entra em produção em passos pequenos.

## Stack

Rust (Axum, Tokio, Askama, HTMX), PostgreSQL (Neon) com SQLx, algoritmo FSRS, e-mail via Resend. Infra no Google Cloud provisionada com Terraform (VM `e2-micro`, 1 GB, `us-east1`), Docker, Caddy com HTTPS e CI/CD no GitHub Actions.

## Estrutura

```
crates/         código Rust (srs-core, modules, app) — em breve
infra/          Terraform do Google Cloud (ver infra/GUIA.md)
docs/           plano de próximos passos e decisões (DECISOES.md)
AGENTS.md       decisões e regras do projeto
```

## Desenvolvimento

Ainda não há código. Quando o workspace Cargo e o `.env.example` existirem:

```bash
cp .env.example .env
cargo run -p app
```

Plano completo em [`docs/PROXIMOS_PASSOS.md`](docs/PROXIMOS_PASSOS.md).
