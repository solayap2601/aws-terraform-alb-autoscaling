locals {
  common_tags = {
    Terraform = "true"
    Project   = var.project_name
  }

  template_name     = "${var.project_name}-template"
  asg_name          = "${var.project_name}-asg"
  loadbalancer_name = "${var.project_name}-loadbalancer"
  target_group_name = "${var.project_name}-tg"
}

# Data sources for existing resources
data "aws_vpc" "existing" {
  filter {
    name   = "tag:Name"
    values = [var.vpc_name]
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.existing.id]
  }

  filter {
    name   = "cidr-block"
    values = [var.public_subnet_cidr_a, var.public_subnet_cidr_b]
  }
}

data "aws_security_group" "ec2_sg" {
  name = var.ec2_security_group_name
}

data "aws_security_group" "http_sg" {
  name = var.http_security_group_name
}

data "aws_security_group" "lb_sg" {
  name = var.lb_security_group_name
}

data "aws_iam_instance_profile" "existing" {
  name = var.instance_profile_name
}

# Launch Template
resource "aws_launch_template" "main" {
  name          = local.template_name
  image_id      = var.ami_id
  instance_type = var.instance_type
  key_name      = var.ssh_key_name

  iam_instance_profile {
    name = data.aws_iam_instance_profile.existing.name
  }

  network_interfaces {
    delete_on_termination = true
    security_groups = [
      data.aws_security_group.ec2_sg.id,
      data.aws_security_group.http_sg.id
    ]
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "optional"
  }

  user_data = base64encode(<<-EOF
#!/bin/bash
yum update -y
yum install -y aws-cli httpd jq

systemctl enable httpd
systemctl start httpd

# Get instance metadata using IMDSv2
TOKEN=$(curl -X PUT "http://169.254.169.254/latest/api/token" -H "X-aws-ec2-metadata-token-ttl-seconds: 21600")
INSTANCE_ID=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id)
PRIVATE_IP=$(curl -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/local-ipv4)

# Create HTML page
cat > /var/www/html/index.html << HTML
<!DOCTYPE html>
<html>
<head>
    <title>Instance Information</title>
</head>
<body>
    <h1>This message was generated on instance $INSTANCE_ID with the following IP: $PRIVATE_IP</h1>
</body>
</html>
HTML

systemctl restart httpd
EOF
  )

  tags = local.common_tags
}

# Target Group
resource "aws_lb_target_group" "main" {
  name     = local.target_group_name
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.existing.id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 2
  }

  tags = local.common_tags
}

# Application Load Balancer
resource "aws_lb" "main" {
  name               = local.loadbalancer_name
  internal           = false
  load_balancer_type = "application"
  security_groups    = [data.aws_security_group.lb_sg.id]
  subnets            = data.aws_subnets.public.ids

  enable_deletion_protection = false

  tags = local.common_tags
}

# Load Balancer Listener
resource "aws_lb_listener" "main" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.main.arn
  }

  tags = local.common_tags
}

# Auto Scaling Group
resource "aws_autoscaling_group" "main" {
  name                      = local.asg_name
  vpc_zone_identifier       = data.aws_subnets.public.ids
  target_group_arns         = [aws_lb_target_group.main.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300

  min_size         = 1
  max_size         = 2
  desired_capacity = 2

  launch_template {
    id      = aws_launch_template.main.id
    version = "$Latest"
  }

  lifecycle {
    ignore_changes = [load_balancers, target_group_arns]
  }

  tag {
    key                 = "Name"
    value               = local.asg_name
    propagate_at_launch = true
  }

  tag {
    key                 = "Terraform"
    value               = "true"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = var.project_name
    propagate_at_launch = true
  }
}

# Auto Scaling Attachment
resource "aws_autoscaling_attachment" "main" {
  autoscaling_group_name = aws_autoscaling_group.main.id
  lb_target_group_arn    = aws_lb_target_group.main.arn
}