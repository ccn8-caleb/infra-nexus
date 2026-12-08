# An ECS Fargate cluster whose services are deployed by a tool, not by
# Terraform: Terraform creates the cluster, the roles, the log group, a
# starting task definition and the services, then leaves each service's
# task definition and desired count to the deploy tool (such as bh release).
# Every service runs the same task definition family, so a pair like an app
# and its idle pre-environment for canary deploys is two entries in
# var.services.

data "aws_region" "current" {}

resource "aws_ecs_cluster" "this" {
  name = var.name
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/${var.name}/ecs"
  retention_in_days = var.log_retention_days
}

data "aws_iam_policy_document" "ecs_tasks_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# Lets ECS pull images and write logs on the tasks' behalf.
resource "aws_iam_role" "execution" {
  name               = "${var.name}-ecs-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_tasks_assume.json
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# Outbound only: tasks pull images and send logs; nothing connects in.
resource "aws_security_group" "tasks" {
  name        = "${var.name}-ecs"
  description = "${var.name} ECS tasks: outbound only"
  vpc_id      = var.vpc_id
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# The starting task definition. The deploy tool registers new revisions of
# the family, so the services ignore it from then on.
resource "aws_ecs_task_definition" "this" {
  family                   = var.family
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.execution.arn
  container_definitions = jsonencode([{
    name         = var.family
    image        = var.image
    essential    = true
    portMappings = [{ containerPort = var.container_port, protocol = "tcp" }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.this.name
        awslogs-region        = data.aws_region.current.region
        awslogs-stream-prefix = "app"
      }
    }
  }])
}

resource "aws_ecs_service" "this" {
  for_each        = var.services
  name            = each.key
  cluster         = aws_ecs_cluster.this.id
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = each.value.desired_count
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [aws_security_group.tasks.id]
    assign_public_ip = var.assign_public_ip
  }

  # A failed rollout ends as rolloutState FAILED instead of retrying until
  # the deploy tool times out, and the previous revision comes back.
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # The deploy tool changes these; Terraform shouldn't put them back.
  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }
}
