#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# build_apk.sh - Clean, update, test, sign, and package Android builds for
#                the Flutter Carrom game (Linux, macOS, and Windows Git Bash).
# ==============================================================================

SECONDS=0
TIMESTAMP="$(date +"%Y%m%d_%H%M")"

# Default options
BUILD_TARGET="apk"       # apk | split | aab
BUILD_MODE="release"     # release | debug
SKIP_UPGRADE=false
INSTALL_ON_DEVICE=false
BUMP_VERSION=false
BUMP_STEP=1
AUTO_YES=false

# ------------------------------------------------------------------------------
# Colored Logging & Error Trap
# ------------------------------------------------------------------------------
if [[ -t 1 && -z "${NO_COLOR:-}" ]]; then
  CLR_RESET=$'\033[0m'
  CLR_BLUE=$'\033[1;34m'
  CLR_GREEN=$'\033[1;32m'
  CLR_YELLOW=$'\033[1;33m'
  CLR_RED=$'\033[1;31m'
  CLR_DIM=$'\033[0;37m'
else
  CLR_RESET=""
  CLR_BLUE=""
  CLR_GREEN=""
  CLR_YELLOW=""
  CLR_RED=""
  CLR_DIM=""
fi

log_info()    { printf "%s[INFO]%s %s\n" "${CLR_BLUE}" "${CLR_RESET}" "$*"; }
log_success() { printf "%s[OK]%s   %s\n" "${CLR_GREEN}" "${CLR_RESET}" "$*"; }
log_warn()    { printf "%s[WARN]%s %s\n" "${CLR_YELLOW}" "${CLR_RESET}" "$*" >&2; }
log_error()   { printf "%s[ERR]%s  %s\n" "${CLR_RED}" "${CLR_RESET}" "$*" >&2; }

on_error() {
  local exit_code="$1"
  local line_no="$2"
  local cmd="$3"
  log_error "Script failed at line ${line_no} (exit code ${exit_code}): ${cmd}"
  exit "${exit_code}"
}
trap 'on_error "$?" "${LINENO}" "${BASH_COMMAND}"' ERR

# ------------------------------------------------------------------------------
# Usage / Help
# ------------------------------------------------------------------------------
usage() {
  cat <<'EOF'
Usage: ./build_apk.sh [OPTIONS]

Build clean, release-ready Android artifacts for carrom_game.

Options:
  --apk                 Build a single universal APK (default)
  --split               Build per-ABI split APKs (--split-per-abi)
  --aab                 Build an Android App Bundle (.aab) for Play Store
  --debug               Build debug variant instead of release
  --no-upgrade          Skip Flutter SDK & pub dependency upgrades
  --install             Install the built APK onto a connected device via adb
  --version-bump [N]    Increment pubspec.yaml build number (+N, default +1)
  -y, --yes             Automatically confirm 'flutter upgrade --force'
  -h, --help            Show this help message and exit

Examples:
  ./build_apk.sh                          # Clean, upgrade, test, build release APK
  ./build_apk.sh --no-upgrade --install   # Build release APK without upgrading & install
  ./build_apk.sh --split --version-bump   # Bump +1, build split release APKs
  ./build_apk.sh --aab --yes              # Upgrade SDK non-interactively & build AAB
EOF
}

# ------------------------------------------------------------------------------
# Flag Parsing (portable across Linux, macOS Bash 3.2, and Git Bash)
# ------------------------------------------------------------------------------
while [[ $# -gt 0 ]]; do
  case "$1" in
    --apk)
      BUILD_TARGET="apk"
      shift
      ;;
    --split)
      BUILD_TARGET="split"
      shift
      ;;
    --aab)
      BUILD_TARGET="aab"
      shift
      ;;
    --debug)
      BUILD_MODE="debug"
      shift
      ;;
    --no-upgrade)
      SKIP_UPGRADE=true
      shift
      ;;
    --install)
      INSTALL_ON_DEVICE=true
      shift
      ;;
    --version-bump)
      BUMP_VERSION=true
      if [[ $# -gt 1 && "$2" =~ ^[0-9]+$ ]]; then
        BUMP_STEP="$2"
        shift 2
      else
        shift
      fi
      ;;
    -y|--yes)
      AUTO_YES=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      log_error "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

# ------------------------------------------------------------------------------
# Helpers
# ------------------------------------------------------------------------------
to_lower() {
  printf '%s' "$1" | tr '[:upper:]' '[:lower:]'
}

confirm_prompt() {
  local prompt="$1"
  if [[ ! -t 0 ]]; then
    return 1
  fi
  local reply=""
  read -r -p "${prompt}" reply || return 1
  reply="$(to_lower "${reply}")"
  [[ "${reply}" == "y" || "${reply}" == "yes" ]]
}

compute_sha256() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "${file}" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "${file}" | awk '{print $1}'
  elif command -v openssl >/dev/null 2>&1; then
    openssl dgst -sha256 "${file}" | awk '{print $NF}'
  else
    printf "unavailable"
  fi
}

format_file_size() {
  local file="$1"
  local bytes
  bytes="$(wc -c < "${file}" | tr -d '[:space:]')"
  awk -v b="${bytes}" 'BEGIN {
    if (b >= 1048576) {
      printf "%.2f MB (%d bytes)", b / 1048576, b
    } else if (b >= 1024) {
      printf "%.1f KB (%d bytes)", b / 1024, b
    } else {
      printf "%d bytes", b
    }
  }'
}

ensure_gitignore_entry() {
  local entry="$1"
  local gitignore_file=".gitignore"
  if [[ ! -f "${gitignore_file}" ]]; then
    printf "%s\n" "${entry}" > "${gitignore_file}"
    return
  fi
  if ! grep -Fxq "${entry}" "${gitignore_file}"; then
    # Ensure trailing newline before appending.
    if [[ -s "${gitignore_file}" ]] && [[ -n "$(tail -c 1 "${gitignore_file}" 2>/dev/null || true)" ]]; then
      printf "\n" >> "${gitignore_file}"
    fi
    printf "%s\n" "${entry}" >> "${gitignore_file}"
  fi
}

read_pubspec_metadata() {
  APP_NAME="$(awk '/^name:[[:space:]]*/ {print $2; exit}' pubspec.yaml | tr -d "\"'\r")"
  if [[ -z "${APP_NAME}" ]]; then
    APP_NAME="carrom_game"
  fi

  local raw_version
  raw_version="$(awk '/^version:[[:space:]]*/ {print $2; exit}' pubspec.yaml | tr -d "\"'\r")"
  if [[ -z "${raw_version}" ]]; then
    log_error "Could not find a 'version:' field in pubspec.yaml."
    exit 1
  fi

  if [[ "${raw_version}" == *"+"* ]]; then
    APP_VERSION="${raw_version%%+*}"
    APP_BUILD="${raw_version##*+}"
  else
    APP_VERSION="${raw_version}"
    APP_BUILD="1"
  fi
}

bump_pubspec_build_number() {
  local step="$1"
  local tmp_file="pubspec.yaml.tmp.$$"

  awk -v step="${step}" '
    BEGIN { bumped = 0 }
    /^version:[[:space:]]*/ && bumped == 0 {
      line = $0
      sub(/^version:[[:space:]]*/, "", line)
      sub(/[[:space:]]*#.*/, "", line)
      gsub(/[[:space:]"\047\r]/, "", line)
      n = split(line, parts, "+")
      ver = parts[1]
      bld = (n > 1 && parts[2] ~ /^[0-9]+$/) ? parts[2] : 0
      new_bld = bld + step
      printf "version: %s+%d\n", ver, new_bld
      bumped = 1
      next
    }
    { print }
    END {
      if (bumped == 0) {
        exit 2
      }
    }
  ' pubspec.yaml > "${tmp_file}"

  mv "${tmp_file}" pubspec.yaml
}

# ------------------------------------------------------------------------------
# 1. Safety & Prerequisites
# ------------------------------------------------------------------------------
log_info "Starting Android build pipeline (target=${BUILD_TARGET}, mode=${BUILD_MODE})..."

if [[ ! -f "pubspec.yaml" ]]; then
  log_error "pubspec.yaml not found in $(pwd). Run this script from the Flutter project root."
  exit 1
fi

if [[ "${BUILD_TARGET}" == "aab" && "${INSTALL_ON_DEVICE}" == true ]]; then
  log_error "--install cannot directly install an .aab via adb. Use --apk or --split with --install."
  exit 1
fi

if ! command -v flutter >/dev/null 2>&1; then
  log_error "Flutter CLI is not installed or not in PATH."
  exit 1
fi

if ! command -v java >/dev/null 2>&1; then
  log_error "Java (JDK) is not installed or not in PATH."
  exit 1
fi

HAS_ADB=false
if command -v adb >/dev/null 2>&1; then
  HAS_ADB=true
elif [[ "${INSTALL_ON_DEVICE}" == true ]]; then
  log_error "--install was specified, but 'adb' was not found in PATH."
  exit 1
fi

log_info "Tool versions:"
printf "  %s• Flutter:%s %s\n" "${CLR_DIM}" "${CLR_RESET}" "$(flutter --version 2>/dev/null | head -n 1)"
printf "  %s• Java:%s    %s\n" "${CLR_DIM}" "${CLR_RESET}" "$(java -version 2>&1 | head -n 1)"
if [[ "${HAS_ADB}" == true ]]; then
  printf "  %s• ADB:%s     %s\n" "${CLR_DIM}" "${CLR_RESET}" "$(adb version 2>/dev/null | head -n 1)"
else
  log_warn "adb not found in PATH (optional; only required for --install)."
fi

if [[ "${BUMP_VERSION}" == true ]]; then
  read_pubspec_metadata
  old_ver="${APP_VERSION}+${APP_BUILD}"
  bump_pubspec_build_number "${BUMP_STEP}"
  read_pubspec_metadata
  log_success "Bumped pubspec.yaml version: ${old_ver} -> ${APP_VERSION}+${APP_BUILD}"
else
  read_pubspec_metadata
fi

log_info "Project: ${APP_NAME} v${APP_VERSION}+${APP_BUILD}"

# ------------------------------------------------------------------------------
# 2. Clean, Upgrade & Verify
# ------------------------------------------------------------------------------
log_info "Cleaning build artifacts..."
flutter clean
rm -rf build .dart_tool android/.gradle android/app/build

if [[ "${SKIP_UPGRADE}" == false ]]; then
  rm -f pubspec.lock

  if [[ "${AUTO_YES}" == true ]]; then
    log_info "Running 'flutter upgrade --force' (--yes passed)..."
    flutter upgrade --force
  elif [[ -t 0 ]]; then
    if confirm_prompt "Run 'flutter upgrade --force' to update the Flutter SDK? [y/N] "; then
      flutter upgrade --force
    else
      log_warn "Skipped 'flutter upgrade --force'; continuing with package upgrades."
    fi
  else
    log_warn "Non-interactive shell without --yes: skipping 'flutter upgrade --force'."
  fi

  log_info "Upgrading Dart/Flutter packages to latest compatible versions..."
  flutter pub upgrade --major-versions
  flutter pub get

  log_info "Package outdated summary:"
  flutter pub outdated || log_warn "'flutter pub outdated' exited with non-zero status; continuing."
else
  log_info "Skipping SDK and package upgrades (--no-upgrade); restoring dependencies..."
  flutter pub get
fi

if grep -Eq '^[[:space:]]*build_runner[[:space:]]*:' pubspec.yaml; then
  log_info "Detected build_runner in pubspec.yaml; running code generation..."
  flutter pub run build_runner build --delete-conflicting-outputs
fi

log_info "Running flutter doctor -v (non-fatal checks)..."
if ! flutter doctor -v; then
  log_warn "flutter doctor reported non-critical warnings/issues; continuing build."
fi

log_info "Running static analysis (flutter analyze)..."
flutter analyze
log_success "Static analysis passed."

if [[ -d "test" ]]; then
  log_info "Running test suite (flutter test)..."
  flutter test
  log_success "All tests passed."
else
  log_warn "No test/ directory found; skipping tests."
fi

# ------------------------------------------------------------------------------
# 3. Release Signing Configuration
# ------------------------------------------------------------------------------
setup_release_signing() {
  if [[ -f "android/key.properties" ]]; then
    log_success "Using release signing config from android/key.properties."
    return
  fi

  log_warn "android/key.properties not found. Release build will fall back to the debug signing key."

  if [[ "${AUTO_YES}" == true || ! -t 0 ]]; then
    log_warn "Non-interactive mode: skipping keystore generation prompt."
    return
  fi

  if ! confirm_prompt "Generate a new upload keystore with keytool now? [y/N] "; then
    log_warn "Proceeding with debug signing key for this release build."
    return
  fi

  if ! command -v keytool >/dev/null 2>&1; then
    log_error "'keytool' was not found in PATH. Install a full JDK to generate a keystore."
    exit 1
  fi

  mkdir -p android/app
  local keystore_path="android/app/upload-keystore.jks"
  if [[ -f "${keystore_path}" ]]; then
    if ! confirm_prompt "${keystore_path} already exists. Overwrite? [y/N] "; then
      log_warn "Keystore generation cancelled; proceeding with debug signing key."
      return
    fi
    rm -f "${keystore_path}"
  fi

  local key_alias store_pass store_pass_confirm key_pass
  local dn_cn dn_ou dn_o dn_l dn_s dn_c dname

  read -r -p "Key alias [upload]: " key_alias
  key_alias="${key_alias:-upload}"

  while true; do
    read -r -s -p "Keystore password (min 6 chars): " store_pass
    printf "\n"
    if [[ ${#store_pass} -lt 6 ]]; then
      log_warn "Password must be at least 6 characters."
      continue
    fi
    read -r -s -p "Confirm keystore password: " store_pass_confirm
    printf "\n"
    if [[ "${store_pass}" != "${store_pass_confirm}" ]]; then
      log_warn "Passwords do not match. Try again."
      continue
    fi
    break
  done

  read -r -s -p "Key password (leave empty to match keystore password): " key_pass
  printf "\n"
  key_pass="${key_pass:-${store_pass}}"

  read -r -p "First & Last Name (CN) [Developer]: " dn_cn
  read -r -p "Organizational Unit (OU) [Mobile]: " dn_ou
  read -r -p "Organization (O) [Example]: " dn_o
  read -r -p "City/Locality (L) [Unknown]: " dn_l
  read -r -p "State/Province (ST) [Unknown]: " dn_s
  read -r -p "Two-letter Country Code (C) [US]: " dn_c

  dname="CN=${dn_cn:-Developer}, OU=${dn_ou:-Mobile}, O=${dn_o:-Example}, L=${dn_l:-Unknown}, ST=${dn_s:-Unknown}, C=${dn_c:-US}"

  keytool -genkeypair -v \
    -keystore "${keystore_path}" \
    -keyalg RSA \
    -keysize 2048 \
    -validity 10000 \
    -alias "${key_alias}" \
    -storepass "${store_pass}" \
    -keypass "${key_pass}" \
    -dname "${dname}"

  cat > android/key.properties <<EOF
storePassword=${store_pass}
keyPassword=${key_pass}
keyAlias=${key_alias}
storeFile=upload-keystore.jks
EOF
  chmod 600 android/key.properties

  ensure_gitignore_entry "android/app/upload-keystore.jks"
  ensure_gitignore_entry "android/key.properties"
  ensure_gitignore_entry "**/*.jks"
  ensure_gitignore_entry "**/*.keystore"

  log_success "Generated ${keystore_path}, created android/key.properties, and updated .gitignore."
}

if [[ "${BUILD_MODE}" == "release" ]]; then
  setup_release_signing
fi

# ------------------------------------------------------------------------------
# 4. Build with Automatic Single Gradle-Clean Retry
# ------------------------------------------------------------------------------
BUILD_CMD=(flutter build)
if [[ "${BUILD_TARGET}" == "aab" ]]; then
  BUILD_CMD+=(appbundle)
else
  BUILD_CMD+=(apk)
fi

if [[ "${BUILD_MODE}" == "release" ]]; then
  BUILD_CMD+=(--release --obfuscate --split-debug-info=build/symbols --tree-shake-icons)
else
  BUILD_CMD+=(--debug)
fi

if [[ "${BUILD_TARGET}" == "split" ]]; then
  BUILD_CMD+=(--split-per-abi)
fi

log_info "Running build command: ${BUILD_CMD[*]}"

set +e
"${BUILD_CMD[@]}"
build_status=$?
set -e

if [[ ${build_status} -ne 0 ]]; then
  log_warn "Gradle build failed (exit ${build_status}). Running 'gradlew clean' and retrying once..."
  if [[ -f "android/gradlew" ]]; then
    chmod +x android/gradlew
    (cd android && ./gradlew clean)
  else
    log_warn "android/gradlew not found; running 'flutter clean' before retry."
    flutter clean
    flutter pub get
  fi
  "${BUILD_CMD[@]}"
fi

log_success "Flutter build completed."

# ------------------------------------------------------------------------------
# 5. Collect Artifacts into ./dist/ & Print Size + SHA-256
# ------------------------------------------------------------------------------
DIST_DIR="./dist"
mkdir -p "${DIST_DIR}"

BASE_NAME="${APP_NAME}_v${APP_VERSION}+${APP_BUILD}_${TIMESTAMP}"
MODE_SUFFIX=""
if [[ "${BUILD_MODE}" == "debug" ]]; then
  MODE_SUFFIX="-debug"
fi

COPIED_ARTIFACTS=()

if [[ "${BUILD_TARGET}" == "apk" ]]; then
  src_apk="build/app/outputs/flutter-apk/app-${BUILD_MODE}.apk"
  if [[ ! -f "${src_apk}" ]]; then
    log_error "Expected APK not found at ${src_apk}."
    exit 1
  fi
  dest_apk="${DIST_DIR}/${BASE_NAME}${MODE_SUFFIX}.apk"
  cp "${src_apk}" "${dest_apk}"
  COPIED_ARTIFACTS+=("${dest_apk}")

elif [[ "${BUILD_TARGET}" == "split" ]]; then
  for src_apk in build/app/outputs/flutter-apk/app-*-"${BUILD_MODE}".apk; do
    [[ -f "${src_apk}" ]] || continue
    filename="$(basename "${src_apk}")"
    abi="${filename#app-}"
    abi="${abi%-${BUILD_MODE}.apk}"
    dest_apk="${DIST_DIR}/${BASE_NAME}_${abi}${MODE_SUFFIX}.apk"
    cp "${src_apk}" "${dest_apk}"
    COPIED_ARTIFACTS+=("${dest_apk}")
  done
  if [[ ${#COPIED_ARTIFACTS[@]} -eq 0 ]]; then
    log_error "No split APKs found matching build/app/outputs/flutter-apk/app-*-${BUILD_MODE}.apk."
    exit 1
  fi

elif [[ "${BUILD_TARGET}" == "aab" ]]; then
  src_aab="build/app/outputs/bundle/${BUILD_MODE}/app-${BUILD_MODE}.aab"
  if [[ ! -f "${src_aab}" ]]; then
    log_error "Expected App Bundle not found at ${src_aab}."
    exit 1
  fi
  dest_aab="${DIST_DIR}/${BASE_NAME}${MODE_SUFFIX}.aab"
  cp "${src_aab}" "${dest_aab}"
  COPIED_ARTIFACTS+=("${dest_aab}")
fi

log_success "Artifacts copied to ${DIST_DIR}/:"
for artifact in "${COPIED_ARTIFACTS[@]}"; do
  size_str="$(format_file_size "${artifact}")"
  sha_str="$(compute_sha256 "${artifact}")"
  printf "  %sFile:%s   %s\n" "${CLR_GREEN}" "${CLR_RESET}" "${artifact}"
  printf "  %sSize:%s   %s\n" "${CLR_DIM}" "${CLR_RESET}" "${size_str}"
  printf "  %sSHA256:%s %s\n" "${CLR_DIM}" "${CLR_RESET}" "${sha_str}"
done

# ------------------------------------------------------------------------------
# 6. Optional ADB Install
# ------------------------------------------------------------------------------
if [[ "${INSTALL_ON_DEVICE}" == true ]]; then
  log_info "Checking connected Android devices via adb..."
  connected_count="$(adb devices | awk 'NR>1 && $2=="device" {count++} END {print count+0}')"
  if [[ "${connected_count}" -eq 0 ]]; then
    log_error "No online Android devices found (check 'adb devices' and USB debugging)."
    exit 1
  fi

  install_apk=""
  if [[ "${BUILD_TARGET}" == "apk" ]]; then
    install_apk="${COPIED_ARTIFACTS[0]}"
  elif [[ "${BUILD_TARGET}" == "split" ]]; then
    device_abi="$(adb shell getprop ro.product.cpu.abi | tr -d '\r[:space:]')"
    log_info "Connected device ABI: ${device_abi}"
    for candidate in "${COPIED_ARTIFACTS[@]}"; do
      if [[ "${candidate}" == *"_${device_abi}"* ]]; then
        install_apk="${candidate}"
        break
      fi
    done
    if [[ -z "${install_apk}" ]]; then
      install_apk="${COPIED_ARTIFACTS[0]}"
      log_warn "No exact split APK match for ABI '${device_abi}'; falling back to ${install_apk}."
    fi
  fi

  log_info "Installing ${install_apk} via adb..."
  adb install -r "${install_apk}"
  log_success "Installed successfully."
fi

# ------------------------------------------------------------------------------
# Summary Timer
# ------------------------------------------------------------------------------
elapsed="${SECONDS}"
mins=$((elapsed / 60))
secs=$((elapsed % 60))
log_success "Build pipeline finished in ${mins}m ${secs}s."
