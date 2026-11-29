# SRS

Site de estudo com **repetição espaçada**, escrito em Rust. Você registra o que aprendeu, cola perguntas sobre aquilo, e o site decide quando cada uma deve ser revisada, mandando um lembrete por e-mail no dia certo.

> Em construção. O site vai ao ar antes de ter funcionalidades, e cada feature entra em produção em passos pequenos.

## Stack

Rust (Axum, Tokio, Askama, HTMX), PostgreSQL (Neon) com SQLx, algoritmo FSRS, e-mail via Resend. Infra na Azure provisionada com Terraform (VM Arm64 de 1 GB), Docker (imagem multi-arch arm64/amd64), Caddy com HTTPS e CI/CD no GitHub Actions.

## Estrutura

```
crates/         código Rust (srs-core, modules, app) — em breve
infra/          Terraform da Azure (ver infra/GUIA.md)
docs/           plano de próximos passos; ADRs em docs/adr/
CLAUDE.md       decisões e regras do projeto
```

## Desenvolvimento

Ainda não há código. Quando o workspace Cargo e o `.env.example` existirem:

```bash
cp .env.example .env
cargo run -p app
```

Plano completo em [`docs/PROXIMOS_PASSOS.md`](docs/PROXIMOS_PASSOS.md).
