########################################################
# VPC, Subnets, Internet Gateway
########################################################
resource "aws_vpc" "main_vpc" {
  cidr_block = "10.0.0.0/16"
}

resource "aws_subnet" "subnet1" {
  vpc_id            = aws_vpc.main_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "ap-south-1a"
}

resource "aws_subnet" "subnet2" {
  vpc_id            = aws_vpc.main_vpc.id
  cidr_block        = "10.0.5.0/24"
  availability_zone = "ap-south-1b"
}

resource "aws_internet_gateway" "vpc_gateway" {
  vpc_id = aws_vpc.main_vpc.id
}

data "aws_route_tables" "main" {
  filter {
    name   = "vpc-id"
    values = [aws_vpc.main_vpc.id]
  }
  filter {
    name   = "association.main"
    values = ["true"]
  }
}

resource "aws_route" "default_internet_route" {
  route_table_id         = data.aws_route_tables.main.ids[0]
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.vpc_gateway.id
}

########################################################
# Security Group
########################################################
resource "aws_security_group" "allow_ntw" {
  name   = "allow_ntw"
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 5000
    to_port     = 5000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

########################################################
# ECR Repositories
########################################################
resource "aws_ecr_repository" "frontend_image" {
  name                 = "frontend"
  image_tag_mutability = "MUTABLE"
}

resource "aws_ecr_repository" "backend_image" {
  name                 = "backend"
  image_tag_mutability = "MUTABLE"
}

########################################################
# ECS Cluster
########################################################
resource "aws_ecs_cluster" "TelosCluster" {
  name = "Telos"
}

########################################################
# ALB
########################################################
resource "aws_security_group" "lb_sg" {
  name   = "lb_sg"
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_lb" "test" {
  name               = "test-lb-tf"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.lb_sg.id]
  subnets            = [aws_subnet.subnet1.id, aws_subnet.subnet2.id]
}

resource "aws_lb_target_group" "backend_tg" {
  name        = "backend-tg"
  port        = 5000
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main_vpc.id
  target_type = "ip"
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.test.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend_tg.arn
  }
}

########################################################
# ECS Task Definition (Frontend + Backend)
########################################################
resource "aws_ecs_task_definition" "service" {
  family                   = "Telos-app"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "1024"
  memory                   = "3072"
  execution_role_arn       = "arn:aws:iam::470892538344:role/ECS-ECR-role"

  container_definitions = jsonencode([
    {
      name      = "frontend"
      image     = "${aws_ecr_repository.frontend_image.repository_url}:latest"
      essential = true
      environment = [
        {
          name  = "BACKEND_URL"
          value = "http://${aws_lb.test.dns_name}/submit"
        }
      ]
      portMappings = [
        { containerPort = 3000 }
      ]
    },
    {
      name      = "backend"
      image     = "${aws_ecr_repository.backend_image.repository_url}:latest"
      essential = true
      portMappings = [
        { containerPort = 5000 }
      ]
    }
  ])
}

########################################################
# ECS Service
########################################################
resource "aws_ecs_service" "awsecs" {
  name            = "Telos-app"
  cluster         = aws_ecs_cluster.TelosCluster.id
  task_definition = aws_ecs_task_definition.service.arn
  desired_count   = 1
  launch_type     = "FARGATE"

  network_configuration {
    subnets         = [aws_subnet.subnet1.id, aws_subnet.subnet2.id]
    security_groups = [aws_security_group.allow_ntw.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.backend_tg.arn
    container_name   = "backend"
    container_port   = 5000
  }

  depends_on = [aws_lb_listener.http]
}
