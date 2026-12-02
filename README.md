# Trabalho Final - CI/CD de Microsserviço

Projeto desenvolvido para o trabalho final da disciplina de DevOps. Ele contém um microsserviço de e-commerce em Python/FastAPI e um pipeline de CI/CD no GitHub Actions com testes, geração e publicação da imagem Docker e validação dos manifestos de Kubernetes e Nomad.

Repositório: https://github.com/EstevaoAugusto/trabalho-final-devops

Desenvolvido por:

- Estevão Augusto da Fonseca Santos
- João Pedro dos Reis Moura

## Microsserviço

O **E-commerce Service** é uma API REST para cadastro e consulta de produtos e para criação e cancelamento de pedidos. O serviço utiliza SQLite por padrão e pode ser configurado para PostgreSQL por meio da variável `DATABASE_URL`.

### Tecnologias

- Python 3.12 e FastAPI
- SQLAlchemy 2 e Pydantic
- SQLite local ou PostgreSQL
- Pytest e TestClient
- Docker e Docker Compose
- GitHub Actions
- GitHub Container Registry (GHCR)
- Kubernetes
- HashiCorp Nomad

### Funcionalidades

- Cadastro, consulta, atualização e remoção de produtos
- Busca de produtos por nome e paginação
- Controle de estoque
- Criação e consulta de pedidos
- Cancelamento de pedidos com devolução das unidades ao estoque
- Health check da aplicação
- Documentação OpenAPI/Swagger

## Endpoints

| Método | Rota | Descrição |
|---|---|---|
| `GET` | `/health` | Verifica o estado da aplicação |
| `GET` | `/docs` | Exibe a documentação interativa Swagger UI |
| `POST` | `/products` | Cria um produto |
| `GET` | `/products` | Lista produtos; aceita `search`, `skip` e `limit` |
| `GET` | `/products/{id}` | Consulta um produto |
| `PATCH` | `/products/{id}` | Atualiza um produto |
| `DELETE` | `/products/{id}` | Remove um produto |
| `POST` | `/orders` | Cria um pedido e atualiza o estoque |
| `GET` | `/orders` | Lista pedidos; aceita `customer_email`, `skip` e `limit` |
| `GET` | `/orders/{id}` | Consulta um pedido |
| `POST` | `/orders/{id}/cancel` | Cancela um pedido e devolve o estoque |

Exemplo de criação de produto:

```bash
curl -X POST http://localhost:8000/products \
  -H "Content-Type: application/json" \
  -d '{"name":"Camiseta","description":"Camiseta DevOps","price":"49.90","stock":10}'
```

Exemplo de criação de pedido:

```bash
curl -X POST http://localhost:8000/orders \
  -H "Content-Type: application/json" \
  -d '{"customer_email":"cliente@email.com","items":[{"product_id":1,"quantity":2}]}'
```

## Estrutura do projeto

```text
.
├── .github/workflows/ci-cd.yml  # Pipeline de teste, build e deploy
├── ecommerce-service/
│   ├── app/
│   │   ├── routers/             # Rotas de produtos e pedidos
│   │   ├── database.py
│   │   ├── main.py
│   │   ├── models.py
│   │   └── schemas.py
│   ├── tests/                   # Testes automatizados com Pytest
│   ├── Dockerfile
│   ├── docker-compose.yml
│   └── requirements.txt
├── k8s/
│   ├── deployment.yaml
│   └── service.yaml
├── nomad/
│   └── ecommerce-service.nomad.hcl
├── descricao_do_trabalho.md
└── README.md
```

## Executando localmente

Pré-requisitos: Python 3.12 ou compatível e `pip`.

```bash
cd ecommerce-service

python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

uvicorn app.main:app --reload
```

A API fica disponível em `http://localhost:8000`, o health check em `http://localhost:8000/health` e a documentação em `http://localhost:8000/docs`.

## Testes

Os testes cobrem health check, CRUD de produtos, validações, criação de pedidos, estoque insuficiente, produto inexistente, cancelamento e filtros.

```bash
cd ecommerce-service
pytest -v
```

## Docker

Para executar somente a API com SQLite:

```bash
cd ecommerce-service
docker build -t ecommerce-service .
docker run --rm -p 8000:8000 ecommerce-service
```

A imagem Docker usa usuário não-root e possui um `HEALTHCHECK` que consulta `/health`.

Para executar a API com PostgreSQL:

```bash
cd ecommerce-service
docker compose up --build
```

O Docker Compose cria o banco PostgreSQL 16 e a API, configurando a variável `DATABASE_URL` automaticamente.

## Pipeline CI/CD

O workflow [.github/workflows/ci-cd.yml](.github/workflows/ci-cd.yml) é acionado por `push` e `pull_request` na branch `main`.

### 1. Teste

- Faz checkout do repositório
- Configura Python 3.11
- Instala as dependências
- Executa `pytest -v`

### 2. Build

Executado somente em `push` na `main`:

- Autentica no GitHub Container Registry
- Constrói a imagem Docker
- Publica as tags `latest` e com o SHA do commit
- A imagem é publicada como `ghcr.io/estevaoaugusto/ecommerce-service`

### 3. Deploy

O job de deploy valida os artefatos de infraestrutura:

- Executa validação cliente dos manifestos Kubernetes
- Instala o CLI do Nomad
- Valida o arquivo de job do Nomad

Atualmente esta etapa representa a validação dos manifestos no pipeline. A aplicação em execução em um cluster depende da existência/configuração de Kubernetes ou Nomad no ambiente de destino.

O workflow utiliza `GITHUB_TOKEN` para publicar no GHCR; não é necessário cadastrar um token adicional para o GHCR nesse fluxo. Caso o pacote seja privado, o cluster também precisa de credenciais para puxar a imagem.

## Kubernetes

Os manifestos estão em [k8s/](k8s/).

- `deployment.yaml`: Deployment com duas réplicas, probes HTTP e limites de recursos
- `service.yaml`: Service do tipo `NodePort`, exposto na porta `30080`

Validação:

```bash
kubectl apply --dry-run=client -f k8s/deployment.yaml
kubectl apply --dry-run=client -f k8s/service.yaml
```

Aplicação em um cluster configurado:

```bash
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl get pods
kubectl get service ecommerce-service
```

O manifesto Kubernetes e o job Nomad devem usar o mesmo usuário e nome de imagem publicados pelo workflow:

```text
ghcr.io/estevaoaugusto/ecommerce-service:latest
```

## Nomad

O job está em [nomad/ecommerce-service.nomad.hcl](nomad/ecommerce-service.nomad.hcl). Ele define um service, uma tarefa Docker, recursos de CPU/memória, porta HTTP e health check em `/docs`.

Validação:

```bash
nomad job validate nomad/ecommerce-service.nomad.hcl
```

Execução em um cluster Nomad configurado:

```bash
nomad job run nomad/ecommerce-service.nomad.hcl
nomad job status ecommerce-service
```

Antes do deploy, substitua o valor de placeholder da imagem no job pelo endereço real publicado no GHCR.

## Configuração

Variável suportada pela API:

| Variável | Padrão | Exemplo |
|---|---|---|
| `DATABASE_URL` | `sqlite:///./ecommerce.db` | `postgresql+psycopg://ecommerce:ecommerce@db:5432/ecommerce` |

Não inclua credenciais reais no repositório. Para outros ambientes, utilize secrets ou variáveis gerenciadas pelo GitHub Actions, Kubernetes ou Nomad.

## Entrega do trabalho

O conteúdo deste repositório atende aos artefatos solicitados:

- Microsserviço backend em Python/FastAPI
- Pipeline com etapas de teste, build e deploy
- Build e publicação da imagem Docker no GHCR
- Manifestos de Deployment e Service para Kubernetes
- Job para execução no Nomad
- Testes automatizados
- Vídeo explicativo do pipeline e das etapas

Data limite definida no trabalho: 03/12/2026, às 23h59.

## Licença

Este projeto está licenciado sob a licença MIT. Consulte [LICENSE](LICENSE).
