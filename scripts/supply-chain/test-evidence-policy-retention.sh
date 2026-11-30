#!/usr/bin/env bash
set -euo pipefail

ROOT="$(git rev-parse --show-toplevel)"
VERSIONS_FILE="$ROOT/scripts/supply-chain/versions.env"
TMP_DIR="$ROOT/.tmp/supply-chain-policy-retention-test"

fail() {
  printf '[error] %s\n' "$1" >&2
  exit 1
}

version_value() {
  key="$1"
  value="$(awk -F= -v key="$key" '$1 == key { print $2 }' "$VERSIONS_FILE")"
  [ -n "$value" ] || fail "missing version key: $key"
  printf '%s\n' "${value#v}"
}

prepare_fixture() {
  rm -rf "$TMP_DIR"
  mkdir -p "$TMP_DIR"

  printf 'synthetic archive bytes\n' >"$TMP_DIR/supply-chain-fixture.tar"
  printf 'sha256:synthetic-local-image-id\n' >"$TMP_DIR/built-image-id.txt"
  printf 'sha256:synthetic-local-image-id\n' >"$TMP_DIR/loaded-image-id.txt"
  cp "$ROOT/tests/fixtures/supply-chain-policy/critical.json" "$TMP_DIR/vulnerabilities.json"

  printf '%s\n' '{"bomFormat":"CycloneDX","specVersion":"1.6","metadata":{},"components":[]}' >"$TMP_DIR/sbom.cdx.json"
  printf '%s\n' '{"schema":{"version":"16.0.0"},"descriptor":{"name":"syft","version":"synthetic"},"artifacts":[],"source":{"type":"docker-archive","target":"supply-chain-fixture.tar"}}' >"$TMP_DIR/sbom.syft.json"
}

assert_policy_failure_retains_valid_evidence() {
  local status=0
  local syft_version=""
  local grype_version=""

  set +e
  ruby "$ROOT/scripts/supply-chain/evaluate-vulnerabilities.rb" \
    "$TMP_DIR/vulnerabilities.json" \
    "$TMP_DIR/policy-result.json"
  status=$?
  set -e

  [ "$status" -ne 0 ] || fail "critical fixture should fail policy"
  ruby -rjson -e 'data = JSON.parse(File.read(ARGV.fetch(0))); abort unless data["decision"] == "FAIL"; abort unless data["blocking_finding_count"].positive?' "$TMP_DIR/policy-result.json"

  syft_version="$(version_value SYFT_VERSION)"
  grype_version="$(version_value GRYPE_VERSION)"
  ruby "$ROOT/scripts/supply-chain/validate-evidence.rb" generate \
    --evidence-dir "$TMP_DIR" \
    --archive "$TMP_DIR/supply-chain-fixture.tar" \
    --sbom "$TMP_DIR/sbom.cdx.json" \
    --scanner-sbom "$TMP_DIR/sbom.syft.json" \
    --vulnerabilities "$TMP_DIR/vulnerabilities.json" \
    --policy "$TMP_DIR/policy-result.json" \
    --versions-file "$VERSIONS_FILE" \
    --built-docker-image-id "$(cat "$TMP_DIR/built-image-id.txt")" \
    --docker-image-id "$(cat "$TMP_DIR/loaded-image-id.txt")" \
    --syft-version "$syft_version" \
    --grype-version "$grype_version" \
    --target-architecture "linux/amd64" \
    --source-repository "synthetic-policy-retention-test" \
    --source-revision "synthetic-merge-sha"
  ruby "$ROOT/scripts/supply-chain/validate-evidence.rb" validate \
    --evidence-dir "$TMP_DIR" \
    --versions-file "$VERSIONS_FILE"
}

assert_malformed_policy_input_fails_closed() {
  local status=0

  printf '{' >"$TMP_DIR/malformed-vulnerabilities.json"
  set +e
  ruby "$ROOT/scripts/supply-chain/evaluate-vulnerabilities.rb" \
    "$TMP_DIR/malformed-vulnerabilities.json" \
    "$TMP_DIR/malformed-policy-result.json"
  status=$?
  set -e

  [ "$status" -ne 0 ] || fail "malformed vulnerability input should fail"
  [ ! -f "$TMP_DIR/malformed-policy-result.json" ] || fail "malformed input must not produce retained policy evidence"
}

extract_evidence_functions() {
  [ -f "$EVIDENCE_SCRIPT" ] || fail "evidence script missing: $EVIDENCE_SCRIPT"
  # shellcheck disable=SC2016
  grep -Fqx 'case "${1:-all}" in' "$EVIDENCE_SCRIPT" || fail "evidence script entrypoint not found"
  sed '/^case "\${1:-all}" in$/,$d' "$EVIDENCE_SCRIPT" >"$EVIDENCE_FUNCTIONS"
  grep -qx 'all() {' "$EVIDENCE_FUNCTIONS" || fail "evidence script all() flow not found"
}

prepare_all_flow_dir() {
  local name="$1"
  local vulnerabilities="$2"
  local dir="$TMP_DIR/all-flow-$name"

  mkdir -p "$dir"
  cp "$TMP_DIR/supply-chain-fixture.tar" "$TMP_DIR/built-image-id.txt" "$TMP_DIR/loaded-image-id.txt" \
    "$TMP_DIR/sbom.cdx.json" "$TMP_DIR/sbom.syft.json" "$dir/"
  cp "$vulnerabilities" "$dir/vulnerabilities.json"
  printf '%s\n' "$dir"
}

# Runs the real all() control flow from the evidence script with the Docker,
# tool installation, SBOM, and scan steps stubbed. generate_manifest and
# verify_evidence run for real and record that they were reached.
run_all_flow() {
  local dir="$1"

  # The stubs below are invoked indirectly by the sourced all() flow.
  # shellcheck disable=SC2329
  (
    set -euo pipefail
    export SUPPLY_CHAIN_EVIDENCE_DIR="$dir"
    export SOURCE_REPOSITORY="synthetic-policy-retention-test"
    export SOURCE_REVISION="synthetic-merge-sha"
    # shellcheck disable=SC1090
    source "$EVIDENCE_FUNCTIONS"

    record_call() {
      printf '%s\n' "$1" >>"$dir.calls"
    }

    prepare_output() { record_call prepare_output; }
    install_tools() { record_call install_tools; }
    source_test() { record_call source_test; }
    build_archive() { record_call build_archive; }
    load_archive() { record_call load_archive; }
    smoke_loaded_image() { record_call smoke_loaded_image; }
    generate_sbom() { record_call generate_sbom; }
    scan_vulnerabilities() { record_call scan_vulnerabilities; }

    tool_version() {
      case "$(basename "$1")" in
        syft) version_value SYFT_VERSION ;;
        grype) version_value GRYPE_VERSION ;;
        *) fail "unexpected tool version lookup: $1" ;;
      esac
    }

    eval "evidence_generate_manifest() $(declare -f generate_manifest | tail -n +2)"
    eval "evidence_verify_evidence() $(declare -f verify_evidence | tail -n +2)"
    generate_manifest() {
      record_call generate_manifest
      evidence_generate_manifest
    }
    verify_evidence() {
      record_call verify_evidence
      evidence_verify_evidence
    }

    all
  ) >"$dir.log" 2>&1
}

fail_with_log() {
  local dir="$1"
  local message="$2"

  cat "$dir.log" >&2 || true
  fail "$message"
}

assert_called() {
  local dir="$1"
  local step="$2"

  grep -qx "$step" "$dir.calls" || fail_with_log "$dir" "all() flow did not reach $step"
}

assert_all_flow_policy_failure_finalizes_evidence() {
  local dir=""
  local status=0

  dir="$(prepare_all_flow_dir critical "$ROOT/tests/fixtures/supply-chain-policy/critical.json")"
  set +e
  run_all_flow "$dir"
  status=$?
  set -e

  [ "$status" -ne 0 ] || fail_with_log "$dir" "all() flow must return non-zero when the policy fails"
  assert_called "$dir" scan_vulnerabilities
  assert_called "$dir" generate_manifest
  assert_called "$dir" verify_evidence
  [ "$(tail -n 1 "$dir.calls")" = "verify_evidence" ] || fail_with_log "$dir" "verify_evidence must be the last all() step"
  [ -f "$dir/evidence-manifest.json" ] || fail_with_log "$dir" "all() flow did not retain the evidence manifest"
  grep -Fq '[error] vulnerability policy failed after evidence validation' "$dir.log" || fail_with_log "$dir" "all() flow did not report the policy failure after evidence validation"
}

assert_all_flow_policy_pass_finalizes_evidence() {
  local dir=""
  local status=0

  dir="$(prepare_all_flow_dir pass "$ROOT/tests/fixtures/supply-chain-policy/no-findings.json")"
  set +e
  run_all_flow "$dir"
  status=$?
  set -e

  [ "$status" -eq 0 ] || fail_with_log "$dir" "all() flow must succeed when the policy passes"
  assert_called "$dir" generate_manifest
  assert_called "$dir" verify_evidence
  [ -f "$dir/evidence-manifest.json" ] || fail_with_log "$dir" "all() flow did not produce the evidence manifest"
}

assert_all_flow_malformed_policy_input_fails_closed() {
  local dir=""
  local status=0

  dir="$(prepare_all_flow_dir malformed "$TMP_DIR/malformed-vulnerabilities.json")"
  set +e
  run_all_flow "$dir"
  status=$?
  set -e

  [ "$status" -ne 0 ] || fail_with_log "$dir" "all() flow must fail on malformed vulnerability input"
  if grep -qx generate_manifest "$dir.calls"; then
    fail_with_log "$dir" "all() flow must not finalize evidence for malformed vulnerability input"
  fi
  [ ! -f "$dir/evidence-manifest.json" ] || fail_with_log "$dir" "malformed input must not produce an evidence manifest"
}

EVIDENCE_SCRIPT="${SUPPLY_CHAIN_EVIDENCE_SCRIPT:-$ROOT/scripts/supply-chain/evidence.sh}"
EVIDENCE_FUNCTIONS="$TMP_DIR/evidence-functions.sh"

prepare_fixture
assert_policy_failure_retains_valid_evidence
assert_malformed_policy_input_fails_closed
extract_evidence_functions
assert_all_flow_policy_failure_finalizes_evidence
assert_all_flow_policy_pass_finalizes_evidence
assert_all_flow_malformed_policy_input_fails_closed
printf '[ok] evidence policy-failure retention tests passed\n'
