#!/usr/bin/env bats
# brew install bats-core

@test "auth health returns OK" {
  run curl -sf "http://127.0.0.1:3001/health"
  [ "$status" -eq 0 ]
  [[ "$output" == "OK" ]]
}

@test "device health returns 200 JSON" {
  run curl -sf "http://127.0.0.1:3002/health"
  [ "$status" -eq 0 ]
  [[ "$output" =~ \"status\" ]]
}

@test "ai brain health returns 200 JSON" {
  run curl -sf "http://127.0.0.1:3003/health"
  [ "$status" -eq 0 ]
  [[ "$output" =~ yedall-ai-brain ]]
}
