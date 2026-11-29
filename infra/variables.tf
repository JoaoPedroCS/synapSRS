variable "project_id" {
  type        = string
  description = "ID do projeto no Google Cloud."
}

variable "region" {
  type        = string
  description = "Região do free tier mais próxima do Brasil."
  default     = "us-east1"
}

variable "zone" {
  type    = string
  default = "us-east1-b"
}

variable "allowed_ssh_cidr" {
  type        = string
  description = "IP autorizado a acessar a porta 22. Ex.: 203.0.113.10/32"

  validation {
    condition     = can(cidrhost(var.allowed_ssh_cidr, 0)) && endswith(var.allowed_ssh_cidr, "/32")
    error_message = "Informe um único endereço IPv4 terminado em /32."
  }
}
