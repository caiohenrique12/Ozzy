# Audit — <one-line headline>

**Environment:** local | production  
**Window:** <line counts or time hint>  
**User focus:** <symptom or "general sweep">

## Executive summary

Two to four sentences on overall health: traffic, errors, job failures.

## Timeline

Chronological bullets for the most important events.

## App / web

Requests, errors, exceptions, and patterns worth attention.

## Jobs

Jobs performed, failures, retries, and queue-related signals visible in the log.

## Correlation

Links between web and job activity when IDs or timestamps align.

## Evidence

Short quoted log lines (secrets redacted).

## Gaps

What these excerpts cannot establish.

## Suggested follow-ups

Concrete next checks (e.g. wider tail, specific job class, request path) — not code changes unless the user asked to fix something.