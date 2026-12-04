# Cargos da área de tecnologia

As áreas que aparecem no checklist de `PROXIMOS_PASSOS.md`. Para cada uma: o que a pessoa faz em geral, a stack usada neste projeto e a mais comum no mercado.

---

## Backend

Escreve a parte do sistema que roda no servidor: regras de negócio, rotas e APIs, acesso ao banco, autenticação e integrações com outros serviços.

- **No projeto:** Rust, Axum, Tokio, SQLx, Askama, `tower-sessions`, Argon2, `fsrs`.
- **No mercado:** Java (Spring), C# (.NET), Python (Django, FastAPI), Node.js (Express, NestJS), Go; APIs REST e GraphQL; filas como RabbitMQ e Kafka.

## Frontend

Constrói o que a pessoa vê e usa no navegador: telas, formulários, interatividade, acessibilidade e desempenho da página.

- **No projeto:** HTML, CSS, HTMX, templates Askama.
- **No mercado:** JavaScript e TypeScript, React, Next.js, Vue, Angular, Tailwind CSS.

## DevOps

Automatiza o caminho do código até a produção: build, testes automáticos, empacotamento, deploy e a infraestrutura onde tudo roda.

- **No projeto:** Git e GitHub, GitHub Actions, Docker, ghcr.io, Terraform, systemd, Caddy, DNS.
- **No mercado:** GitHub Actions, GitLab CI, Jenkins, Docker, Kubernetes, Terraform, Ansible, Helm, Argo CD.

## DevSecOps

DevOps com segurança embutida no processo: checagens automáticas de vulnerabilidades em dependências, código, imagens e configuração, sem depender de uma revisão manual no fim.

- **No projeto:** `cargo audit`, `cargo deny`, segredos fora do repositório, imagem com usuário não-root.
- **No mercado:** Snyk, Trivy, Dependabot, SonarQube, Semgrep, HashiCorp Vault.

## SRE (Site Reliability Engineering)

Mantém o sistema no ar e confiável: monitora, define metas de disponibilidade e tempo de resposta, responde a incidentes, faz rollback e testa backups.

- **No projeto:** `/health` e `/health/db`, rollback no `deploy.sh`, `tracing`, monitor de disponibilidade, `pg_dump`, k6.
- **No mercado:** Prometheus, Grafana, Datadog, OpenTelemetry, PagerDuty, Kubernetes, k6.

## Cloud

Projeta e opera recursos em provedores de nuvem: máquinas virtuais, redes, armazenamento, permissões e serviços gerenciados.

- **No projeto:** Google Cloud (Compute Engine, VPC, firewall), `gcloud`, Terraform.
- **No mercado:** AWS (o mais usado), Azure, Google Cloud; certificações de cada provedor.

## FinOps

Acompanha e controla o gasto com nuvem: orçamentos, alertas, escolha do recurso mais barato que atende e cortes de desperdício.

- **No projeto:** Billing do Google Cloud (orçamento, alertas, créditos), free tier, escolha da `e2-micro` e do `pd-standard`.
- **No mercado:** consoles de custo da AWS, Azure e Google Cloud, Kubecost, Infracost, CloudHealth.

## DBA (administrador de banco de dados)

Cuida do banco de dados: modelagem, índices e desempenho das consultas, migrações, backup e restauração, acesso e segurança dos dados.

- **No projeto:** PostgreSQL (Neon), migrações do SQLx, índices conferidos com `EXPLAIN`, `pg_dump`.
- **No mercado:** PostgreSQL, MySQL, SQL Server, Oracle, MongoDB, Redis; serviços gerenciados como AWS RDS.

## Redes

Garante que os computadores se encontrem e conversem com segurança: endereços IP, DNS, firewalls, roteamento, certificados e entrega de e-mail.

- **No projeto:** VPC e sub-rede, firewall da VPC e `ufw`, IPv4 estático, DNS (`A`, `CNAME`), HTTPS com Let's Encrypt, SPF, DKIM e DMARC.
- **No mercado:** TCP/IP, DNS, Cisco, Juniper, Cloudflare, VPNs (WireGuard), redes de nuvem (VPC).

## Segurança

Protege o sistema e os dados contra ataques e vazamentos: autenticação, controle de acesso, proteção da aplicação, revisão de riscos e resposta a incidentes.

- **No projeto:** Argon2id, sessões com cookie seguro, CSRF, limite de tentativas, tokens de uso único, cabeçalhos HSTS e CSP, SSH só com chave.
- **No mercado:** OWASP Top 10, Burp Suite, OAuth 2.0 e OpenID Connect, SIEMs (Splunk), testes de invasão.

## Arquitetura de software

Define como o sistema se divide em partes e como elas conversam, pensando no longo prazo: o que pode mudar sem reescrever o resto. Registra as decisões e os porquês.

- **No projeto:** workspace Cargo com crates separados, trait `CardType` e `Registry`, ADRs em `docs/DECISOES.md`.
- **No mercado:** padrões (camadas, hexagonal, microsserviços), DDD, diagramas C4, ADRs.
