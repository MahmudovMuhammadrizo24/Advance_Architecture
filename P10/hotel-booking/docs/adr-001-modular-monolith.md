# ADR-001: Start the hotel booking app as a modular monolith

Status: Accepted, 12 December 2026

## Context
One small team builds and releases the whole app. The hotel has four business
areas: Rooms, Reservations, Payments and Notifications. The most important
scenarios are S2 (no double booking) and S3 (a failed message keeps the booking).
Nothing needs to be released or scaled on its own yet.

## Decision
One Dart app (one package) with four modules under `lib/`. Each module has a
public contract (`lib/<module>/<module>.dart`) and internal code
(`lib/<module>/internal/`). Reservations owns the booking rule. A border check
(`tool/check_borders.dart`, also run by `dart test`) stops modules from using
each other's internal code.

## Alternatives considered
- Separate services for Payments and Notifications: independent releases and
  scaling, but network failures, retries, more deployments and more monitoring.
- One Dart package per module (a pub workspace): Dart itself would then block
  imports of another package's `lib/src/`. Stronger borders, but four
  pubspecs and more setup for a small team. Worth it if the borders keep breaking.

## Consequences
+ One build, one deployment, local method calls; S2 is checked in one place.
- All modules are released together.
- Inside one package Dart lets any file import any other, so the borders hold
  only while the border check runs (P06, and in CI from P25).

## Revisit when
A module needs its own release schedule or its own scaling, measured, not guessed
(L07/P13 makes that decision with real reasons).
