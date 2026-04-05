# scheduler.tf
# Cost-saving scheduler configuration
# EventBridge rules and Lambda function to automatically stop/start EC2 instances at scheduled times

# ── Lambda source (inline Python, zipped by archive provider) ─────────────────

data "archive_file" "scheduler" {
  type = "zip"

  source {
    content  = <<-EOT
      import boto3
      import os

      def handler(event, context):
          ec2     = boto3.client("ec2")
          action  = event.get("action")
          project = os.environ["PROJECT_TAG"]

          state_filter = "running" if action == "stop" else "stopped"

          result = ec2.describe_instances(
              Filters=[
                  {"Name": "tag:Project",              "Values": [project]},
                  {"Name": "instance-state-name",      "Values": [state_filter]},
              ]
          )

          instance_ids = [
              i["InstanceId"]
              for r in result["Reservations"]
              for i in r["Instances"]
          ]

          if not instance_ids:
              print(f"No {state_filter} instances found for project '{project}'")
              return {"message": f"No instances to {action}", "instances": []}

          if action == "stop":
              ec2.stop_instances(InstanceIds=instance_ids)
          elif action == "start":
              ec2.start_instances(InstanceIds=instance_ids)
          else:
              raise ValueError(f"Unknown action: {action}")

          print(f"{action}ped {len(instance_ids)} instance(s): {instance_ids}")
          return {"message": f"{action}ped {len(instance_ids)} instance(s)", "instances": instance_ids}
    EOT
    filename = "scheduler.py"
  }

  output_path = "${path.module}/.terraform/scheduler.zip"
}

# ── IAM role for Lambda ───────────────────────────────────────────────────────

resource "aws_iam_role" "scheduler_lambda" {
  name = "core-platform-scheduler-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy" "scheduler_lambda_ec2" {
  name = "core-platform-scheduler-ec2-policy"
  role = aws_iam_role.scheduler_lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "DescribeInstances"
        Effect = "Allow"
        Action = ["ec2:DescribeInstances"]
        Resource = "*"
      },
      {
        Sid    = "StopStartTaggedInstances"
        Effect = "Allow"
        Action = ["ec2:StopInstances", "ec2:StartInstances"]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:ResourceTag/Project" = "tf-lab-core-platform"
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "scheduler_lambda_logs" {
  role       = aws_iam_role.scheduler_lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# ── Lambda function ───────────────────────────────────────────────────────────

resource "aws_lambda_function" "scheduler" {
  function_name    = "core-platform-scheduler"
  role             = aws_iam_role.scheduler_lambda.arn
  handler          = "scheduler.handler"
  runtime          = "python3.12"
  filename         = data.archive_file.scheduler.output_path
  source_code_hash = data.archive_file.scheduler.output_base64sha256
  timeout          = 60

  environment {
    variables = {
      PROJECT_TAG = "tf-lab-core-platform"
    }
  }

  tags = { Name = "core-platform-scheduler" }
}

# ── EventBridge rules ─────────────────────────────────────────────────────────

resource "aws_cloudwatch_event_rule" "stop_instances" {
  name                = "core-platform-stop-instances"
  description         = "Stop core-platform EC2 instances on schedule"
  schedule_expression = var.scheduler_stop_cron
}

resource "aws_cloudwatch_event_rule" "start_instances" {
  name                = "core-platform-start-instances"
  description         = "Start core-platform EC2 instances on schedule"
  schedule_expression = var.scheduler_start_cron
}

# ── EventBridge targets ───────────────────────────────────────────────────────

resource "aws_cloudwatch_event_target" "stop_instances" {
  rule  = aws_cloudwatch_event_rule.stop_instances.name
  arn   = aws_lambda_function.scheduler.arn
  input = jsonencode({ action = "stop" })
}

resource "aws_cloudwatch_event_target" "start_instances" {
  rule  = aws_cloudwatch_event_rule.start_instances.name
  arn   = aws_lambda_function.scheduler.arn
  input = jsonencode({ action = "start" })
}

# ── Lambda permissions for EventBridge ───────────────────────────────────────

resource "aws_lambda_permission" "allow_stop_rule" {
  statement_id  = "AllowEventBridgeStop"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.stop_instances.arn
}

resource "aws_lambda_permission" "allow_start_rule" {
  statement_id  = "AllowEventBridgeStart"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.scheduler.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.start_instances.arn
}
