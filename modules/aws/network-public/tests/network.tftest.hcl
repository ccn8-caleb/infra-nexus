# Plan-only tests with a mock AWS provider: no credentials or cloud access.

mock_provider "aws" {
  override_data {
    target = data.aws_availability_zones.available
    values = { names = ["us-east-1a", "us-east-1b", "us-east-1c"] }
  }
}

variables {
  name = "test"
}

run "one_public_subnet_per_zone" {
  command = plan

  assert {
    condition     = length(aws_subnet.public) == 2
    error_message = "expected 2 subnets by default"
  }
  assert {
    condition     = aws_subnet.public[1].cidr_block == "10.42.1.0/24"
    error_message = "the second subnet should be 10.42.1.0/24"
  }
  assert {
    condition     = aws_subnet.public[0].tags["Name"] == "test-public-us-east-1a"
    error_message = "subnets are named after the VPC and their zone"
  }
  assert {
    condition     = aws_subnet.public[0].map_public_ip_on_launch
    error_message = "subnets must give public IPs: there's no NAT gateway"
  }
}

run "subnet_tags_are_added" {
  command = plan
  variables {
    az_count    = 3
    subnet_tags = { "kubernetes.io/role/elb" = "1" }
  }

  assert {
    condition     = length(aws_subnet.public) == 3 && aws_subnet.public[2].tags["kubernetes.io/role/elb"] == "1"
    error_message = "subnet_tags should be on every subnet"
  }
}

run "rejects_a_bad_cidr" {
  command = plan
  variables {
    cidr_block = "10.42.0.0"
  }
  expect_failures = [var.cidr_block]
}

run "rejects_zero_zones" {
  command = plan
  variables {
    az_count = 0
  }
  expect_failures = [var.az_count]
}
