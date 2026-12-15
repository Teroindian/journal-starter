# The repo already exists (created by hand in Containerization step 7).
# The import block brings it under Terraform without recreating it.
import {
  to = aws_ecr_repository.journal_api
  id = "journal-api"
}

resource "aws_ecr_repository" "journal_api" {
  name                 = "journal-api"
  image_tag_mutability = "MUTABLE" # the build job moves the latest tag
  force_delete         = true      # lets terraform destroy remove it with its images
}