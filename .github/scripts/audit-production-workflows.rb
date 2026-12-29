#!/usr/bin/env ruby
# Structural release-control audit for WDCC GitHub Actions.
# This is intentionally fail-closed: production mutation requires either the
# reusable #205 NO-GO gate or the one explicitly documented P0 exception.

require "yaml"
require "pathname"

root = Pathname.new(".github/workflows")
errors = []
dangerous = []
p0_path = "wdcc-owner-approved-p0-dealer-upload.yml"
revoked_path = "wdcc-owner-approved-bright-storefront-live.yml"
freeze_path = "./.github/workflows/wdcc-production-freeze-check.yml"

def active_jobs(workflow)
  (workflow["jobs"] || {}).reject { |_name, job| job["if"] == false }
end

def job_text(job)
  pieces = []
  pieces << job["run"].to_s
  (job["steps"] || []).each { |step| pieces << step["run"].to_s }
  pieces.join("\n")
end

def has_freeze_gate?(job, freeze_path)
  return false unless job["uses"] == freeze_path
  inputs = job["with"] || {}
  inputs["release_control_issue"].to_s == "205"
end

def p0_exception_valid?(workflow, job, text)
  condition = job["if"].to_s
  lock = workflow.dig("concurrency", "group").to_s == "wdcc-production-release"
  perms = workflow["permissions"] || {}
  read_only_contents = perms["contents"].to_s == "read"
  owner_issue_gate =
    condition.include?("github.event.issue.number == 205") &&
    condition.include?("github.event.comment.user.login == github.repository_owner") &&
    condition.include?("PROMOTE-WDCC-P0-DEALER-ALIAS-879C5431-CLOUDFLARE")
  body_gate =
    text.include?("Full release remains NO-GO outside this P0 exception.") &&
    text.include?("jq -e '.number==205 and .state==\"open\"'")
  source_pin = workflow.dig("env", "P0_SHA").to_s == "879c5431a2b319eeb30f30a93090857a7fb54c08"
  lock && read_only_contents && owner_issue_gate && body_gate && source_pin
end

root.glob("*.yml").concat(root.glob("*.yaml")).sort.each do |path|
  begin
    workflow = YAML.load_file(path.to_s, aliases: false) || {}
  rescue StandardError => e
    errors << "#{path}: YAML parse failed: #{e.class}"
    next
  end

  jobs = workflow["jobs"] || {}

  if path.basename.to_s == revoked_path
    runnable = active_jobs(workflow)
    unless runnable.empty?
      errors << "#{path}: revoked storefront promotion workflow must remain inert until separately repinned and reauthorized"
    end
    if (workflow["jobs"] || {}).values.any? { |job| (job["env"] || {}).key?("VERCEL_TOKEN") }
      errors << "#{path}: revoked storefront job must not receive VERCEL_TOKEN"
    end
    next
  end

  active_jobs(workflow).each do |job_name, job|
    text = job_text(job)
    reasons = []
    reasons << "Vercel alias mutation" if text.match?(/\\bvercel\\s+alias\\s+set\\b/i)
    reasons << "Vercel production deployment" if text.match?(/\\bvercel\\s+deploy\\b[^\\n]*--prod\\b/i)
    reasons << "Cloudflare DNS/route mutation" if
      text.match?(/api\\.cloudflare\\.com[^\\n]*(?:dns_records|workers\\/routes)/i) &&
      text.match?(/(?:-X|--request)\\s*(?:PATCH|PUT|POST|DELETE)/i)
    reasons << "Cloudflare production Worker deployment" if
      text.match?(/\\bwrangler\\s+(?:deploy|versions\\s+deploy)\\b/i) &&
      text.match?(/wedontcarecars\\.com|FRONTDOOR_WORKER|wdcc-reference-root|wdcc-dealer-frontdoor/i)

    next if reasons.empty?

    dangerous << "#{path}##{job_name}: #{reasons.join(", ")}"
    unless workflow.dig("concurrency", "group").to_s == "wdcc-production-release"
      errors << "#{path}##{job_name}: missing shared production-release concurrency lock"
    end
    unless (workflow["permissions"] || {})["contents"].to_s == "read"
      errors << "#{path}##{job_name}: workflow contents permission must be read-only"
    end

    freeze = has_freeze_gate?(job, freeze_path)
    p0 = path.basename.to_s == p0_path && p0_exception_valid?(workflow, job, text)
    errors << "#{path}##{job_name}: production mutation lacks an enforceable #205 freeze gate or exact P0 exception" unless freeze || p0

    trigger = workflow[true] || workflow["on"] || {}
    if trigger.is_a?(Hash) && trigger.key?("pull_request_target")
      errors << "#{path}##{job_name}: production mutation may not run on pull_request_target"
    end
  end
end

puts "WDCC production mutation candidates:"
dangerous.each { |item| puts "  #{item}" }
unless errors.empty?
  warn "\nWDCC_PRODUCTION_CONTROL_AUDIT=FAIL"
  errors.each { |error| warn "  - #{error}" }
  exit 1
end
puts "WDCC_PRODUCTION_CONTROL_AUDIT=PASS"
