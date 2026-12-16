# Short retention keeps the lab cheap; terraform destroy removes them
resource "aws_cloudwatch_log_group" "app" {
  name              = "/journal/app"
  retention_in_days = 3
}

resource "aws_cloudwatch_log_group" "metrics" {
  name              = "/journal/metrics"
  retention_in_days = 3
}

# Who gets told when users see errors
resource "aws_sns_topic" "alerts" {
  name = "journal-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alert_email == "" ? 0 : 1
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

locals {
  dashboard_url = "https://${var.region}.console.aws.amazon.com/cloudwatch/home?region=${var.region}#dashboards/dashboard/journal-api"
  emf_search    = "{JournalAPI,\"service.name\",\"http.target\",\"http.status_code\"} MetricName=\"http.server.duration\""
}

# Alert for a problem that affects users: repeated server errors
resource "aws_cloudwatch_metric_alarm" "server_errors" {
  alarm_name          = "journal-api-5xx"
  alarm_description   = "5 or more HTTP 500 responses in 5 minutes. Dashboard: ${local.dashboard_url}"
  namespace           = "JournalAPI"
  metric_name         = "http.server.duration"
  dimensions          = { "service.name" = "journal-api", "http.status_code" = "500" }
  statistic           = "SampleCount"
  period              = 300
  evaluation_periods  = 1
  threshold           = 5
  comparison_operator = "GreaterThanOrEqualToThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

resource "aws_cloudwatch_dashboard" "journal" {
  dashboard_name = "journal-api"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric", x = 0, y = 0, width = 12, height = 6
        properties = {
          title   = "Requests per minute by route and status"
          region  = var.region
          view    = "timeSeries"
          metrics = [[{ expression = "SEARCH('${local.emf_search}', 'SampleCount', 60)", id = "req" }]]
        }
      },
      {
        type = "metric", x = 12, y = 0, width = 12, height = 6
        properties = {
          title   = "p95 request duration (ms) by route"
          region  = var.region
          view    = "timeSeries"
          metrics = [[{ expression = "SEARCH('${local.emf_search}', 'p95', 60)", id = "p95" }]]
        }
      },
      {
        type = "metric", x = 0, y = 6, width = 12, height = 6
        properties = {
          title   = "Server errors (HTTP 500) per 5 minutes"
          region  = var.region
          view    = "timeSeries"
          stat    = "SampleCount"
          period  = 300
          metrics = [["JournalAPI", "http.server.duration", "service.name", "journal-api", "http.status_code", "500"]]
          annotations = {
            horizontal = [{ label = "Alarm threshold", value = 5 }]
          }
        }
      },
      {
        type = "metric", x = 12, y = 6, width = 12, height = 6
        properties = {
          title   = "Journal entries created"
          region  = var.region
          view    = "timeSeries"
          stat    = "Sum"
          period  = 60
          metrics = [["JournalAPI", "journal.entries.created", "service.name", "journal-api"]]
        }
      },
      {
        type = "log", x = 0, y = 12, width = 24, height = 6
        properties = {
          title  = "Recent warnings and errors"
          region = var.region
          view   = "table"
          query  = "SOURCE '/journal/app' | fields @timestamp, @message | filter @message like /(?i)(error|exception|warning)/ | sort @timestamp desc | limit 20"
        }
      }
    ]
  })
}