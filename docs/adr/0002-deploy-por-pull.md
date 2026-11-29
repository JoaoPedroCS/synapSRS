# ADR 0002: Deploy por pull

- Status: proposto (confirmar no item 0.G)
- Data: 2026-11-21

**Decisão.** O CI publica a imagem no ghcr.io e a própria VM busca a versão nova (timer do systemd ou Watchtower), reinicia o contêiner e guarda a tag anterior para rollback. **Por quê:** o firewall libera SSH só para o IP do dono, e o GitHub Actions não tem IP fixo. O push por SSH exigiria abrir as faixas de IP do GitHub (muitas e mutáveis) ou montar uma VPN como o Tailscale. Com pull, o GitHub não precisa de nenhuma credencial de acesso à VM. **Consequências:** o deploy tem um atraso de até um intervalo do timer; a VM precisa de permissão de leitura no ghcr.io (desnecessária se a imagem for pública); o health check e o rollback automático ficam num script na VM (`deploy.sh`).
