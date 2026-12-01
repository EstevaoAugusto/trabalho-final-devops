job "ecommerce-service" {
  datacenters = ["dc1"]
  type        = "service"

  group "api" {
    count = 1

    network {
      port "http" {
        static = 8000
        to     = 8000
      }
    }

    task "ecommerce-api" {
      driver = "docker"

      config {
        image = "ghcr.io/<SEU_USUARIO_GITHUB>/ecommerce-service:latest"
        ports = ["http"]
      }

      env {
        PORT = "8000"
      }

      resources {
        cpu    = 300
        memory = 256
      }

      service {
        name     = "ecommerce-service"
        port     = "http"
        provider = "nomad"

        check {
          type     = "http"
          path     = "/docs"
          interval = "10s"
          timeout  = "2s"
        }
      }
    }
  }
}
