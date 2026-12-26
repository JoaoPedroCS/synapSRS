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
