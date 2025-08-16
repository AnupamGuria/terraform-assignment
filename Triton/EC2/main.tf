terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region     = "ap-south-1"
  access_key = var.access_key
  secret_key = var.secret_key
}

#instance cration
resource "aws_instance" "monoserver" {
  ami           = "ami-0f918f7e67a3323f0"  # ubantu
  instance_type = "t3.micro"
  key_name      = "devops-guriaa"          # AWS key pair name
  vpc_security_group_ids  = ["sg-0a0aa00abe4e36b89"] # Replace with your SG ID

  tags = {
    Name = "terraform-devops-server"
  }
}

#Missing resource in Terraform config → Terraform destroys it.
#Either import it, remove it from state, or add it back to the config.


#instance cration
resource "aws_instance" "backendtf" {
  ami           = "ami-0f918f7e67a3323f0"  # ubantu
  instance_type = "t3.micro"
  key_name      = "devops-guriaa"          # AWS key pair name
  vpc_security_group_ids  = ["sg-0a0aa00abe4e36b89"] # Replace with your SG ID

  tags = {
    Name = "backend-flask-server"
  }
}

#instance cration
resource "aws_instance" "frontendtf" {
  ami           = "ami-0f918f7e67a3323f0"  # ubantu
  instance_type = "t3.micro"
  key_name      = "devops-guriaa"          # AWS key pair name
  vpc_security_group_ids  = ["sg-0a0aa00abe4e36b89"] # Replace with your SG ID

  tags = {
    Name = "frontend-express-server"
  }
}

